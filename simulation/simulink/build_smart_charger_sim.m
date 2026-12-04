%% Smart Battery Charger Rev 2.0 - Native Simulink CC/CV Switching Simulation
% Hardware parameters matched to Smart Battery Charger Rev 2.0 (Altium):
%   VIN = 24.0 V, F1 + Q1 (AOD409) path = 0.07 Ohm, Q2 (AOD409) Rsw = 0.04 Ohm
%   CR2 (B560C-13-F) Vf = 0.50 V, R = 0.03 Ohm, f_sw = 80 kHz
%   L1 (SRP1265A-470M) L = 47 uH, DCR = 0.055 Ohm
%   Cout = C7 (470 uF) + C8 (22 uF) = 492 uF, ESR_eff = 0.020 Ohm
%   R7 Shunt = 0.020 Ohm, CR4 (B560C-13-F) Vf = 0.50 V, R = 0.03 Ohm
%   Q3 (AOD409) + F2 = 0.07 Ohm, 3S Li-ion fast-time-scale model (10.8V -> 12.6V)
%   Sensing: U1 INA180A2 (50 V/V -> 1.00 V/A, RC fc=1.6kHz), R2/R4 (47k/10k -> 0.1754 V/V)

clear; clc; close all;

outDir = fileparts(mfilename('fullpath'));
if isempty(outDir), outDir = pwd; end
modelName = 'SmartBatteryCharger_Rev2';
slxPath   = fullfile(outDir, [modelName '.slx']);
pngCCCV   = fullfile(outDir, 'SmartCharger_CC_CV_Sim_Results.png');
pngSwitch = fullfile(outDir, 'SmartCharger_Switching_Detail.png');

if bdIsLoaded(modelName)
    close_system(modelName, 0);
end
if exist(slxPath, 'file')
    delete(slxPath);
end

%% Hardware Parameters
V_IN      = 24.0;
R_in      = 0.07;       % F1 + Q1 (AOD409)
R_sw      = 0.04;       % Q2 (AOD409)
V_f_cr2   = 0.50;       % CR2 (B560C-13-F)
R_cr2     = 0.03;
f_sw      = 80e3;       % 80 kHz PWM
L_val     = 47e-6;      % L1 (SRP1265A-470M)
R_DCR     = 0.055;
C_out     = 492e-6;     % C7 (470 uF) + C8 (22 uF)
R_ESR     = 0.020;

R_shunt   = 0.020;      % R7 (RL2512FK-070R02L)
V_f_cr4   = 0.50;       % CR4 (B560C-13-F) back-feed block
R_cr4     = 0.030;
R_q3_f2   = 0.070;      % Q3 (AOD409) + F2 (4A fuse)
R_int     = 0.120;      % 3S Li-ion pack internal resistance
R_series  = R_shunt + R_cr4 + R_q3_f2 + R_int; % 0.240 Ohm
R_bat_tot = R_q3_f2 + R_int;                   % 0.190 Ohm (BAT_PROT to OCV)
C_bat     = 0.04;       % Scaled 3S pack capacitance for 70ms CC->CV run
V_ocv0    = 10.8;       % Initial 3S OCV (3.6 V/cell)

% Sensing & References (3.3 V ADC standard)
G_ina180  = 50.0;                  % INA180A2 gain -> 0.02 * 50 = 1.00 V/A
tau_rc    = 1e3 * 100e-9;          % R1=1k, C6=100nF -> 100 us (fc = 1.59 kHz)
k_vdiv    = 10.0 / (47.0 + 10.0);  % R4 / (R2 + R4) = 0.175439 V/V
I_ref_adc = 3.00;                  % 3.00 A CC target (3.00 V)
V_ref_adc = 12.60 * k_vdiv;        % 12.60 V CV target (2.2105 V)

% Unified Anti-Windup CC/CV PI Controller (gain-equalized below 1.05kHz LC pole)
K_scale_I = 1.0;
K_scale_V = 25.0;
Kp_chg    = 0.012;
Ki_chg    = 50.0;

%% Build Simulink Model
new_system(modelName);
load_system(modelName);

hws = get_param(modelName, 'ModelWorkspace');
vars = {'V_IN','R_in','R_sw','V_f_cr2','R_cr2','f_sw','L_val','R_DCR', ...
        'C_out','R_ESR','R_shunt','V_f_cr4','R_cr4','R_q3_f2','R_int', ...
        'R_series','R_bat_tot','C_bat','V_ocv0','G_ina180','tau_rc', ...
        'k_vdiv','I_ref_adc','V_ref_adc','K_scale_I','K_scale_V','Kp_chg','Ki_chg'};
