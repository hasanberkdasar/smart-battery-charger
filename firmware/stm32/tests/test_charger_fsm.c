#include "charger_config.h"
#include "charger_adc.h"
#include "charger_pi.h"
#include "charger_fsm.h"

#include <stdio.h>
#include <math.h>
#include <assert.h>

static int tests_run = 0;

#define ASSERT_TRUE(cond) do { \
    tests_run++; \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, #cond); \
        return 1; \
    } \
} while (0)

#define ASSERT_NEAR(val, target, tol) \
    ASSERT_TRUE(fabsf((val) - (target)) <= (tol))

static uint16_t volts_to_counts(float v_pin)
{
    if (v_pin < 0.0f) v_pin = 0.0f;
    if (v_pin > CHARGER_ADC_VREF_V) v_pin = CHARGER_ADC_VREF_V;
    return (uint16_t)lroundf((v_pin / CHARGER_ADC_VREF_V) * CHARGER_ADC_MAX_COUNTS);
}

static int test_adc_and_ntc(void)
{
    /* 12.6 V on BAT_PROT, 3.0 A charge, 25 C NTC (10k / 10k -> 1.65 V) */
    uint16_t raw_v   = volts_to_counts(12.60f * CHARGER_VSENSE_RATIO);
    uint16_t raw_i   = volts_to_counts(3.00f * CHARGER_ISENSE_V_PER_A);
    uint16_t raw_ntc = volts_to_counts(1.650f);

    charger_meas_t m = charger_adc_convert(raw_v, raw_i, raw_ntc);
    ASSERT_NEAR(m.v_bat_v, 12.60f, 0.02f);
    ASSERT_NEAR(m.i_bat_a, 3.00f, 0.01f);
    ASSERT_NEAR(m.t_bat_c, 25.00f, 0.25f);
    ASSERT_TRUE(!m.ntc_fault);

    /* Open NTC (3.3 V) and Short NTC (0.0 V) must flag ntc_fault */
    charger_meas_t m_open  = charger_adc_convert(raw_v, raw_i, 4095U);
    charger_meas_t m_short = charger_adc_convert(raw_v, raw_i, 0U);
    ASSERT_TRUE(m_open.ntc_fault);
    ASSERT_TRUE(m_short.ntc_fault);

    printf("[PASS] ADC scaling & NTC Beta (12.60V=%.3fV, 3.00A=%.3fA, 25C=%.2fC)\n",
           m.v_bat_v, m.i_bat_a, m.t_bat_c);
    return 0;
}

static int test_reverse_or_missing_battery_lockout(void)
{
    charger_fsm_t fsm;
    charger_profile_t prof = charger_profile_3s_liion();
    charger_fsm_init(&fsm, &prof);
    charger_fsm_set_enable(&fsm, true);

    charger_meas_t m = {.v_bat_v = 0.0f, .i_bat_a = 0.0f, .t_bat_c = 25.0f, .ntc_fault = false};
    float duty = charger_fsm_step(&fsm, &m, 1U);

    ASSERT_TRUE(fsm.state == CHG_STATE_FAULT);
    ASSERT_TRUE((fsm.fault_flags & CHG_FAULT_NO_OR_REV_BAT) != 0U);
    ASSERT_NEAR(duty, 0.0f, 1e-5f);

    printf("[PASS] Reverse/missing battery lockout (0.0V -> FAULT, duty=0.00)\n");
    return 0;
}

static int test_precharge_to_cc_transition(void)
{
    charger_fsm_t fsm;
    charger_profile_t prof = charger_profile_3s_liion();
    charger_fsm_init(&fsm, &prof);
    charger_fsm_set_enable(&fsm, true);

    /* Deeply discharged 3S pack at 8.4 V -> enters PRECHARGE */
    charger_meas_t m = {.v_bat_v = 8.40f, .i_bat_a = 0.10f, .t_bat_c = 25.0f, .ntc_fault = false};
    float d1 = charger_fsm_step(&fsm, &m, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_PRECHARGE);
    ASSERT_TRUE(d1 > 0.0f);

    /* At 0.35 A during PRECHARGE (above 0.30 A target), duty must decrease */
    m.i_bat_a = 0.35f;
    float d2 = charger_fsm_step(&fsm, &m, 1U);
    ASSERT_TRUE(d2 < d1);

    /* Recover above 9.15 V -> transitions cleanly to CC */
    m.v_bat_v = 9.20f;
    m.i_bat_a = 0.30f;
    float d3 = charger_fsm_step(&fsm, &m, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_CC);
    ASSERT_TRUE(d3 > d2);

    printf("[PASS] Deep-discharge PRECHARGE (8.4V -> 0.3A) -> CC (9.2V -> 3.0A)\n");
    return 0;
}

