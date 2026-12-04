#include "charger_adc.h"
#include "charger_config.h"
#include <math.h>

static float counts_to_volts(uint16_t counts)
{
    if (counts >= (uint16_t)CHARGER_ADC_MAX_COUNTS) {
        return CHARGER_ADC_VREF_V;
    }
    return ((float)counts / CHARGER_ADC_MAX_COUNTS) * CHARGER_ADC_VREF_V;
}

void charger_adc_init(charger_adc_filter_t *flt, float ema_alpha)
{
    if (flt == NULL) {
        return;
    }
    flt->alpha = (ema_alpha > 0.0f && ema_alpha <= 1.0f) ? ema_alpha : 0.2f;
    flt->initialized = false;
    flt->state.v_bat_v = 0.0f;
    flt->state.i_bat_a = 0.0f;
    flt->state.t_bat_c = 25.0f;
    flt->state.ntc_fault = false;
}

charger_meas_t charger_adc_convert(uint16_t raw_v_sense,
                                   uint16_t raw_i_sense,
                                   uint16_t raw_ntc)
{
    charger_meas_t m;
    float v_pin_v   = counts_to_volts(raw_v_sense);
    float v_pin_i   = counts_to_volts(raw_i_sense);
    float v_pin_ntc = counts_to_volts(raw_ntc);

    m.v_bat_v = v_pin_v / CHARGER_VSENSE_RATIO;
    m.i_bat_a = v_pin_i / CHARGER_ISENSE_V_PER_A;

    if (v_pin_ntc <= CHARGER_NTC_MIN_ADC_V || v_pin_ntc >= CHARGER_NTC_MAX_ADC_V) {
        m.ntc_fault = true;
        m.t_bat_c   = 0.0f;
    } else {
        /* Divider: 3V3_AUX --[R6 10k]-- TEMP_NTC --[R_NTC]-- GND */
        float r_ntc = CHARGER_NTC_PULLUP_OHM * (v_pin_ntc / (CHARGER_ADC_VREF_V - v_pin_ntc));
        float inv_t = (1.0f / CHARGER_NTC_T25_KELVIN) +
                      (1.0f / CHARGER_NTC_BETA_K) * logf(r_ntc / CHARGER_NTC_R25_OHM);
        m.t_bat_c   = (1.0f / inv_t) - 273.15f;
        m.ntc_fault = false;
    }

    return m;
}

charger_meas_t charger_adc_update(charger_adc_filter_t *flt,
                                  uint16_t raw_v_sense,
                                  uint16_t raw_i_sense,
                                  uint16_t raw_ntc)
{
    charger_meas_t sample = charger_adc_convert(raw_v_sense, raw_i_sense, raw_ntc);
    if (flt == NULL) {
        return sample;
    }

    if (!flt->initialized) {
        flt->state = sample;
        flt->initialized = true;
    } else {
        float a = flt->alpha;
        flt->state.v_bat_v   = a * sample.v_bat_v + (1.0f - a) * flt->state.v_bat_v;
        flt->state.i_bat_a   = a * sample.i_bat_a + (1.0f - a) * flt->state.i_bat_a;
        flt->state.t_bat_c   = a * sample.t_bat_c + (1.0f - a) * flt->state.t_bat_c;
        flt->state.ntc_fault = sample.ntc_fault;
    }

    return flt->state;
}