for k = 1:numel(vars)
    hws.assignin(vars{k}, eval(vars{k}));
end

set_param(modelName, ...
    'SolverType', 'Variable-step', ...
    'Solver', 'ode23t', ...
    'StartTime', '0.0', ...
    'StopTime', '0.070', ...
    'MaxStep', '500e-9', ...
    'RelTol', '1e-4', ...
    'AbsTol', '1e-6', ...
    'SaveTime', 'on', ...
    'TimeSaveName', 'tout', ...
    'SaveOutput', 'on', ...
    'OutputSaveName', 'yout', ...
    'SaveFormat', 'Dataset');

%% 1. Subsystem: CC_CV_PI_Controller
subCtrl = [modelName '/CC_CV_PI_Controller'];
add_block('simulink/Ports & Subsystems/Subsystem', subCtrl);
delete_line(subCtrl, 'In1/1', 'Out1/1');
set_param([subCtrl '/In1'], 'Name', 'I_SENSE');
add_block('simulink/Sources/In1', [subCtrl '/V_SENSE']);
set_param([subCtrl '/Out1'], 'Name', 'Duty');

add_block('simulink/Sources/Constant', [subCtrl '/I_Ref'], 'Value', 'I_ref_adc');
add_block('simulink/Sources/Constant', [subCtrl '/V_Ref'], 'Value', 'V_ref_adc');
add_block('simulink/Math Operations/Sum', [subCtrl '/Err_I'], 'Inputs', '+-');
add_block('simulink/Math Operations/Sum', [subCtrl '/Err_V'], 'Inputs', '+-');
add_block('simulink/Math Operations/Gain', [subCtrl '/Scale_I'], 'Gain', 'K_scale_I');
add_block('simulink/Math Operations/Gain', [subCtrl '/Scale_V'], 'Gain', 'K_scale_V');
add_block('simulink/Math Operations/MinMax', [subCtrl '/MinErr'], 'Function', 'min', 'Inputs', '2');
add_block('simulink/Continuous/PID Controller', [subCtrl '/PI_CC_CV'], ...
    'Controller', 'PI', ...
    'P', 'Kp_chg', ...
    'I', 'Ki_chg', ...
    'InitialConditionForIntegrator', '0.53', ...
    'LimitOutput', 'on', ...
    'UpperSaturationLimit', '0.85', ...
    'LowerSaturationLimit', '0.0', ...
    'AntiWindupMode', 'clamping');

add_line(subCtrl, 'I_Ref/1', 'Err_I/1');
add_line(subCtrl, 'I_SENSE/1', 'Err_I/2');
add_line(subCtrl, 'Err_I/1', 'Scale_I/1');

add_line(subCtrl, 'V_Ref/1', 'Err_V/1');
add_line(subCtrl, 'V_SENSE/1', 'Err_V/2');
add_line(subCtrl, 'Err_V/1', 'Scale_V/1');

add_line(subCtrl, 'Scale_I/1', 'MinErr/1');
add_line(subCtrl, 'Scale_V/1', 'MinErr/2');
add_line(subCtrl, 'MinErr/1', 'PI_CC_CV/1');
add_line(subCtrl, 'PI_CC_CV/1', 'Duty/1');
Simulink.BlockDiagram.arrangeSystem(subCtrl);

%% 2. Subsystem: PWM_Generator_80kHz
subPWM = [modelName '/PWM_Generator_80kHz'];
add_block('simulink/Ports & Subsystems/Subsystem', subPWM);
delete_line(subPWM, 'In1/1', 'Out1/1');
set_param([subPWM '/In1'], 'Name', 'Duty');
set_param([subPWM '/Out1'], 'Name', 'PWM');

add_block('simulink/Sources/Clock', [subPWM '/Clock']);
add_block('simulink/Math Operations/Gain', [subPWM '/Freq'], 'Gain', 'f_sw');
add_block('simulink/Sources/Constant', [subPWM '/One'], 'Value', '1.0');
add_block('simulink/Math Operations/Math Function', [subPWM '/Sawtooth'], 'Operator', 'rem');
add_block('simulink/Logic and Bit Operations/Relational Operator', [subPWM '/Cmp'], ...
    'Operator', '>=');
