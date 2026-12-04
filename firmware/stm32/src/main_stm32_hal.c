/**
 * @file main_stm32_hal.c
 * @brief STM32G0 / STM32F1 / STM32F4 HAL integration template for Smart Battery Charger Rev 2.0.
 *
 * Wiring to Rev 2.0 J2 (B6B-XH-A):
 *   - J2 Pin 1 (3V3_AUX)  -> Reference / low-current supply (<= 25 mA @ 24 V in)
 *   - J2 Pin 2 (GND)      -> MCU GND
 *   - J2 Pin 3 (PWM_IN)   -> TIM1_CH1 (PA8, 80 kHz PWM)
 *   - J2 Pin 4 (V_SENSE)  -> ADC1_IN0 (PA0, 0..18.81 V -> 0..3.3 V)
 *   - J2 Pin 5 (I_SENSE)  -> ADC1_IN1 (PA1, 1.00 V/A)
 *   - J2 Pin 6 (TEMP_NTC) -> ADC1_IN2 (PA2, 10k NTC divider)
 */

#ifdef USE_STM32_HAL

#include "main.h"
#include "charger_config.h"
#include "charger_adc.h"
#include "charger_fsm.h"
#include <stdio.h>
#include <string.h>

extern TIM_HandleTypeDef  htim1;
extern ADC_HandleTypeDef  hadc1;
extern UART_HandleTypeDef huart2;

/* DMA circular buffer populated by ADC1 Scan Conversion (V_SENSE, I_SENSE, TEMP_NTC) */
static volatile uint16_t g_adc_dma_buf[3] = {0};
static charger_adc_filter_t g_adc_flt;
static charger_fsm_t        g_charger_fsm;

static void set_buck_pwm_duty(float duty)
{
    if (duty < 0.0f) duty = 0.0f;
    if (duty > CHARGER_DUTY_MAX) duty = CHARGER_DUTY_MAX;

    uint32_t arr = __HAL_TIM_GET_AUTORELOAD(&htim1);
    uint32_t ccr = (uint32_t)(duty * (float)(arr + 1U));
    __HAL_TIM_SET_COMPARE(&htim1, TIM_CHANNEL_1, ccr);
}

int main(void)
{
    HAL_Init();
    SystemClock_Config();

    MX_GPIO_Init();
    MX_DMA_Init();
    MX_ADC1_Init();
    MX_TIM1_Init();   /* Configure TIM1 for 80 kHz center/edge-aligned PWM on PA8 */
    MX_USART2_UART_Init();

    charger_profile_t prof = charger_profile_3s_liion();
    charger_adc_init(&g_adc_flt, 0.15f);
    charger_fsm_init(&g_charger_fsm, &prof);
    charger_fsm_set_enable(&g_charger_fsm, true);

    set_buck_pwm_duty(0.0f);
    HAL_TIM_PWM_Start(&htim1, TIM_CHANNEL_1);
    HAL_ADC_Start_DMA(&hadc1, (uint32_t *)g_adc_dma_buf, 3U);

    uint32_t last_ctrl_tick = HAL_GetTick();
    uint32_t last_log_tick  = HAL_GetTick();
    char tx_buf[128];

    while (1) {
        uint32_t now = HAL_GetTick();

        /* 1 kHz deterministic control loop */
        if ((now - last_ctrl_tick) >= 1U) {
            last_ctrl_tick = now;
            charger_meas_t meas = charger_adc_update(&g_adc_flt,
                                                     g_adc_dma_buf[0],
                                                     g_adc_dma_buf[1],
                                                     g_adc_dma_buf[2]);
            float duty = charger_fsm_step(&g_charger_fsm, &meas, 1U);
            set_buck_pwm_duty(duty);
        }

        /* 5 Hz UART CSV telemetry (115200 8N1) */
        if ((now - last_log_tick) >= 200U) {
            last_log_tick = now;
            int n = snprintf(tx_buf, sizeof(tx_buf),
                             "state=%s,vbat=%.2f,ibat=%.2f,temp=%.1f,duty=%.1f%%,fault=0x%02lX\r\n",
                             charger_state_name(g_charger_fsm.state),
                             (double)g_adc_flt.state.v_bat_v,
                             (double)g_adc_flt.state.i_bat_a,
                             (double)g_adc_flt.state.t_bat_c,
                             (double)(g_charger_fsm.pwm_duty * 100.0f),
                             (unsigned long)g_charger_fsm.fault_flags);
            if (n > 0) {
                HAL_UART_Transmit(&huart2, (uint8_t *)tx_buf, (uint16_t)n, 20U);
            }
        }
    }
}

#endif /* USE_STM32_HAL */
