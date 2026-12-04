#include "charger_fsm.h"
#include <stddef.h>

/* Tuned for 1 kHz discrete STM32 control loop (dt = 1 ms, dI/dD ~ 100 A/duty) */
#define PI_DEFAULT_KP        0.003f
#define PI_DEFAULT_KI        8.0f
#define PI_SCALE_I           1.0f
#define PI_SCALE_V           4.5f

void charger_fsm_init(charger_fsm_t *fsm, const charger_profile_t *profile)
{
    if (fsm == NULL) {
        return;
    }
    fsm->profile = (profile != NULL) ? *profile : charger_profile_3s_liion();
    charger_pi_init(&fsm->pi, PI_DEFAULT_KP, PI_DEFAULT_KI,
                    PI_SCALE_I, PI_SCALE_V,
                    CHARGER_DUTY_MIN, CHARGER_DUTY_MAX);
    fsm->state          = CHG_STATE_IDLE;
    fsm->fault_flags    = CHG_FAULT_NONE;
    fsm->elapsed_ms     = 0U;
    fsm->cv_term_cnt_ms = 0U;
    fsm->pwm_duty       = 0.0f;
    fsm->enable_req     = false;
}

void charger_fsm_set_enable(charger_fsm_t *fsm, bool enable)
{
    if (fsm == NULL) {
        return;
    }
    fsm->enable_req = enable;
    if (!enable && fsm->state != CHG_STATE_FAULT) {
        fsm->state          = CHG_STATE_IDLE;
        fsm->pwm_duty       = 0.0f;
        fsm->elapsed_ms     = 0U;
        fsm->cv_term_cnt_ms = 0U;
        charger_pi_reset(&fsm->pi, 0.0f);
    }
}

void charger_fsm_clear_fault(charger_fsm_t *fsm)
{
    if (fsm == NULL) {
        return;
    }
    if (fsm->state == CHG_STATE_FAULT) {
        fsm->fault_flags    = CHG_FAULT_NONE;
        fsm->state          = CHG_STATE_IDLE;
        fsm->pwm_duty       = 0.0f;
        fsm->elapsed_ms     = 0U;
        fsm->cv_term_cnt_ms = 0U;
        charger_pi_reset(&fsm->pi, 0.0f);
    }
}

static uint32_t evaluate_safety_faults(const charger_fsm_t *fsm, const charger_meas_t *meas)
{
    uint32_t faults = CHG_FAULT_NONE;

    if (meas->v_bat_v < CHARGER_NO_OR_REV_BAT_V) {
        faults |= CHG_FAULT_NO_OR_REV_BAT;
    }
    if (meas->v_bat_v > fsm->profile.v_ovp_trip_v) {
        faults |= CHG_FAULT_OVP;
    }
    if (meas->i_bat_a > fsm->profile.i_ocp_trip_a) {
        faults |= CHG_FAULT_OCP;
    }
    if (meas->ntc_fault) {
        faults |= CHG_FAULT_NTC;
    } else {
        if (meas->t_bat_c > CHARGER_TEMP_MAX_C) {
            faults |= CHG_FAULT_OTP;
        }
        if (meas->t_bat_c < CHARGER_TEMP_MIN_C) {
            faults |= CHG_FAULT_UTP;
        }
    }
    if (fsm->elapsed_ms > fsm->profile.max_charge_time_ms) {
        faults |= CHG_FAULT_TIMEOUT;
    }

    return faults;
}

float charger_fsm_step(charger_fsm_t *fsm, const charger_meas_t *meas, uint32_t dt_ms)
{
    if (fsm == NULL || meas == NULL) {
        return 0.0f;
    }

    /* Latched fault state stays safe at 0% duty until explicitly cleared */
    if (fsm->state == CHG_STATE_FAULT) {
        fsm->pwm_duty = 0.0f;
        return 0.0f;
    }

    if (!fsm->enable_req) {
        fsm->state    = CHG_STATE_IDLE;
        fsm->pwm_duty = 0.0f;
        return 0.0f;
    }

    /* Check hard safety limits whenever charging is enabled */
    uint32_t faults = evaluate_safety_faults(fsm, meas);
    if (faults != CHG_FAULT_NONE) {
        fsm->fault_flags = faults;
        fsm->state       = CHG_STATE_FAULT;
        fsm->pwm_duty    = 0.0f;
        charger_pi_reset(&fsm->pi, 0.0f);
        return 0.0f;
    }

    if (fsm->state == CHG_STATE_FULL) {
        fsm->pwm_duty = 0.0f;
        return 0.0f;
    }

    fsm->elapsed_ms += dt_ms;
    float dt_s = (float)dt_ms * 0.001f;
    float i_target = fsm->profile.i_cc_target_a;

    /* State transitions */
    if (fsm->state == CHG_STATE_IDLE) {
        fsm->cv_term_cnt_ms = 0U;
        if (meas->v_bat_v < fsm->profile.v_precharge_thresh_v) {
            fsm->state = CHG_STATE_PRECHARGE;
        } else {
            fsm->state = CHG_STATE_CC;
        }
        charger_pi_reset(&fsm->pi, 0.25f);
    }

    if (fsm->state == CHG_STATE_PRECHARGE) {
        i_target = fsm->profile.i_precharge_a;
        if (meas->v_bat_v >= (fsm->profile.v_precharge_thresh_v + 0.15f)) {
            fsm->state = CHG_STATE_CC;
            i_target   = fsm->profile.i_cc_target_a;
        }
    } else if (fsm->state == CHG_STATE_CC) {
        i_target = fsm->profile.i_cc_target_a;
        if (meas->v_bat_v >= (fsm->profile.v_cv_target_v - 0.05f)) {
            fsm->state = CHG_STATE_CV;
            fsm->cv_term_cnt_ms = 0U;
        }
    } else if (fsm->state == CHG_STATE_CV) {
        i_target = fsm->profile.i_cc_target_a;
        if (meas->i_bat_a <= fsm->profile.i_term_c10_a) {
            fsm->cv_term_cnt_ms += dt_ms;
            if (fsm->cv_term_cnt_ms >= fsm->profile.cv_term_debounce_ms) {
                fsm->state    = CHG_STATE_FULL;
                fsm->pwm_duty = 0.0f;
                return 0.0f;
            }
        } else {
            fsm->cv_term_cnt_ms = 0U;
        }
    }

    fsm->pwm_duty = charger_pi_step(&fsm->pi,
                                    i_target, meas->i_bat_a,
                                    fsm->profile.v_cv_target_v, meas->v_bat_v,
                                    dt_s);
    return fsm->pwm_duty;
}

const char *charger_state_name(charger_state_t state)
{
    switch (state) {
        case CHG_STATE_IDLE:      return "IDLE";
        case CHG_STATE_PRECHARGE: return "PRECHARGE";
        case CHG_STATE_CC:        return "CC";
        case CHG_STATE_CV:        return "CV";
        case CHG_STATE_FULL:      return "FULL";
        case CHG_STATE_FAULT:     return "FAULT";
        default:                  return "UNKNOWN";
    }
}
