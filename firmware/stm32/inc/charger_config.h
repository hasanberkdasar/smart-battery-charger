/**
 * @file charger_config.h
 * @brief Hardware configuration and chemistry profiles for Smart Battery Charger Rev 2.0.
 *
 * Matches Altium Designer Rev 2.0 hardware (sbc sematik.SchDoc):
 *   - J2 (B6B-XH-A): Pin1=3V3_AUX, Pin2=GND, Pin3=PWM_IN, Pin4=V_SENSE, Pin5=I_SENSE, Pin6=TEMP_NTC
 *   - Buck PWM: 80 kHz (50-100 kHz), inverted or non-inverted driver:
 *       U5 (BC817) + U7/U6 totem-pole pulls Q2 Gate LOW when PWM_IN is HIGH -> Q2 ON.
 *       So higher PWM duty = higher charging current/voltage (active-high logic).
 *   - Current Sense (U1 INA180A2IDBVR, 50 V/V across R7 20 mOhm): 1.00 V/A (0..3.3 A -> 0..3.3 V)
 *   - Voltage Sense (R2=47k, R4=10k): 10 / 57 = 0.1754386 V/V (0..18.81 V -> 0..3.3 V)
 *   - NTC Thermistor (J3 B2B-XH-A): 10k @ 25C (Beta = 3950 K) with R6 = 10k pull-up to 3V3_AUX
 */

#ifndef CHARGER_CONFIG_H
#define CHARGER_CONFIG_H

#include <stdint.h>
#include <stdbool.h>

/* ADC & Hardware Scaling Constants */
#define CHARGER_ADC_VREF_V           3.300f
#define CHARGER_ADC_MAX_COUNTS       4095.0f

#define CHARGER_SHUNT_OHM            0.020f
#define CHARGER_INA180A2_GAIN        50.0f
#define CHARGER_ISENSE_V_PER_A       (CHARGER_SHUNT_OHM * CHARGER_INA180A2_GAIN) /* 1.00 V/A */

#define CHARGER_VDIV_R_TOP_OHM       47000.0f
#define CHARGER_VDIV_R_BOT_OHM       10000.0f
#define CHARGER_VSENSE_RATIO         (CHARGER_VDIV_R_BOT_OHM / (CHARGER_VDIV_R_TOP_OHM + CHARGER_VDIV_R_BOT_OHM))

#define CHARGER_NTC_PULLUP_OHM       10000.0f
#define CHARGER_NTC_R25_OHM          10000.0f
#define CHARGER_NTC_BETA_K           3950.0f
#define CHARGER_NTC_T25_KELVIN       298.15f

/* PWM & Control Loop Timing */
#define CHARGER_PWM_FREQ_HZ          80000U
#define CHARGER_CTRL_LOOP_HZ         1000U
#define CHARGER_CTRL_DT_S            (1.0f / (float)CHARGER_CTRL_LOOP_HZ)
#define CHARGER_DUTY_MIN             0.00f
#define CHARGER_DUTY_MAX             0.85f

/* Safety Limits (Hardware Independent) */
#define CHARGER_NO_OR_REV_BAT_V      2.50f   /* Below this at J4 -> missing or reverse battery */
#define CHARGER_TEMP_MIN_C           0.0f    /* JEITA under-temperature lockout (0 C) */
#define CHARGER_TEMP_MAX_C           55.0f   /* JEITA over-temperature lockout (55 C) */
#define CHARGER_NTC_MIN_ADC_V        0.08f   /* Short-to-GND NTC detection */
#define CHARGER_NTC_MAX_ADC_V        3.22f   /* Open-circuit NTC detection */
#define CHARGER_OCP_MARGIN_A         0.50f   /* Trip OCP above I_cc + 0.5 A */
#define CHARGER_OVP_MARGIN_V         0.50f   /* Trip OVP above V_cv + 0.5 A */

/* Default 3S Li-ion Profile (12.6 V / 3.0 A) */
typedef struct {
    float v_precharge_thresh_v;  /* Exit precharge above this voltage (e.g. 9.0 V for 3S) */
    float v_cv_target_v;         /* Constant-Voltage regulation target (e.g. 12.6 V) */
    float v_ovp_trip_v;          /* Hardware-safe OVP trip (e.g. 13.1 V) */
    float i_precharge_a;         /* Trickle/precharge current (e.g. 0.30 A) */
    float i_cc_target_a;         /* Fast Constant-Current target (e.g. 3.00 A) */
    float i_ocp_trip_a;          /* Overcurrent fault trip (e.g. 3.50 A) */
    float i_term_c10_a;          /* End-of-charge C/10 termination threshold (e.g. 0.30 A) */
    uint32_t cv_term_debounce_ms;/* Consecutive ms below i_term before FULL */
    uint32_t max_charge_time_ms; /* Watchdog timeout (e.g. 4 hours = 14400000 ms) */
} charger_profile_t;

static inline charger_profile_t charger_profile_3s_liion(void)
{
    charger_profile_t p = {
        .v_precharge_thresh_v = 9.00f,
        .v_cv_target_v        = 12.60f,
        .v_ovp_trip_v         = 13.10f,
        .i_precharge_a        = 0.30f,
        .i_cc_target_a        = 3.00f,
        .i_ocp_trip_a         = 3.50f,
        .i_term_c10_a         = 0.30f,
        .cv_term_debounce_ms  = 2000U,
        .max_charge_time_ms   = 14400000U
    };
    return p;
}

static inline charger_profile_t charger_profile_12v_sla(void)
{
    charger_profile_t p = {
        .v_precharge_thresh_v = 10.50f,
        .v_cv_target_v        = 14.40f,
        .v_ovp_trip_v         = 15.00f,
        .i_precharge_a        = 0.50f,
        .i_cc_target_a        = 3.00f,
        .i_ocp_trip_a         = 3.50f,
        .i_term_c10_a         = 0.25f,
        .cv_term_debounce_ms  = 5000U,
        .max_charge_time_ms   = 28800000U
    };
    return p;
}

#endif /* CHARGER_CONFIG_H */
