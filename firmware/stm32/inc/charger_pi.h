/**
 * @file charger_pi.h
 * @brief Unified anti-windup CC/CV discrete PI controller.
 */

#ifndef CHARGER_PI_H
#define CHARGER_PI_H

typedef struct {
    float kp;
    float ki;
    float k_scale_i;
    float k_scale_v;
    float duty_min;
    float duty_max;
    float integrator;
    float last_duty;
} charger_pi_t;

void charger_pi_init(charger_pi_t *pi, float kp, float ki,
                     float k_scale_i, float k_scale_v,
                     float duty_min, float duty_max);

void charger_pi_reset(charger_pi_t *pi, float initial_duty);

/**
 * @brief Step unified CC/CV PI controller using min(err_I, err_V) selector
 *        with conditional-integration anti-windup.
 */
float charger_pi_step(charger_pi_t *pi,
                      float i_ref_a, float i_meas_a,
                      float v_ref_v, float v_meas_v,
                      float dt_s);

#endif /* CHARGER_PI_H */