add_block('simulink/Signal Attributes/Data Type Conversion', [subPWM '/ToDouble'], ...
    'OutDataTypeStr', 'double');

add_line(subPWM, 'Clock/1', 'Freq/1');
add_line(subPWM, 'Freq/1', 'Sawtooth/1');
add_line(subPWM, 'One/1', 'Sawtooth/2');
add_line(subPWM, 'Duty/1', 'Cmp/1');
add_line(subPWM, 'Sawtooth/1', 'Cmp/2');
add_line(subPWM, 'Cmp/1', 'ToDouble/1');
add_line(subPWM, 'ToDouble/1', 'PWM/1');
Simulink.BlockDiagram.arrangeSystem(subPWM);

%% 3. Subsystem: Buck_And_Battery_Plant
subPlant = [modelName '/Buck_And_Battery_Plant'];
add_block('simulink/Ports & Subsystems/Subsystem', subPlant);
delete_line(subPlant, 'In1/1', 'Out1/1');
set_param([subPlant '/In1'], 'Name', 'PWM');
set_param([subPlant '/Out1'], 'Name', 'VOUT_BUCK');
add_block('simulink/Sinks/Out1', [subPlant '/I_BAT']);
add_block('simulink/Sinks/Out1', [subPlant '/V_BAT_PROT']);
add_block('simulink/Sinks/Out1', [subPlant '/V_OCV']);
add_block('simulink/Sinks/Out1', [subPlant '/I_L']);
add_block('simulink/Sinks/Out1', [subPlant '/I_IN']);

% State Integrators
add_block('simulink/Continuous/Integrator', [subPlant '/Int_IL'], ...
    'InitialCondition', '0', 'LimitOutput', 'on', ...
    'LowerSaturationLimit', '0', 'UpperSaturationLimit', '20');
add_block('simulink/Continuous/Integrator', [subPlant '/Int_VC'], ...
    'InitialCondition', '11.2', 'LimitOutput', 'on', ...
    'LowerSaturationLimit', '0', 'UpperSaturationLimit', '30');
add_block('simulink/Continuous/Integrator', [subPlant '/Int_Vocv'], ...
    'InitialCondition', 'V_ocv0', 'LimitOutput', 'on', ...
    'LowerSaturationLimit', '5', 'UpperSaturationLimit', '20');

% V_cap_oc = V_C + I_L * R_ESR
add_block('simulink/Math Operations/Gain', [subPlant '/G_ESR'], 'Gain', 'R_ESR');
add_block('simulink/Math Operations/Sum', [subPlant '/Vcap_OC'], 'Inputs', '++');
add_line(subPlant, 'Int_IL/1', 'G_ESR/1');
add_line(subPlant, 'Int_VC/1', 'Vcap_OC/1');
add_line(subPlant, 'G_ESR/1', 'Vcap_OC/2');

% V_thresh = V_ocv + V_f_cr4
add_block('simulink/Sources/Constant', [subPlant '/C_Vf4'], 'Value', 'V_f_cr4');
add_block('simulink/Math Operations/Sum', [subPlant '/V_thresh'], 'Inputs', '++');
add_line(subPlant, 'Int_Vocv/1', 'V_thresh/1');
add_line(subPlant, 'C_Vf4/1', 'V_thresh/2');

% Forward conduction voltage:
% Vout_fwd = (V_C/R_ESR + I_L + V_thresh/R_series) / (1/R_ESR + 1/R_series)
add_block('simulink/Math Operations/Gain', [subPlant '/G_VC_div_ESR'], 'Gain', '1/R_ESR');
add_block('simulink/Math Operations/Gain', [subPlant '/G_Vth_div_Rs'], 'Gain', '1/R_series');
add_block('simulink/Math Operations/Sum', [subPlant '/Sum_Num'], 'Inputs', '+++');
add_block('simulink/Math Operations/Gain', [subPlant '/G_Vout_fwd'], 'Gain', '1/(1/R_ESR + 1/R_series)');
add_line(subPlant, 'Int_VC/1', 'G_VC_div_ESR/1');
add_line(subPlant, 'V_thresh/1', 'G_Vth_div_Rs/1');
add_line(subPlant, 'G_VC_div_ESR/1', 'Sum_Num/1');
add_line(subPlant, 'Int_IL/1', 'Sum_Num/2');
add_line(subPlant, 'G_Vth_div_Rs/1', 'Sum_Num/3');
add_line(subPlant, 'Sum_Num/1', 'G_Vout_fwd/1');

