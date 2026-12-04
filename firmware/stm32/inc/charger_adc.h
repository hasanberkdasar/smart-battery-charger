/**
 * @file charger_adc.h
 * @brief 12-bit ADC conversion, EMA filtering, and Steinhart-Hart Beta NTC calculation.
 */

#ifndef CHARGER_ADC_H
#define CHARGER_ADC_H

#include <stdint.h>
#include <stdbool.h>

typedef struct {
    float v_bat_v;      /* Scaled battery terminal voltage [V] */
    float i_bat_a;      /* Scaled charging current [A] */
    float t_bat_c;      /* NTC thermistor temperature [deg C] */
    bool  ntc_fault;    /* True if NTC is open-circuit or shorted */
} charger_meas_t;

typedef struct {
    float alpha;        /* EMA smoothing factor (0 < alpha <= 1) */
    bool  initialized;
    charger_meas_t state;
} charger_adc_filter_t;

void charger_adc_init(charger_adc_filter_t *flt, float ema_alpha);

charger_meas_t charger_adc_convert(uint16_t raw_v_sense,
                                   uint16_t raw_i_sense,
                                   uint16_t raw_ntc);

charger_meas_t charger_adc_update(charger_adc_filter_t *flt,
                                  uint16_t raw_v_sense,
                                  uint16_t raw_i_sense,
                                  uint16_t raw_ntc);

#endif /* CHARGER_ADC_H */
