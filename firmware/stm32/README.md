# STM32 C99 Control Firmware — Smart Battery Charger Rev 2.0

Hardware-independent **C99 CC/CV charging firmware** and **STM32 HAL integration template** designed specifically for the Rev 2.0 power stage (`J2: B6B-XH-A`).

## Architecture & State Machine

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> PRECHARGE : "enable && V_BAT < 9.0 V"
    IDLE --> CC : "enable && V_BAT >= 9.0 V"
    PRECHARGE --> CC : "V_BAT >= 9.15 V (0.3 A -> 3.0 A)"
    CC --> CV : "V_BAT >= 12.55 V (Target 12.60 V)"
    CV --> FULL : "I_BAT <= 0.30 A (C/10 debounced)"
    PRECHARGE --> FAULT : "OVP / OCP / OTP / UTP / NTC / Timeout"
    CC --> FAULT : "OVP / OCP / OTP / UTP / NTC / Timeout"
    CV --> FAULT : "OVP / OCP / OTP / UTP / NTC / Timeout"
    IDLE --> FAULT : "V_BAT < 2.5 V (Missing / Reversed)"
    FAULT --> IDLE : "charger_fsm_clear_fault()"
```

## Module Overview

- [`inc/charger_config.h`](inc/charger_config.h) — Rev 2.0 ADC gains (`1.00 V/A`, `10/57 V/V`), `10 kΩ` NTC Beta (`3950 K`), `80 kHz` PWM bounds (`0–85%`), and `3S Li-ion` / `12 V SLA` chemistry presets.
- [`inc/charger_adc.h`](inc/charger_adc.h) / [`src/charger_adc.c`](src/charger_adc.c) — 12-bit ADC conversion, EMA filtering, Steinhart-Hart Beta temperature calculation, and NTC open/short fault flags.
- [`inc/charger_pi.h`](inc/charger_pi.h) / [`src/charger_pi.c`](src/charger_pi.c) — Unified `min(err_I, err_V)` CC/CV discrete PI loop with conditional-integration anti-windup.
- [`inc/charger_fsm.h`](inc/charger_fsm.h) / [`src/charger_fsm.c`](src/charger_fsm.c) — Deterministic charging state machine with bitmask fault latching (`duty = 0` on any trip).
- [`src/main_stm32_hal.c`](src/main_stm32_hal.c) — Ready-to-wire STM32 HAL integration (`TIM1` `80 kHz` PWM on `PA8`, `ADC1` 3-ch DMA, `1 kHz` control loop, `USART2` `115200 bps` CSV telemetry).
- [`tests/test_charger_fsm.c`](tests/test_charger_fsm.c) — Standalone host unit test suite.

## Pin Mapping (`J2: B6B-XH-A`)

| `J2` Pin | Net Name | Example STM32 Pin | Function |
| :---: | --- | --- | --- |
| `1` | `3V3_AUX` | `VDD` / Ref *(optional, ≤ 25 mA)* | `3.3 V` LDO reference |
| `2` | `GND` | `GND` | Common ground |
| `3` | `PWM_IN` | `PA8` (`TIM1_CH1`) | `80 kHz` PWM input (`0–85%`) |
| `4` | `V_SENSE` | `PA0` (`ADC1_IN0`) | `0–18.81 V → 0–3.3 V` |
| `5` | `I_SENSE` | `PA1` (`ADC1_IN1`) | `1.00 V/A` (`0–3.3 A`) |
| `6` | `TEMP_NTC` | `PA2` (`ADC1_IN2`) | `10 kΩ` NTC divider |

## Run Host Unit Tests

```bash
gcc -std=c99 -Wall -Wextra -Werror -O2 -Iinc \
    src/charger_adc.c src/charger_pi.c src/charger_fsm.c tests/test_charger_fsm.c \
    -lm -o test_charger
./test_charger
```