% Ibat_fwd = (Vout_fwd - V_thresh) / R_series
add_block('simulink/Math Operations/Sum', [subPlant '/Delta_Vbat'], 'Inputs', '+-');
add_block('simulink/Math Operations/Gain', [subPlant '/G_Ibat_fwd'], 'Gain', '1/R_series');
add_line(subPlant, 'G_Vout_fwd/1', 'Delta_Vbat/1');
add_line(subPlant, 'V_thresh/1', 'Delta_Vbat/2');
add_line(subPlant, 'Delta_Vbat/1', 'G_Ibat_fwd/1');

% Conduction check: Cond = Vcap_OC - V_thresh > 0
add_block('simulink/Math Operations/Sum', [subPlant '/Cond_Diff'], 'Inputs', '+-');
add_line(subPlant, 'Vcap_OC/1', 'Cond_Diff/1');
add_line(subPlant, 'V_thresh/1', 'Cond_Diff/2');

add_block('simulink/Sources/Constant', [subPlant '/Zero_I'], 'Value', '0');
add_block('simulink/Signal Routing/Switch', [subPlant '/Sw_Vout'], ...
    'Criteria', 'u2 > Threshold', 'Threshold', '0');
add_block('simulink/Signal Routing/Switch', [subPlant '/Sw_Ibat'], ...
    'Criteria', 'u2 > Threshold', 'Threshold', '0');

add_line(subPlant, 'G_Vout_fwd/1', 'Sw_Vout/1');
add_line(subPlant, 'Cond_Diff/1', 'Sw_Vout/2');
add_line(subPlant, 'Vcap_OC/1', 'Sw_Vout/3');

add_line(subPlant, 'G_Ibat_fwd/1', 'Sw_Ibat/1');
add_line(subPlant, 'Cond_Diff/1', 'Sw_Ibat/2');
add_line(subPlant, 'Zero_I/1', 'Sw_Ibat/3');

% dV_ocv/dt = I_BAT / C_bat
add_block('simulink/Math Operations/Gain', [subPlant '/InvCbat'], 'Gain', '1/C_bat');
add_line(subPlant, 'Sw_Ibat/1', 'InvCbat/1');
add_line(subPlant, 'InvCbat/1', 'Int_Vocv/1');

% V_BAT_PROT = V_ocv + I_BAT * (R_int + R_q3_f2)
add_block('simulink/Math Operations/Gain', [subPlant '/Drop_Bat'], 'Gain', 'R_bat_tot');
add_block('simulink/Math Operations/Sum', [subPlant '/Calc_VbatProt'], 'Inputs', '++');
add_line(subPlant, 'Sw_Ibat/1', 'Drop_Bat/1');
add_line(subPlant, 'Int_Vocv/1', 'Calc_VbatProt/1');
add_line(subPlant, 'Drop_Bat/1', 'Calc_VbatProt/2');

% dV_C/dt = (I_L - I_BAT) / C_out
add_block('simulink/Math Operations/Sum', [subPlant '/CapCurr'], 'Inputs', '+-');
add_block('simulink/Math Operations/Gain', [subPlant '/InvC'], 'Gain', '1/C_out');
add_line(subPlant, 'Int_IL/1', 'CapCurr/1');
add_line(subPlant, 'Sw_Ibat/1', 'CapCurr/2');
add_line(subPlant, 'CapCurr/1', 'InvC/1');
add_line(subPlant, 'InvC/1', 'Int_VC/1');

% Buck Switching Node V_SW
add_block('simulink/Sources/Constant', [subPlant '/C_VIN'], 'Value', 'V_IN');
add_block('simulink/Math Operations/Gain', [subPlant '/Drop_ON'], 'Gain', 'R_in + R_sw');
add_block('simulink/Math Operations/Sum', [subPlant '/Calc_Von'], 'Inputs', '+-');
add_line(subPlant, 'C_VIN/1', 'Calc_Von/1');
add_line(subPlant, 'Int_IL/1', 'Drop_ON/1');
add_line(subPlant, 'Drop_ON/1', 'Calc_Von/2');

add_block('simulink/Sources/Constant', [subPlant '/C_Vf2'], 'Value', '-V_f_cr2');
add_block('simulink/Math Operations/Gain', [subPlant '/Drop_FW'], 'Gain', 'R_cr2');
add_block('simulink/Math Operations/Sum', [subPlant '/Calc_Vfw'], 'Inputs', '+-');
add_line(subPlant, 'C_Vf2/1', 'Calc_Vfw/1');
add_line(subPlant, 'Int_IL/1', 'Drop_FW/1');
add_line(subPlant, 'Drop_FW/1', 'Calc_Vfw/2');