static int test_closed_loop_cc_cv_full_cycle(void)
{
    charger_fsm_t fsm;
    charger_profile_t prof = charger_profile_3s_liion();
    prof.cv_term_debounce_ms = 50U; /* Speed up host test debounce */
    charger_fsm_init(&fsm, &prof);
    charger_fsm_set_enable(&fsm, true);

    /* Simple first-order plant model matching 24V Buck + 3S Li-ion (R_int=0.19 Ohm) */
    const float v_in = 24.0f;
    const float r_eq = 0.24f;
    float v_ocv = 10.80f;
    float i_bat = 0.0f;
    bool  saw_cc = false;
    bool  saw_cv = false;
    float max_v_bat = 0.0f;

    for (uint32_t ms = 0; ms < 6000U; ms++) {
        float v_term = v_ocv + i_bat * 0.19f;
        if (v_term > max_v_bat) max_v_bat = v_term;

        charger_meas_t m = {.v_bat_v = v_term, .i_bat_a = i_bat, .t_bat_c = 28.0f, .ntc_fault = false};
        float duty = charger_fsm_step(&fsm, &m, 1U);

        if (fsm.state == CHG_STATE_CC) saw_cc = true;
        if (fsm.state == CHG_STATE_CV) saw_cv = true;
        if (fsm.state == CHG_STATE_FULL) break;

        float v_buck = duty * v_in;
        i_bat = (v_buck > (v_ocv + 0.50f)) ? ((v_buck - v_ocv - 0.50f) / r_eq) : 0.0f;
        if (i_bat > 3.4f) i_bat = 3.4f;
        v_ocv += (i_bat * 0.001f) / 0.4f; /* Scaled 0.4 F pack */
    }

    ASSERT_TRUE(saw_cc);
    ASSERT_TRUE(saw_cv);
    ASSERT_TRUE(fsm.state == CHG_STATE_FULL);
    ASSERT_NEAR(fsm.pwm_duty, 0.0f, 1e-5f);
    ASSERT_TRUE(max_v_bat <= 12.70f);

    printf("[PASS] Closed-loop CC -> CV -> FULL cycle (V_max=%.3fV, end_state=%s)\n",
           max_v_bat, charger_state_name(fsm.state));
    return 0;
}

static int test_fault_protections_and_latch(void)
{
    charger_fsm_t fsm;
    charger_profile_t prof = charger_profile_3s_liion();

    /* 1. Over-temperature (60 C > 55 C) */
    charger_fsm_init(&fsm, &prof);
    charger_fsm_set_enable(&fsm, true);
    charger_meas_t m_otp = {.v_bat_v = 11.5f, .i_bat_a = 2.0f, .t_bat_c = 60.0f, .ntc_fault = false};
    float d = charger_fsm_step(&fsm, &m_otp, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_FAULT);
    ASSERT_TRUE((fsm.fault_flags & CHG_FAULT_OTP) != 0U);
    ASSERT_NEAR(d, 0.0f, 1e-5f);

    /* Ensure fault stays latched even if temperature returns to 25 C */
    m_otp.t_bat_c = 25.0f;
    d = charger_fsm_step(&fsm, &m_otp, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_FAULT);
    ASSERT_NEAR(d, 0.0f, 1e-5f);

    /* Clear fault and verify OCP (4.0 A > 3.5 A) & OVP (13.3 V > 13.1 V) */
    charger_fsm_clear_fault(&fsm);
    ASSERT_TRUE(fsm.state == CHG_STATE_IDLE);

    charger_meas_t m_ocp = {.v_bat_v = 11.5f, .i_bat_a = 4.0f, .t_bat_c = 25.0f, .ntc_fault = false};
    charger_fsm_step(&fsm, &m_ocp, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_FAULT && (fsm.fault_flags & CHG_FAULT_OCP) != 0U);

    charger_fsm_clear_fault(&fsm);
    charger_meas_t m_ovp = {.v_bat_v = 13.3f, .i_bat_a = 0.5f, .t_bat_c = 25.0f, .ntc_fault = false};
    charger_fsm_step(&fsm, &m_ovp, 1U);
    ASSERT_TRUE(fsm.state == CHG_STATE_FAULT && (fsm.fault_flags & CHG_FAULT_OVP) != 0U);

    printf("[PASS] OTP (60C), OCP (4.0A), OVP (13.3V) latched safety shutdown & reset\n");
    return 0;
}

int main(void)
{
    printf("=== Smart Battery Charger Rev 2.0 - STM32 C99 Unit Tests ===\n");
    if (test_adc_and_ntc() != 0) return 1;
    if (test_reverse_or_missing_battery_lockout() != 0) return 1;
    if (test_precharge_to_cc_transition() != 0) return 1;
    if (test_closed_loop_cc_cv_full_cycle() != 0) return 1;
    if (test_fault_protections_and_latch() != 0) return 1;

    printf("ALL %d ASSERTIONS PASSED.\n", tests_run);
    return 0;
}
