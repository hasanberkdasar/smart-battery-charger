#include "charger_pi.h"
#include <stddef.h>

void charger_pi_init(charger_pi_t *pi, float kp, float ki,
                     float k_scale_i, float k_scale_v,
                     float duty_min, float duty_max)
{
    if (pi == NULL) {
        return;
    }
    pi->kp         = kp;
    pi->ki         = ki;
    pi->k_scale_i  = k_scale_i;
    pi->k_scale_v  = k_scale_v;
    pi->duty_min   = duty_min;
    pi->duty_max   = duty_max;
    pi->integrator = duty_min;
    pi->last_duty  = duty_min;
}

void charger_pi_reset(charger_pi_t *pi, float initial_duty)
{
    if (pi == NULL) {
        return;
    }
    if (initial_duty < pi->duty_min) {
        initial_duty = pi->duty_min;
    } else if (initial_duty > pi->duty_max) {
        initial_duty = pi->duty_max;
    }
    pi->integrator = initial_duty;
    pi->last_duty  = initial_duty;
}

float charger_pi_step(charger_pi_t *pi,
                      float i_ref_a, float i_meas_a,
                      float v_ref_v, float v_meas_v,
                      float dt_s)
{
    if (pi == NULL || dt_s <= 0.0f) {
        return 0.0f;
    }

    /* Unified CC/CV selector: whichever loop asks for LOWER power dominates */
    float err_i = pi->k_scale_i * (i_ref_a - i_meas_a);
    float err_v = pi->k_scale_v * (v_ref_v - v_meas_v);
    float err   = (err_i < err_v) ? err_i : err_v;

    float p_term = pi->kp * err;
    float next_i = pi->integrator + (pi->ki * err * dt_s);
    float u_unsat = p_term + next_i;

    /* Clamping anti-windup: freeze integrator when saturated and pushing deeper */
    if (u_unsat > pi->duty_max) {
        if (err < 0.0f) {
            pi->integrator = next_i;
        }
        pi->last_duty = pi->duty_max;
    } else if (u_unsat < pi->duty_min) {
        if (err > 0.0f) {
            pi->integrator = next_i;
        }
        pi->last_duty = pi->duty_min;
    } else {
        pi->integrator = next_i;
        pi->last_duty  = u_unsat;
    }

    return pi->last_duty;
}