add_block('simulink/Signal Routing/Switch', [subPlant '/Sw_DCM'], ...
    'Criteria', 'u2 > Threshold', 'Threshold', '1e-4');
add_line(subPlant, 'Calc_Vfw/1', 'Sw_DCM/1');
add_line(subPlant, 'Int_IL/1', 'Sw_DCM/2');
add_line(subPlant, 'Sw_Vout/1', 'Sw_DCM/3');

add_block('simulink/Signal Routing/Switch', [subPlant '/Sw_PWM'], ...
    'Criteria', 'u2 > Threshold', 'Threshold', '0.5');
add_line(subPlant, 'Calc_Von/1', 'Sw_PWM/1');
add_line(subPlant, 'PWM/1', 'Sw_PWM/2');
add_line(subPlant, 'Sw_DCM/1', 'Sw_PWM/3');

% dI_L/dt = (V_SW - VOUT_BUCK - I_L*R_DCR) / L
add_block('simulink/Math Operations/Gain', [subPlant '/Drop_DCR'], 'Gain', 'R_DCR');
add_block('simulink/Math Operations/Sum', [subPlant '/IndVolt'], 'Inputs', '+--');
add_block('simulink/Math Operations/Gain', [subPlant '/InvL'], 'Gain', '1/L_val');
add_line(subPlant, 'Sw_PWM/1', 'IndVolt/1');
add_line(subPlant, 'Sw_Vout/1', 'IndVolt/2');
add_line(subPlant, 'Int_IL/1', 'Drop_DCR/1');
add_line(subPlant, 'Drop_DCR/1', 'IndVolt/3');
add_line(subPlant, 'IndVolt/1', 'InvL/1');
add_line(subPlant, 'InvL/1', 'Int_IL/1');

% I_IN = (PWM > 0.5) ? I_L : 0
add_block('simulink/Signal Routing/Switch', [subPlant '/Sw_Iin'], ...
    'Criteria', 'u2 > Threshold', 'Threshold', '0.5');
add_line(subPlant, 'Int_IL/1', 'Sw_Iin/1');
add_line(subPlant, 'PWM/1', 'Sw_Iin/2');
add_line(subPlant, 'Zero_I/1', 'Sw_Iin/3');

% Outputs
add_line(subPlant, 'Sw_Vout/1', 'VOUT_BUCK/1');
add_line(subPlant, 'Sw_Ibat/1', 'I_BAT/1');
add_line(subPlant, 'Calc_VbatProt/1', 'V_BAT_PROT/1');
add_line(subPlant, 'Int_Vocv/1', 'V_OCV/1');
add_line(subPlant, 'Int_IL/1', 'I_L/1');
add_line(subPlant, 'Sw_Iin/1', 'I_IN/1');
Simulink.BlockDiagram.arrangeSystem(subPlant);

%% 4. Subsystem: Sensing_INA180_And_Divider
subSense = [modelName '/Sensing_INA180_And_Divider'];
add_block('simulink/Ports & Subsystems/Subsystem', subSense);
delete_line(subSense, 'In1/1', 'Out1/1');
set_param([subSense '/In1'], 'Name', 'I_BAT');
add_block('simulink/Sources/In1', [subSense '/V_BAT_PROT']);
set_param([subSense '/Out1'], 'Name', 'I_SENSE');
add_block('simulink/Sinks/Out1', [subSense '/V_SENSE']);

% I_SENSE path: I_BAT * R_shunt * G_ina180 -> Sat(0..3.3) -> RC LPF (1/(tau_rc*s+1))
add_block('simulink/Math Operations/Gain', [subSense '/INA180_Gain'], 'Gain', 'R_shunt * G_ina180');
add_block('simulink/Discontinuities/Saturation', [subSense '/Clamp_I'], ...
    'UpperLimit', '3.3', 'LowerLimit', '0.0');
add_block('simulink/Continuous/Transfer Fcn', [subSense '/RC_Filter_I'], ...
    'Numerator', '[1]', 'Denominator', '[tau_rc 1]');

