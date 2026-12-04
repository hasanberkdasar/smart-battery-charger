%% Parse LTspice ASCII .raw files & Plot Smart Battery Charger Worst-Case + Monte Carlo (300 DPI)
clear; clc; close all;

ltDir  = fileparts(mfilename('fullpath'));
if isempty(ltDir), ltDir = pwd; end
repoDir = fileparts(fileparts(ltDir));
pngPath = fullfile(repoDir, 'docs', 'images', 'ltspice_worst_case.png');

[vars_wc, data_wc] = parse_ltspice_ascii_raw(fullfile(ltDir, 'smart_charger_protection_wc.raw'));
[vars_mc, data_mc] = parse_ltspice_ascii_raw(fullfile(ltDir, 'smart_charger_mc_sensing.raw'));

% Split 3 temperature steps (-40, 25, 85 C) where time resets to 0
t_all = data_wc(:, 1);
splits = [1; find(diff(t_all) < 0) + 1; numel(t_all) + 1];
temps = [-40, 25, 85];

idx_vraw  = find(strcmpi(vars_wc, 'V(vin_raw)'));
idx_vprot = find(strcmpi(vars_wc, 'V(vin_prot)'));
idx_if1   = find(strcmpi(vars_wc, 'I(R_f1)'));
idx_vq1g  = find(strcmpi(vars_wc, 'V(q1_g)'));
idx_vbus  = find(strcmpi(vars_wc, 'V(vbus)'));
idx_vq2g  = find(strcmpi(vars_wc, 'V(q2_g)'));
idx_pwm   = find(strcmpi(vars_wc, 'V(pwm_in)'));
idx_q3e   = find(strcmpi(vars_wc, 'V(q3_e)'));
idx_drvin = find(strcmpi(vars_wc, 'V(drv_in)'));

% Monte Carlo data
idx_vs = find(strcmpi(vars_mc, 'V(v_sense)'));
idx_is = find(strcmpi(vars_mc, 'V(i_sense)'));
v_sense_mc = data_mc(:, idx_vs);
i_sense_mc = data_mc(:, idx_is);
v_bat_est  = v_sense_mc * 5.7; % Nominal scale back to Volts

fprintf('--- SMART BATTERY CHARGER LTSPICE SUMMARY ---\n');
for s = 1:min(3, numel(splits)-1)
    r = splits(s):(splits(s+1)-1);
    t = t_all(r);
    vp = data_wc(r, idx_vprot);
    if1 = data_wc(r, idx_if1);
    vgs2 = data_wc(r, idx_vq2g) - data_wc(r, idx_vbus);
    p_r14 = mean((data_wc(r(t>=20e-6 & t<=70e-6), idx_q3e).^2) / 330);
    p_r9  = mean(((data_wc(r(t>=20e-6 & t<=70e-6), idx_vbus) - data_wc(r(t>=20e-6 & t<=70e-6), idx_drvin)).^2) / 1800);
    fprintf('T=%+3d C | Rev Vprot=%.2e V | Rev If1=%.2e A | Fwd Vprot=%.3f V | Q2 Vgs_on=%.2f V | P_R14=%.1f mW, P_R9=%.1f mW\n', ...
        temps(s), min(vp(t<1.9e-3)), max(abs(if1(t>0.2e-3 & t<1.9e-3))), ...
        mean(vp(t>4e-3)), min(vgs2(t>=20e-6 & t<=50e-6)), p_r14*1e3, p_r9*1e3);
end
fprintf('MC (100 runs) V_SENSE @ 12.6V : %.4f .. %.4f V (mean %.4f V, std %.2f mV)\n', ...
    min(v_sense_mc), max(v_sense_mc), mean(v_sense_mc), std(v_sense_mc)*1e3);
fprintf('MC (100 runs) I_SENSE @ 3.00A : %.4f .. %.4f V (mean %.4f V, std %.2f mV)\n', ...
    min(i_sense_mc), max(i_sense_mc), mean(i_sense_mc), std(i_sense_mc)*1e3);

%% Plot 4-Panel Figure (300 DPI Light Theme)
fig = figure('Color', 'w', 'Position', [100 100 1400 860], 'Visible', 'off');
try theme(fig, 'light'); catch; end
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Smart Battery Charger Rev 2.0 — LTspice Worst-Case (-40..+85 °C) & 100-Run Monte Carlo', ...
    'FontSize', 13, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1]);

