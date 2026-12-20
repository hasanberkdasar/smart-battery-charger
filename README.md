# Smart Battery Charger — Rev 2.1 (Altium Designer & MATLAB/Simulink)

[![CAD](https://img.shields.io/badge/CAD-Altium%20Designer%2026-A5915F?style=flat-square&logo=altiumdesigner)](hardware/v2-altium/)
[![Hardware](https://img.shields.io/badge/Hardware-Rev%202.1%20(Fully%20Routed)-2EA44F?style=flat-square)](hardware/v2-altium/sbcpcb.PcbDoc)
[![ERC](https://img.shields.io/badge/Schematic%20ERC-0%20Errors-brightgreen?style=flat-square)](hardware/v2-altium/sbc%20sematik.SchDoc)
[![Simulation](https://img.shields.io/badge/Simulation-MATLAB%20%2F%20Simulink-0076A8?style=flat-square)](simulation/simulink/)
[![LTspice](https://img.shields.io/badge/LTspice-Worst--Case%20%26%20Monte%20Carlo-6E40C9?style=flat-square)](simulation/ltspice/)
[![Firmware](https://img.shields.io/badge/Firmware-STM32%20C99%20%7C%2027%2F27%20Tests-03234B?style=flat-square&logo=stmicroelectronics)](firmware/stm32/)
[![PCB Layout](https://img.shields.io/badge/PCB%20Layout-Rev%202.1%20(0%20DRC)-brightgreen?style=flat-square)](#pcb-layout--3d-renders-rev-21--0-drc)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

<p align="center">
  <img src="docs/images/pcb_v2_hero_3d.jpg" alt="Smart Battery Charger Rev 2.1 — Photorealistic 3D Studio Render" width="100%" />
</p>

A programmable **15–24 V DC to 3.0–14.8 V / 3.0 A continuous PWM Buck Battery Charger** power stage designed for **1S–3S Li-ion / LiFePO4** and **12 V Lead-Acid (SLA)** packs, controlled by an external `3.3 V` MCU (`STM32`, `ESP32`, `RP2040`, etc.) via an isolated, keyed **JST-XH** interface.

Redesigned from the early KiCad 10 prototype (**Rev 1.0**) in **Altium Designer 26** and verified through **80 kHz cycle-by-cycle MATLAB/Simulink CC/CV switching simulations**, **Rev 2.1** introduces a **7-layer bidirectional protection architecture**, a **non-saturating push-pull high-side gate driver**, **`INA180A2` high-side Kelvin current sensing (`1.00 V/A`)**, a **40 V-rated `3.3 V` auxiliary LDO**, and **NTC battery temperature monitoring**.

> **Project Status:** **Rev 2.1 (`95.0 × 55.0 mm`, 2-layer `2 oz` Cu, `0 ERC / 0 DRC`)** schematic, full PCB copper routing, Simulink CC/CV simulation, LTspice worst-case/Monte Carlo, and STM32 C99 firmware (`27/27` tests) are complete. **JLCPCB manufacturing release (Gerber/BOM/CPL) and physical bench bring-up are next** (see the [Development Roadmap](#development-status--roadmap)).

---

## Key Specifications

| Parameter | Specification |
| --- | --- |
| **Topology** | Asynchronous High-Side Buck Charger (`80 kHz` recommended PWM, `50–100 kHz` capable) |
| **Input Voltage (`J1`)** | **15–24 V DC** continuous (`19 V` laptop brick / `24 V` industrial PSU; `33 V` TVS protected) |
| **Target Battery Range (`J4`)** | **1S–3S Li-ion / LiFePO4** & **12 V SLA** (`3.0 V – 14.8 V` CC/CV programmable) |
| **Max Charge Current** | **3.0 A continuous** (`4 A` fast-acting SMD fuses at both input & battery terminals) |
| **Gate Driver** | Non-saturating level-shifter (`~7.7 mA` constant across `15–24 V`) + `BC817/BC807` totem-pole (`< 100 ns` edges) |
| **Current Sensing (`I_SENSE`)** | High-side `20 mΩ` `1 W` `2512` shunt + `INA180A2` (`50 V/V`) + `1.6 kHz` RC filter → **`1.00 V / A`** (`0–3.3 A`) |
| **Voltage Sensing (`V_SENSE`)** | `47 kΩ / 10 kΩ` 1% divider (`0.1754 V/V`) → **`0–18.81 V` to `0–3.3 V`** + `BAT54S` ADC clamp |
| **Temperature Sensing (`J3`)** | External `10 kΩ` NTC header (`B2B-XH-A`) with `10 kΩ` `3.3 V` pull-up + `BAT54S` clamp |
| **Auxiliary Logic Rail** | Integrated `40 V`-rated `3.3 V / 150 mA` LDO (`TPS7B6933-Q1`) — up to `25 mA` external load on `J2` at `24 V` |
| **MCU Control Interface (`J2`)** | Shrouded, keyed 6-pin JST-XH (`B6B-XH-A`): `3V3_AUX`, `GND`, `PWM_IN`, `V_SENSE`, `I_SENSE`, `TEMP_NTC` |
| **Schematic Verification** | **0 ERC Errors** in Altium Designer 26 ([sbc sematik.SchDoc](hardware/v2-altium/sbc%20sematik.SchDoc)) |

---

## What's New in Rev 2.0 vs. Rev 1.0 (KiCad Prototype)

Rev 1.0 was an early KiCad learning prototype with critical hardware vulnerabilities. Rev 2.0 resolves every electrical and interface gap:

| Subsystem | Rev 1.0 (KiCad Legacy) | Rev 2.0 (Altium Redesign) |
| --- | --- | --- |
| **Reverse-Battery Fault** | **Dead short** (`J2-2 → R9 → GND → D1 → L1 → D5 → J2-1`) | **Dual-protected:** `AOD409` P-MOSFET (`Q3`) + `10 V` Zener (`D3`) + **`4 A` battery fuse (`F2`)** |
| **Input Protection** | Lossy `SMA` Schottky diode (`D2`), no fuse, no TVS | **`4 A` SMD fuse (`F1`)** + **low-loss `AOD409` P-MOSFET (`Q1`)** + **`SMBJ33A` `600 W` TVS (`CR1`)** |
| **Buck Power Switch** | `IRF7404` (`-20 V` $V_{DSS}$ — unsafe margin near 20 V) | **`AOD409` (`-60 V / 40 mΩ`, `TO-252`)** + **`B560C-13-F` (`60 V / 5 A`, SMC)** freewheeling & back-feed diodes |
| **Gate Drive** | Single `BC847` + `470 Ω` pull-up (slow turn-off, `R2` overheats) | **Constant-current `BC817` shifter + `BC817/BC807` push-pull totem-pole** (`R14 = 330 Ω`, `CR5 = 10 V`) |
| **Current Sensing** | Low-side `LM358` (`2–7 mV` offset → `100–350 mA` error) + leaky `3.3 V` Zener | **High-side `INA180A2` (`50 V/V`, `BAT− = GND`)** + `20 mΩ` `1 W` `2512` shunt + `1.6 kHz` RC filter |
| **ADC & Logic Rail** | No `3.3 V` rail; `LM358` powered from `VIN` | **Dedicated `TPS7B6933-Q1` (`40 V → 3.3 V`) LDO** + **`BAT54S` dual Schottky ADC clamps** (`U2`, `U3`) |
| **MCU & Thermal I/O** | Floating `PWM_OUT` label, no physical control connector | **Shrouded `B6B-XH-A` (`J2`) MCU header** + **`B2B-XH-A` (`J3`) `10 kΩ` NTC header** |
| **Output Bulk Margin** | `220 µF / 16 V` (minimal margin for 12–14.8 V packs) | **`470 µF / 25 V` (`EEE-FK1E471P`)** + `22 µF / 25 V` `1206` MLCC + `100 nF` bypass + **`SMBJ18A` TVS (`CR3`)** |

---

## Schematic & 6-Block Architecture

<p align="center">
  <img src="docs/images/schematic_v2.png" alt="Smart Battery Charger Rev 2.0 — 6-Block Altium Schematic" width="100%" />
</p>

The schematic ([sbc sematik.SchDoc](hardware/v2-altium/sbc%20sematik.SchDoc)) is partitioned into **six modular functional blocks** with documented design notes and a complete net-label legend directly on the sheet:

1. **Input Protection (`J1`, `F1`, `Q1`, `D1`, `R3`, `CR1`, `C1–C3`, `R5`, `LED1`)**
   - Power enters at `J1` (`5.0 mm` screw terminal) through a `4 A` fast fuse (`F1`).
   - `Q1` (`AOD409`) provides low-loss reverse-polarity blocking with `D1` (`10 V` Zener) clamping $|V_{GS}| \le 10\,\text{V}$. `CR1` (`SMBJ33A`) is placed downstream on `VIN_PROT` so reverse wiring never blows `F1`.
2. **Buck Power Stage (`Q2`, `CR2`, `L1`, `C7`, `C8`, `C10`)**
   - `Q2` (`AOD409`) switches `VIN_PROT` onto `SW` into a `47 µH / 5.5 A` shielded molded inductor (`L1`) and `60 V / 5 A` Schottky freewheeling diode (`CR2`), filtered by `470 µF / 25 V` (`C7`) + `22 µF / 25 V` (`C8`) + `100 nF` (`C10`).
3. **Output & Battery Protection (`R7`, `CR4`, `CR3`, `Q3`, `D3`, `R8`, `F2`, `J4`)**
   - `R7` (`20 mΩ / 1 W` `2512`) senses output current cleanly on the high side, followed by `CR4` (`B560C-13-F`) to block battery back-discharge when `VIN` is unpowered.
   - `CR3` (`SMBJ18A`) clamps output surges while `Q3` (`AOD409` + `D3` + `R8`) and `F2` (`4 A` fuse) provide full reverse-battery and short-circuit protection at `J4`.
4. **3.3 V Auxiliary LDO (`U4`, `C11–C13`, `R15`, `LED2`)**
   - `U4` (`TPS7B6933QDBVRQ1`) regulates `VIN_PROT` (`up to 40 V`) down to a stable `3.3 V` rail (`3V3_AUX`) for `INA180A2`, ADC clamps, and NTC bias.
5. **High-Side Push-Pull Gate Driver (`U5–U7`, `CR5`, `R9–R14`)**
   - `U5` (`BC817-40`) with emitter degeneration `R14` (`330 Ω`) acts as a non-saturating `~7.7 mA` current sink across `15–24 V` `VIN`, driving a `10 V` clamped (`CR5`) complementary totem-pole buffer (`U7` `BC817-40` + `U6` `BC807-40`) for fast `< 100 ns` switching via `R11` (`10 Ω`).
6. **Sensing & MCU Interface (`U1`, `U2`, `U3`, `R1/R2/R4/R6`, `C4–C6/C9`, `J2`, `J3`)**
   - `U1` (`INA180A2IDBVR`, `50 V/V`) outputs `1.00 V/A` through a `1.6 kHz` RC filter (`R1 = 1 kΩ`, `C6 = 100 nF`) to `I_SENSE`.
   - `R2/R4` (`47 kΩ / 10 kΩ`) scales battery voltage `0–18.81 V → 0–3.3 V` (`V_SENSE`), and `R6` (`10 kΩ`) biases an external `10 kΩ` NTC on `J3` (`TEMP_NTC`); both are clamped to `GND` and `3V3_AUX` via `BAT54S` Schottky arrays (`U2`, `U3`).

### Connector Pinouts

| Connector | Type / MPN | Pinout |
| --- | --- | --- |
| **`J1` (DC Input)** | `1935161` (`5.0 mm` 2P THT) | `1`: `+VIN` (`15–24 V DC`) · `2`: `GND` |
| **`J4` (Battery Output)** | `1935161` (`5.0 mm` 2P THT) | `1`: `BAT+` (`3.0–14.8 V`) · `2`: `BAT−` (`GND`) |
| **`J2` (MCU Interface)** | `B6B-XH-A(LF)(SN)` (`2.50 mm` 6P Shrouded) | `1`: `3V3_AUX` · `2`: `GND` · `3`: `PWM_IN` · `4`: `V_SENSE` · `5`: `I_SENSE` · `6`: `TEMP_NTC` |
| **`J3` (NTC Thermistor)** | `B2B-XH-A` (`2.50 mm` 2P Shrouded) | `1`: `TEMP_NTC` (`10 kΩ` NTC) · `2`: `GND` |

---

## PCB Layout & 3D Renders (Rev 2.1 — 0 DRC)

The **95.0 × 55.0 mm**, **2-layer FR-4 (`2 oz / 70 µm` Cu)** PCB ([sbcpcb.PcbDoc](hardware/v2-altium/sbcpcb.PcbDoc)) is **fully routed in Altium Designer 26** with **54/54 footprints**, **`0` electrical DRC errors**, wide Top-layer `2 oz` power pours, differential Kelvin sensing, and an uninterrupted Bottom `GND` plane.

<p align="center">
  <img src="docs/images/pcb_v2_3d_top.png" alt="Smart Battery Charger Rev 2.1 — Altium 3D Routed Top View" width="100%" />
</p>

<p align="center">
  <img src="docs/images/pcb_v2_2d_routed.png" alt="Smart Battery Charger Rev 2.1 — Altium 2D Routed Top/Bottom Copper & Unbroken GND Plane" width="100%" />
</p>

| PCB Parameter | Rev 2.1 Specification |
| --- | --- |
| **Board Outline** | **`95.0 × 55.0 mm`**, `4× M3` NPTH corner mounting holes (`Ø3.2 mm` drill, `4.5 / 90.5`, `4.5 / 50.5 mm`) |
| **Stackup & Assembly** | **2-Layer FR-4**, `1.6 mm` total thickness, **`2 oz (70 µm)`** Top & Bottom Cu, Top-Side SMT |
| **Design Rules (JLCPCB)** | `0.25 mm` copper clearance, `PWR_HIGH` net class (`9` power nets), `0.8 / 0.4 mm` tented vias, `0.30 mm` board-edge clearance |
| **Footprint & Pin Verification** | **54/54** footprints imported (`0` generic placeholders); **`U5 / U7` (`BC817-40,215`) SOT-23 Pin `2↔3` (`C↔E`)** verified against Nexperia datasheet |
| **Routing & Power Integrity** | **`9` Top `2 oz` power pours** (tightly bounded `SW` island), **`R7 → U1` Kelvin differential sense pair**, short `80 kHz` gate drive, uninterrupted **Bottom `GND` plane** with multi-via banks on `CR2, C1, C7, CR1, CR3` |
| **Sign-Off Status** | **`0` unrouted nets / `0` electrical DRC errors** *(2 cosmetic footprint-library `.Designator` silkscreen warnings noted for final Gerber polish)* |

---

## Electrical & Control Simulation (MATLAB / Simulink)

A 100% native **MATLAB/Simulink (`R2026b`, `ode23t`, zero extra toolboxes required)** `80 kHz` switching model ([SmartBatteryCharger_Rev2.slx](simulation/simulink/SmartBatteryCharger_Rev2.slx)) validates the complete power path, parasitic drops, sensing chain, and anti-windup **CC → CV** charging transition for a **3S Li-ion pack (`10.8 V → 12.6 V`)** from a `24 V` supply.

<p align="center">
  <img src="docs/images/simulink_cc_cv.png" alt="Smart Battery Charger Rev 2.0 — Simulink CC/CV Charging Profile & ADC Signals" width="100%" />
</p>

<p align="center">
  <img src="docs/images/simulink_switching_80khz.png" alt="Smart Battery Charger Rev 2.0 — 80 kHz Inductor & Output Capacitor Switching Detail" width="100%" />
</p>

| Simulated Metric (`V_IN = 24 V`, `f_sw = 80 kHz`, `3S Li-ion`) | Verified Result |
| --- | --- |
| **CC Phase Charge Current (`5–15 ms`)** | **`2.940 A`** *(target `3.00 A`)* |
| **CC → CV Transition Time** | **`14.77 ms`** *(time-scaled `C_bat = 40 mF` pack)* |
| **CV Phase Terminal Voltage (`35–68 ms`)** | **`12.6909 V`** *(target `12.60 V`, max `12.7111 V`)* |
| **End-of-Charge Taper Current (`t = 70 ms`)** | **`0.000 A`** *(cleanly crosses `C/10 = 0.30 A`)* |
| **`I_SENSE` ADC Range (`INA180A2` + `1.6 kHz` RC)** | **`0.000 – 3.300 V`** *(strictly within `0–3.3 V`)* |
| **`V_SENSE` ADC Range (`47k / 10k` Divider)** | **`1.895 – 2.230 V`** *(strictly within `0–3.3 V`)* |
| **`80 kHz` Inductor Ripple ($\Delta I_L$, CC Phase)** | **`1.587 A`** p-p |
| **`80 kHz` Pre-Shunt Capacitor Ripple ($\Delta V_{pp}$)** | **`33.6 mV`** p-p |
| **CC-Phase Conduction Efficiency (`VIN → BAT`)** | **`89.56%`** *(`36.11 W / 40.32 W`)* |

> **Simulation Scope Notes:**
> - **Time Scaling:** To capture both `80 kHz` switching ripples and the full `CC → CV → C/10` taper in a single `70 ms` transient run, the 3S pack uses a scaled capacitance (`C_bat = 40 mF`, `R_int = 120 mΩ`).
> - **Efficiency Scope:** Conduction losses across `F1`, `Q1`, `Q2`, `CR2`, `L1` DCR, `C_out` ESR, `R7` shunt, `CR4`, `Q3`, and `F2` are modeled directly; MOSFET switching, gate-drive (`~7.7 mA`), and LDO quiescent losses are omitted, so real bench efficiency is expected around **`84–86%`**.
> - To reproduce locally, open [`simulation/simulink/SmartBatteryCharger_Rev2.slx`](simulation/simulink/SmartBatteryCharger_Rev2.slx) or run [`simulation/simulink/build_smart_charger_sim.m`](simulation/simulink/build_smart_charger_sim.m) in MATLAB.

---

## LTspice Worst-Case (-40..+85 °C) & Monte Carlo Analysis

<p align="center">
  <img src="docs/images/ltspice_worst_case.png" alt="Smart Battery Charger Rev 2.0 — LTspice Worst-Case & Monte Carlo" width="100%" />
</p>

Two batch SPICE decks in [`simulation/ltspice/`](simulation/ltspice/) validate extreme operating corners and component tolerances using **LTspice 26.1.1**:

- **Input Reverse Polarity & `80 kHz` Gate Driver (`-40 °C`, `+25 °C`, `+85 °C`)** ([`smart_charger_protection_wc.cir`](simulation/ltspice/smart_charger_protection_wc.cir)):
  - Under `-24 V` reverse input, `Q1` (`AOD409`) holds `V_IN_PROT = -0.35 nV` with only `66.4 pA` reverse fuse leakage (`F1` completely unstressed); under `+24 V / 3 A` forward load, `V_IN_PROT = 23.78–23.79 V`.
  - Across `-40..+85 °C`, the push-pull gate driver holds `Q2 V_GS(on)` cleanly at **`-9.19 V` to `-9.41 V`**, with average resistor dissipation **`6.2–7.3 mW`** on `R14 (330 Ω)` and **`22.8–22.9 mW`** on `R9 (1.8 kΩ)` (far below `0603` `100 mW` rating).
- **100-Run `1%` Tolerance Monte Carlo** ([`smart_charger_mc_sensing.cir`](simulation/ltspice/smart_charger_mc_sensing.cir)):
  - `V_SENSE` (`47 kΩ / 10 kΩ ±1%` at `12.60 V`): **`2.1784 – 2.2401 V`** (mean `2.2094 V`, $1\sigma = 15.88\,\text{mV}$).
  - `I_SENSE` (`20 mΩ ±1%` + `INA180A2 ±1%` + `150 µV` offset at `3.00 A`): **`2.9410 – 3.0565 V`** (mean `3.0002 V`, $1\sigma = 28.57\,\text{mV}$).

---

## Embedded Firmware (STM32 C99 — CC/CV State Machine)

A hardware-independent, MISRA-clean **C99 firmware stack** and **STM32 HAL template** live in [`firmware/stm32/`](firmware/stm32/), mapped directly to `J2` (`B6B-XH-A`):

- **Modules:** [`charger_config.h`](firmware/stm32/inc/charger_config.h) (`1S–3S Li-ion` / `12 V SLA` presets), [`charger_adc.c`](firmware/stm32/src/charger_adc.c) (12-bit scaling + Steinhart-Hart Beta `10 kΩ` NTC + open/short fault flags), [`charger_pi.c`](firmware/stm32/src/charger_pi.c) (anti-windup unified CC/CV PI), [`charger_fsm.c`](firmware/stm32/src/charger_fsm.c) (`IDLE → PRECHARGE → CC → CV → FULL / FAULT` with latched zero-duty protection), and [`main_stm32_hal.c`](firmware/stm32/src/main_stm32_hal.c) (`TIM1` `80 kHz` PWM + `ADC1` DMA + `USART2` telemetry).
- **Host Unit Tests Verified (`gcc -std=c99 -Wall -Wextra -Werror`):** All **27/27 assertions PASS** ([`test_charger_fsm.c`](firmware/stm32/tests/test_charger_fsm.c)), covering ADC/NTC accuracy, missing/reverse battery lockout (`0 V → FAULT`), deep-discharge precharge recovery (`8.4 V → 0.3 A → 3.0 A`), full closed-loop `CC → CV → FULL` (`V_max = 12.602 V`), and latched `OTP (60 °C)`, `OCP (4.0 A)`, `OVP (13.3 V)` shutdowns.

---

## Bill of Materials (BOM — Rev 2.0, 54 Components)

All components use global manufacturer part numbers (MPNs) verified on **Ultra Librarian** and **SnapMagic (SnapEDA)** for Altium Designer 26:

| Designator | Qty | Value / Description | MPN | Package | Function |
| --- | :---: | --- | --- | --- | --- |
| `Q1, Q2, Q3` | 3 | `-60 V / -26 A` P-MOSFET (`40 mΩ`) | `AOD409` | `TO-252` (DPAK) | Input RPP, Buck switch, Reverse-battery block |
| `F1, F2` | 2 | `4 A` Fast-Acting SMD Fuse | `0451004.MRL` | `2410` | Input & battery overcurrent protection |
| `CR1` | 1 | `33 V / 600 W` Unidirectional TVS | `SMBJ33A` | `SMB` (DO-214AA) | Input surge / load-dump suppression |
| `CR3` | 1 | `18 V / 600 W` Unidirectional TVS | `SMBJ18A` | `SMB` (DO-214AA) | Battery-side OVP / surge clamp |
| `CR2, CR4` | 2 | `60 V / 5 A` Schottky Diode | `B560C-13-F` | `SMC` (DO-214AB) | Buck freewheeling & back-feed blocking |
| `D1, D3, CR5` | 3 | `10 V / 500 mW` Zener Diode | `BZT52C10-7-F` | `SOD-123` | `Q1`/`Q3` $V_{GS}$ & gate-drive clamp |
| `U2, U3` | 2 | `30 V / 200 mA` Dual Series Schottky | `BAT54S-7-F` | `SOT-23` | `V_SENSE` & `TEMP_NTC` ADC clamping |
| `U5, U7` | 2 | `45 V / 500 mA` NPN BJT | `BC817-40,215` | `SOT-23` | Gate level-shifter & push-pull high-side |
| `U6` | 1 | `-45 V / -500 mA` PNP BJT | `BC807-40,215` | `SOT-23` | Gate push-pull low-side (fast turn-on) |
| `U1` | 1 | High-Side Current Sense Amp (`50 V/V`) | `INA180A2IDBVR` | `SOT-23-5` | Precision `1.00 V/A` current sensing |
| `U4` | 1 | `40 V` In, `3.3 V / 150 mA` LDO | `TPS7B6933QDBVRQ1` | `SOT-23-5` | Auxiliary `3.3 V` sensing & logic rail |
| `L1` | 1 | `47 µH / 5.5 A` Shielded Inductor | `SRP1265A-470M` | `1265` (`13.8×12.8 mm`) | Main buck power inductor |
| `R7` | 1 | `0.02 Ω (20 mΩ)` `1%` `1 W` Shunt | `RL2512FK-070R02L` | `2512` | High-side current-sense shunt |
| `C1` | 1 | `220 µF / 50 V` SMD Electrolytic | `EEE-FK1H221P` | `Ø10×10.2 mm` | Input bulk storage |
| `C7` | 1 | `470 µF / 25 V` SMD Electrolytic | `EEE-FK1E471P` | `Ø10×10.2 mm` | Output bulk filtering |
| `C2` | 1 | `10 µF / 50 V` MLCC | `CL31A106KBHNNNE` | `1206` | Input HF decoupling |
| `C8, C11` | 2 | `22 µF / 25 V` X5R MLCC | `CL31A226KAHNNNE` | `1206` | Output & LDO output stability caps |
| `C12` | 1 | `1 µF / 50 V` X7R MLCC | `CL21B105KBFNNNE` | `0805` | `U4` LDO input decoupling |
| `C3–C6, C9, C10, C13` | 7 | `100 nF / 50 V` X7R MLCC | `CC0603KRX7R9BB104` | `0603` | Local bypass & ADC RC filters |
| `R3, R8` | 2 | `100 kΩ` `1%` | `RC0603FR-07100KL` | `0603` | `Q1` & `Q3` gate pull-downs |
| `R2` | 1 | `47 kΩ` `1%` | `RC0603FR-0747KL` | `0603` | `V_SENSE` divider upper resistor |
| `R4, R5, R6, R12, R13` | 5 | `10 kΩ` `1%` | `RC0603FR-0710KL` | `0603` | `V_SENSE` lower, `LED1`, `NTC`, `Q2`/`U5` pull-ups/downs |
| `R9` | 1 | `1.8 kΩ` `1%` | `RC0603FR-071K8L` | `0603` | Gate-driver high-side pull-up |
| `R1, R10, R15` | 3 | `1 kΩ` `1%` | `RC0603FR-071KL` | `0603` | `I_SENSE` RC, `PWM_IN` series, `LED2` |
| `R14` | 1 | `330 Ω` `1%` | `RC0603FR-07330RL` | `0603` | `U5` emitter current-source resistor |
| `R11` | 1 | `10 Ω` `1%` | `RC0603FR-0710RL` | `0603` | `Q2` gate damping resistor |
| `LED1, LED2` | 2 | Emerald Green LED | `19-217/GHC-YR1S2/3T` | `0603` | `VIN_PROT` & `3V3_AUX` power indicators |
| `J1, J4` | 2 | 2-Pin `5.0 mm` Screw Terminal | `1935161` | THT `5.0 mm` | `VIN` & `BAT` power terminals |
| `J2` | 1 | 6-Pin `2.50 mm` Shrouded Header | `B6B-XH-A(LF)(SN)` | THT `2.50 mm` | Keyed MCU control & ADC header |
| `J3` | 1 | 2-Pin `2.50 mm` Shrouded Header | `B2B-XH-A` | THT `2.50 mm` | External `10 kΩ` NTC header |

---

## Development Status & Roadmap

- [x] **Rev 1.0 — KiCad 10 Prototype Archive** (`hardware/v1-kicad-legacy/`)
- [x] **Rev 2.0 — Altium Designer 26 Modular 6-Block Schematic** (`0 ERC errors`, verified MPNs & pinouts)
- [x] **Rev 2.0 — MATLAB/Simulink `80 kHz` CC/CV & ADC Verification** (`simulation/simulink/`)
- [x] **Rev 2.0 — LTspice Worst-Case (`-40..+85 °C`) & 100-Run Monte Carlo Analysis** (`simulation/ltspice/`)
- [x] **Rev 2.0 — STM32 C99 CC/CV Control Firmware & Host Unit Tests (`27/27` Pass)** (`firmware/stm32/`)
- [x] **Rev 2.1 — `95.0 × 55.0 mm` `2-Layer / 2 oz` Cu PCB Placement, Full Routing & `0 DRC`** (`hardware/v2-altium/sbcpcb.PcbDoc`):
  - `54/54` footprints, `4× M3` NPTH holes, `BC817` SOT-23 Pin `2↔3` verified, `PWR_HIGH` net class.
  - Broad `2 oz` Top copper pours (`VIN_RAW`, `VIN_FUSED`, `VIN_PROT`, tightly bounded `SW`, `VOUT_BUCK`, `SHUNT_OUT`, `BAT_PROT`, `BAT_FUSED`, `BAT_RAW`).
  - Dedicated differential **Kelvin sense pair** (`R7 → U1`), short `80 kHz` gate drive, uninterrupted **Bottom `GND` plane** with `0.8 / 0.4 mm` tented stitching via banks, `0` electrical DRC errors.
- [ ] **Rev 2.1 — JLCPCB Manufacturing Package:** Export verified Gerbers (`.GKO`), NC Drill, JLCPCB BOM (LCSC part numbers), and CPL Pick & Place files.
- [ ] **Rev 2.2 — MCU CC/CV Firmware & Bench Bring-Up:** Publish `STM32`/`ESP32` `80 kHz` CC/CV control firmware alongside bench efficiency, thermal imaging, and ripple scope captures.

---

## Repository Structure

- `docs/images/` — Rev 2.1 Nano Banana 3D hero render (`pcb_v2_hero_3d.jpg`), Altium 3D/2D routed PCB (`pcb_v2_3d_top.png`, `pcb_v2_2d_routed.png`), 6-block schematic (`schematic_v2.png`), Simulink CC/CV & `80 kHz` plots, LTspice worst-case/Monte Carlo (`ltspice_worst_case.png`), and `v1-kicad/` renders
- `firmware/stm32/` — Modular C99 CC/CV state machine, STM32 HAL integration template, `Makefile`, and unit test suite (`27/27` assertions pass)
- `hardware/v2-altium/` — Altium Designer 26 project (`Smart Battery Charger.PrjPcb`, `sbc sematik.SchDoc`, `sbcpcb.PcbDoc` — `95 × 55 mm` fully routed, `0 ERC / 0 DRC`)
- `hardware/v1-kicad-legacy/` — Original KiCad 10 prototype (`Smartbattrycharger.kicad_*`) preserved for design evolution reference
- `simulation/simulink/` — Native MATLAB/Simulink `80 kHz` CC/CV model ([SmartBatteryCharger_Rev2.slx](simulation/simulink/SmartBatteryCharger_Rev2.slx)) and build/plot script ([build_smart_charger_sim.m](simulation/simulink/build_smart_charger_sim.m))
- `simulation/ltspice/` — LTspice worst-case (`-40..+85 °C`), Monte Carlo (`N=100`) `.cir` decks and MATLAB plotting script ([plot_ltspice_charger.m](simulation/ltspice/plot_ltspice_charger.m))
- `LICENSE` — MIT License

---

## Safety Disclaimer

> [!WARNING]
> This is an **open-source hardware design** shared for educational, engineering, and prototyping purposes. Lithium-ion and lead-acid batteries store high energy and pose fire, explosion, and thermal-runaway hazards if overcharged, over-discharged, shorted, or wired incorrectly. At **Rev 2.1 (Fully Routed)**, the Altium schematic, Simulink/LTspice simulations, STM32 C99 unit tests, and 2-layer `2 oz` Cu PCB routing are complete (`0` electrical DRC errors), while **JLCPCB Gerber/BOM/CPL release and physical bench qualification are pending**. Independently validate all PCB rules, component ratings, firmware protections, and thermal limits before connecting a real battery. All use is at your own risk.

---

## License

Licensed under the [MIT License](LICENSE) — Copyright © 2026 **Hasan Berk Daşar**.