add_line(subSense, 'I_BAT/1', 'INA180_Gain/1');
add_line(subSense, 'INA180_Gain/1', 'Clamp_I/1');
add_line(subSense, 'Clamp_I/1', 'RC_Filter_I/1');
add_line(subSense, 'RC_Filter_I/1', 'I_SENSE/1');

% V_SENSE path: V_BAT_PROT * (10/57) -> Sat(0..3.3)
add_block('simulink/Math Operations/Gain', [subSense '/V_Divider'], 'Gain', 'k_vdiv');
add_block('simulink/Discontinuities/Saturation', [subSense '/Clamp_V'], ...
    'UpperLimit', '3.3', 'LowerLimit', '0.0');

add_line(subSense, 'V_BAT_PROT/1', 'V_Divider/1');
add_line(subSense, 'V_Divider/1', 'Clamp_V/1');
add_line(subSense, 'Clamp_V/1', 'V_SENSE/1');
Simulink.BlockDiagram.arrangeSystem(subSense);

%% 5. Top-Level Wiring + Outports + Scopes
add_block('simulink/Sinks/Out1', [modelName '/Out_VOUT_BUCK']);
add_block('simulink/Sinks/Out1', [modelName '/Out_IBAT']);
add_block('simulink/Sinks/Out1', [modelName '/Out_VBAT_PROT']);
add_block('simulink/Sinks/Out1', [modelName '/Out_VOCV']);
add_block('simulink/Sinks/Out1', [modelName '/Out_IL']);
add_block('simulink/Sinks/Out1', [modelName '/Out_IIN']);
add_block('simulink/Sinks/Out1', [modelName '/Out_ISENSE']);
add_block('simulink/Sinks/Out1', [modelName '/Out_VSENSE']);
add_block('simulink/Sinks/Out1', [modelName '/Out_Duty']);

add_block('simulink/Sinks/Scope', [modelName '/Scope_Charger'], 'NumInputPorts', '4');

add_line(modelName, 'CC_CV_PI_Controller/1', 'PWM_Generator_80kHz/1');
add_line(modelName, 'PWM_Generator_80kHz/1', 'Buck_And_Battery_Plant/1');
add_line(modelName, 'Buck_And_Battery_Plant/2', 'Sensing_INA180_And_Divider/1');
add_line(modelName, 'Buck_And_Battery_Plant/3', 'Sensing_INA180_And_Divider/2');
add_line(modelName, 'Sensing_INA180_And_Divider/1', 'CC_CV_PI_Controller/1');
add_line(modelName, 'Sensing_INA180_And_Divider/2', 'CC_CV_PI_Controller/2');

add_line(modelName, 'Buck_And_Battery_Plant/1', 'Out_VOUT_BUCK/1');
add_line(modelName, 'Buck_And_Battery_Plant/2', 'Out_IBAT/1');
add_line(modelName, 'Buck_And_Battery_Plant/3', 'Out_VBAT_PROT/1');
add_line(modelName, 'Buck_And_Battery_Plant/4', 'Out_VOCV/1');
add_line(modelName, 'Buck_And_Battery_Plant/5', 'Out_IL/1');
add_line(modelName, 'Buck_And_Battery_Plant/6', 'Out_IIN/1');
add_line(modelName, 'Sensing_INA180_And_Divider/1', 'Out_ISENSE/1');
add_line(modelName, 'Sensing_INA180_And_Divider/2', 'Out_VSENSE/1');
add_line(modelName, 'CC_CV_PI_Controller/1', 'Out_Duty/1');

add_line(modelName, 'Buck_And_Battery_Plant/3', 'Scope_Charger/1');
add_line(modelName, 'Buck_And_Battery_Plant/2', 'Scope_Charger/2');
add_line(modelName, 'Sensing_INA180_And_Divider/1', 'Scope_Charger/3');
add_line(modelName, 'Sensing_INA180_And_Divider/2', 'Scope_Charger/4');

Simulink.BlockDiagram.arrangeSystem(modelName);
save_system(modelName, slxPath);

%% Run Simulation
tic;
simOut = sim(modelName);
elapsed = toc;
fprintf('Simulation completed in %.2f s\n', elapsed);

t         = simOut.tout;
Vout_buck = simOut.yout{1}.Values.Data;
Ibat      = simOut.yout{2}.Values.Data;
Vbat      = simOut.yout{3}.Values.Data;
Vocv      = simOut.yout{4}.Values.Data;
IL        = simOut.yout{5}.Values.Data;
Iin       = simOut.yout{6}.Values.Data;
Isense    = simOut.yout{7}.Values.Data;
Vsense    = simOut.yout{8}.Values.Data;
Duty      = simOut.yout{9}.Values.Data;