% Panel 1: Reverse Polarity (-24V -> +24V)
nexttile;
r25 = splits(2):(splits(3)-1);
t25 = t_all(r25);
plot(t25*1e3, data_wc(r25, idx_vraw), '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.3); hold on;
plot(t25*1e3, data_wc(r25, idx_vprot), 'Color', [0.05 0.35 0.75], 'LineWidth', 1.8);
yline(0, ':', 'Color', [0.6 0.6 0.6]);
xline(2.0, ':', '-24V -> +24V', 'Color', [0.8 0.2 0.2], 'LabelVerticalAlignment', 'bottom');
grid on; xlim([0 6]); ylim([-26 27]);
xlabel('Time (ms)'); ylabel('Voltage (V)');
legend('Input V_{IN\_RAW}', 'Protected V_{IN\_PROT}', 'Location', 'southeast');
title('Input Reverse-Polarity Blocking (Q1 AOD409 + D1 10V Zener)');

% Panel 2: 80 kHz Push-Pull Gate Driver across -40 / 25 / 85 C
nexttile;
cols = {[0.05 0.45 0.85], [0.1 0.65 0.25], [0.85 0.3 0.05]};
for s = 1:3
    r = splits(s):(splits(s+1)-1);
    t = t_all(r);
    zw = (t >= 20e-6) & (t <= 45e-6);
    vgs2 = data_wc(r(zw), idx_vq2g) - data_wc(r(zw), idx_vbus);
    plot((t(zw)-20e-6)*1e6, vgs2, 'Color', cols{s}, 'LineWidth', 1.4); hold on;
end
yline(-10.0, '--', '-10 V Clamp', 'Color', [0.4 0.4 0.4]);
grid on; xlim([0 25]); ylim([-11.5 1.5]);
xlabel('Time Offset from 20 \mus (\mus)'); ylabel('Q2 Gate-Source V_{GS} (V)');
legend('T = -40 °C', 'T = +25 °C', 'T = +85 °C', 'Location', 'southeast');
title('80 kHz Push-Pull Gate Driver Across -40 °C to +85 °C');

% Panel 3: Monte Carlo V_SENSE Histogram
nexttile;
histogram(v_sense_mc, 14, 'FaceColor', [0.05 0.55 0.55], 'EdgeColor', 'w'); hold on;
xline(12.6 * 10/57, '--', sprintf('Nominal %.4f V', 12.6*10/57), 'Color', [0.8 0.1 0.1], 'LineWidth', 1.4);
grid on;
xlabel('ADC V_{SENSE} at V_{BAT} = 12.60 V (V)'); ylabel('Run Count (N = 100)');
title(sprintf('1%% Resistor Monte Carlo: V_{SENSE} = %.4f \\pm %.1f mV (1\\sigma)', ...
    mean(v_sense_mc), std(v_sense_mc)*1e3));

% Panel 4: Monte Carlo I_SENSE Histogram
nexttile;
histogram(i_sense_mc, 14, 'FaceColor', [0.65 0.20 0.65], 'EdgeColor', 'w'); hold on;
xline(3.00, '--', 'Nominal 3.000 V', 'Color', [0.8 0.1 0.1], 'LineWidth', 1.4);
grid on;
xlabel('ADC I_{SENSE} at I_{BAT} = 3.00 A (V)'); ylabel('Run Count (N = 100)');
title(sprintf('Shunt + INA180A2 Monte Carlo: I_{SENSE} = %.4f \\pm %.1f mV (1\\sigma)', ...
    mean(i_sense_mc), std(i_sense_mc)*1e3));

exportgraphics(fig, pngPath, 'Resolution', 300);
close(fig);
fprintf('Saved LTspice plot: %s\n', pngPath);

function [vars, mat] = parse_ltspice_ascii_raw(fpath)
    txt = fileread(fpath);
    lines = splitlines(txt);
    nVars = 0; nPts = 0; valStart = 0; varStart = 0;
    for i = 1:min(200, numel(lines))
        L = strtrim(lines{i});
        if startsWith(L, 'No. Variables:')
            nVars = sscanf(L, 'No. Variables: %d');
        elseif startsWith(L, 'No. Points:')
            nPts = sscanf(L, 'No. Points: %d');
        elseif strcmp(L, 'Variables:')
            varStart = i + 1;
        elseif strcmp(L, 'Values:')
            valStart = i + 1;
            break;
        end
    end
    vars = cell(1, nVars);
    for k = 1:nVars
        toks = strsplit(strtrim(lines{varStart + k - 1}));
        vars{k} = toks{2};
    end
    % Join value lines and parse all doubles cleanly
    valStr = strjoin(lines(valStart:end), ' ');
    nums = sscanf(valStr, '%f');
    % Each point has (1 index + nVars values)
    stride = nVars + 1;
    actualPts = floor(numel(nums) / stride);
    rawM = reshape(nums(1:(actualPts*stride)), stride, actualPts)';
    mat = rawM(:, 2:end);
end
