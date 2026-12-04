/**
 * @file charger_fsm.h
 * @brief Deterministic CC/CV battery charging state machine and safety supervisor.
 */

#ifndef CHARGER_FSM_H
#define CHARGER_FSM_H

#include "charger_config.h"
#include "charger_adc.h"
#include "charger_pi.h"

typedef enum {
    CHG_STATE_IDLE = 0,
    CHG_STATE_PRECHARGE,
    CHG_STATE_CC,
    CHG_STATE_CV,
    CHG_STATE_FULL,
    CHG_STATE_FAULT
} charger_state_t;

/* Fault bitmask */
#define CHG_FAULT_NONE           (0x00U)
#define CHG_FAULT_NO_OR_REV_BAT  (1U << 0)
#define CHG_FAULT_OVP            (1U << 1)
#define CHG_FAULT_OCP            (1U << 2)
#define CHG_FAULT_OTP            (1U << 3)
#define CHG_FAULT_UTP            (1U << 4)
#define CHG_FAULT_NTC            (1U << 5)
#define CHG_FAULT_TIMEOUT        (1U << 6)

typedef struct {
    charger_profile_t profile;
    charger_pi_t      pi;
    charger_state_t   state;
    uint32_t          fault_flags;
    uint32_t          elapsed_ms;
    uint32_t          cv_term_cnt_ms;
    float             pwm_duty;
    bool              enable_req;
} charger_fsm_t;

void charger_fsm_init(charger_fsm_t *fsm, const charger_profile_t *profile);
void charger_fsm_set_enable(charger_fsm_t *fsm, bool enable);
void charger_fsm_clear_fault(charger_fsm_t *fsm);

/**
 * @brief Advance state machine by dt_ms (typically 1 ms) and return commanded PWM duty [0..0.85].
 */
float charger_fsm_step(charger_fsm_t *fsm, const charger_meas_t *meas, uint32_t dt_ms);

const char *charger_state_name(charger_state_t state);

#endif /* CHARGER_FSM_H */