%% Compute Verified Metrics
idx_cc   = (t >= 0.005) & (t <= 0.015);
idx_cv   = (t >= 0.035) & (t <= 0.068);
idx_zoom = (t >= 0.01200) & (t <= 0.01206);

cc_ibat_mean   = mean(Ibat(idx_cc));
cv_vbat_mean   = mean(Vbat(idx_cv));
cv_vbat_max    = max(Vbat);
ibat_end       = Ibat(end);
il_ripple_cc   = max(IL(idx_zoom)) - min(IL(idx_zoom));
vout_ripple_cc = (max(Vout_buck(idx_zoom)) - min(Vout_buck(idx_zoom))) * 1000;

% CC-phase Efficiency (from VIN to BAT_PROT)
idx_eff = (t >= 0.010) & (t <= 0.014);
P_bat_avg = trapz(t(idx_eff), Vbat(idx_eff) .* Ibat(idx_eff)) / (t(find(idx_eff,1,'last')) - t(find(idx_eff,1,'first')));
P_in_avg  = trapz(t(idx_eff), V_IN * Iin(idx_eff)) / (t(find(idx_eff,1,'last')) - t(find(idx_eff,1,'first')));
eff_cc    = 100 * P_bat_avg / P_in_avg;

% Approximate CC->CV transition time (first time Vbat >= 12.50 V)
idx_tr = find(Vbat >= 12.50, 1, 'first');
t_cc_cv_ms = t(idx_tr) * 1e3;

fprintf('--- SMART BATTERY CHARGER REV 2.0 METRICS ---\n');
fprintf('CC Phase Current (5-15ms)  : %.3f A (target 3.00 A)\n', cc_ibat_mean);
fprintf('CC -> CV Transition Time   : %.2f ms\n', t_cc_cv_ms);
fprintf('CV Phase Voltage (35-68ms) : %.4f V (max %.4f V, target 12.60 V)\n', cv_vbat_mean, cv_vbat_max);
fprintf('End Current @ t=70ms       : %.3f A\n', ibat_end);
fprintf('I_SENSE Range              : %.3f .. %.3f V (limit 0-3.3 V)\n', min(Isense), max(Isense));
fprintf('V_SENSE Range              : %.3f .. %.3f V (limit 0-3.3 V)\n', min(Vsense), max(Vsense));
fprintf('80kHz IL Ripple (CC)       : %.3f A\n', il_ripple_cc);
fprintf('80kHz VOUT_BUCK Ripple     : %.1f mV\n', vout_ripple_cc);
fprintf('CC Efficiency (VIN->BAT)   : %.2f %% (Pbat=%.2fW, Pin=%.2fW)\n', eff_cc, P_bat_avg, P_in_avg);

%% Plot 1: CC/CV Charging Profile + ADC Sensing Signals (300 DPI)
fig1 = figure('Color', 'w', 'Position', [100 100 1250 920], 'Visible', 'off');
try theme(fig1, 'light'); catch; end
tl1 = tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl1, 'Smart Battery Charger Rev 2.0 — Simulink CC/CV Charging Simulation (3S Li-ion, 24V In, 80kHz)', ...
    'FontSize', 13, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);

% Panel 1: Battery Voltage
nexttile;
patch([0 t_cc_cv_ms t_cc_cv_ms 0], [10.4 10.4 13.0 13.0], [0.90 0.95 1.00], 'EdgeColor', 'none', 'FaceAlpha', 0.6); hold on;
patch([t_cc_cv_ms 70 70 t_cc_cv_ms], [10.4 10.4 13.0 13.0], [0.92 0.99 0.92], 'EdgeColor', 'none', 'FaceAlpha', 0.6);
plot(t*1e3, Vbat, 'Color', [0.05 0.35 0.75], 'LineWidth', 1.8);
plot(t*1e3, Vocv, '--', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.3);
yline(12.60, ':', '12.60 V CV Target', 'Color', [0.1 0.5 0.1], 'LineWidth', 1.2);
xline(t_cc_cv_ms, '--', sprintf('CC -> CV (%.1f ms)', t_cc_cv_ms), 'Color', [0.3 0.3 0.3], 'LabelVerticalAlignment', 'bottom');
grid on; xlim([0 70]); ylim([10.5 13.0]);
ylabel('Voltage (V)');
legend('CC Phase', 'CV Phase', 'Terminal V_{BAT\_PROT}', 'Pack OCV', 'Location', 'southeast');
title(sprintf('Battery Terminal & OCV Voltage (CV Steady = %.3f V)', cv_vbat_mean));

% Panel 2: Charge Current
nexttile;
plot(t*1e3, Ibat, 'Color', [0.85 0.30 0.05], 'LineWidth', 1.8); hold on;
yline(3.00, ':', '3.00 A CC Target', 'Color', [0.7 0.2 0.0], 'LineWidth', 1.2);
yline(0.30, '--', '0.30 A (C/10 Termination)', 'Color', [0.2 0.5 0.2], 'LineWidth', 1.2);
xline(t_cc_cv_ms, '--', 'Color', [0.3 0.3 0.3]);
grid on; xlim([0 70]); ylim([0 3.6]);
ylabel('Charge Current I_{BAT} (A)');
title(sprintf('Charging Current Profile (CC = %.2f A -> CV Taper to %.2f A)', cc_ibat_mean, ibat_end));

% Panel 3: MCU ADC Signals (0 - 3.3 V)
nexttile;
plot(t*1e3, Isense, 'Color', [0.65 0.15 0.65], 'LineWidth', 1.6); hold on;
plot(t*1e3, Vsense, 'Color', [0.00 0.55 0.55], 'LineWidth', 1.6);
yline(3.30, '--', '3.30 V ADC Max', 'Color', [0.8 0.1 0.1], 'LineWidth', 1.1);
grid on; xlim([0 70]); ylim([0 3.55]);
xlabel('Scaled Time (ms)  [C_{bat} = 40 mF for fast CC\rightarrowCV demo]');
ylabel('ADC Signal (V)');
legend('I_{SENSE} (INA180A2: 1.00 V/A)', 'V_{SENSE} (47k/10k: 0.1754 V/V)', 'Location', 'east');
title('MCU Interface ADC Signals (Strictly Clamped within 0 - 3.3 V)');

exportgraphics(fig1, pngCCCV, 'Resolution', 300);
close(fig1);

%% Plot 2: 80 kHz Switching Detail during CC Phase (300 DPI)
fig2 = figure('Color', 'w', 'Position', [100 100 1200 720], 'Visible', 'off');
try theme(fig2, 'light'); catch; end
tl2 = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl2, 'Smart Battery Charger Rev 2.0 — 80 kHz Switching Detail During 3.0 A CC Phase', ...
    'FontSize', 13, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);

t_us = (t(idx_zoom) - 0.012) * 1e6;

nexttile;
yyaxis left;
plot(t_us, IL(idx_zoom), 'Color', [0.85 0.35 0.05], 'LineWidth', 1.6);
ylabel('Inductor Current I_L (A)');
yyaxis right;
plot(t_us, Ibat(idx_zoom), 'Color', [0.05 0.35 0.75], 'LineWidth', 1.5); hold on;
plot(t_us, Isense(idx_zoom), '--', 'Color', [0.65 0.15 0.65], 'LineWidth', 1.4);
ylabel('Battery & Filtered I_{SENSE} (A / V)');
grid on; xlim([0 60]);
legend('Inductor I_L', 'Battery I_{BAT}', 'Filtered I_{SENSE} (1.6 kHz RC)', 'Location', 'northeast');
title(sprintf('Inductor Triangle Ripple (\\DeltaI_L = %.2f A) vs Filtered Current Sense', il_ripple_cc));

nexttile;
plot(t_us, (Vout_buck(idx_zoom) - mean(Vout_buck(idx_zoom))) * 1e3, 'Color', [0.00 0.50 0.45], 'LineWidth', 1.6);
grid on; xlim([0 60]);
xlabel('Time Offset from 12.00 ms (\mus)');
ylabel('AC Ripple \DeltaV_{OUT\_BUCK} (mV)');
title(sprintf('Pre-Shunt Buck Capacitor Ripple at 80 kHz (\\DeltaV_{pp} = %.1f mV, Efficiency = %.1f%%)', ...
    vout_ripple_cc, eff_cc));

exportgraphics(fig2, pngSwitch, 'Resolution', 300);
close(fig2);
close_system(modelName, 1);

fprintf('Saved model : %s\nSaved plot 1: %s\nSaved plot 2: %s\n', slxPath, pngCCCV, pngSwitch);
