% 알고리즘 모델 otmc_ctrl(mode_chart + TargetCalc + 속도 PID + 스톨 감지)를 시나리오로 시험한다. 설계: docs/drive-control-design.md.
%   입력 8개: bt_cmd, vref, control_state, hb_ok, init_done, bt_fault, reset_cmd, rpm_meas  (스톨 감지는 모델 안: duty, rpm_meas -> stall)
%   또는 9개(2026-11-24 이후): 위 8개 + rpm_min(9번, StallDetect 입력. 이 시험에서는 rpm_meas와 같은 신호를 넣는다)
%   출력 4개: duty(0~100), target_rpm, pwm_enable, stop_cmd
% models/otmc_ctrl.slx가 있고 입력이 8개 또는 9개이면 그것을(근호 님이 만든 것) Model 블록으로, 아니면(없거나 stall 입력이 있는 이전 버전) 이 스크립트가 만든 기준 구현(9개)을 시험한다.
% 실행 전에 forceReference 변수를 만들면 항상 기준 구현을 시험한다.
% 가상 모터(K=1.6, tau=0.2, 임시)는 시험 모델에만 있다. 원본은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_otmc_ctrl.m')"
root = fileparts(fileparts(mfilename('fullpath')));
userMdl = fullfile(root, 'models', 'otmc_ctrl.slx');
sys = 'oc_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.01');
useUser = isfile(userMdl) && ~exist('forceReference', 'var');
if useUser
    load_system(userMdl);
    nIn = numel(find_system('otmc_ctrl', 'SearchDepth', 1, 'BlockType', 'Inport'));
    if nIn ~= 8 && nIn ~= 9
        fprintf('models/otmc_ctrl.slx 입력이 %d개입니다(8개 또는 9개여야 함, stall 입력 제거 전 버전). 기준 구현을 시험합니다.\n', nIn);
        close_system('otmc_ctrl', 0); useUser = false;
    end
end
if useUser
    add_block('simulink/Ports & Subsystems/Model', [sys '/ctrl'], 'ModelName', 'otmc_ctrl');
else
    buildReference([sys '/ctrl'], root);
end
fprintf('시험 대상: %s\n', ternary(useUser, 'models/otmc_ctrl.slx', '기준 구현(스크립트가 만든 것)'));

% 시험 모델: From Workspace 7개 -> 형 변환 -> ctrl -> 가상 모터 -> rpm_meas. 바퀴가 걸리면(stuck) 모터 입력과 측정을 0으로 만든다.
T = 30;
ph = get_param([sys '/ctrl'], 'PortHandles');
names = {'bt_cmd', 'vref', 'control_state', 'hb_ok', 'init_done', 'bt_fault', 'reset_cmd'};
types = {'double', 'uint8', 'uint8', 'boolean', 'boolean', 'boolean', 'boolean'};
for i = 1:7
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_' names{i}], 'VariableName', names{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', [20 20+50*i 100 45+50*i]);
    if strcmp(types{i}, 'double')
        add_line(sys, get_param(b, 'PortHandles').Outport(1), ph.Inport(i));
    else
        c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_' names{i}], 'OutDataTypeStr', types{i}, 'Position', [140 20+50*i 200 45+50*i]);
        add_line(sys, get_param(b, 'PortHandles').Outport(1), get_param(c, 'PortHandles').Inport(1));
        add_line(sys, get_param(c, 'PortHandles').Outport(1), ph.Inport(i));
    end
end
P = @(blk) get_param(blk, 'PortHandles');
fwS = add_block('simulink/Sources/From Workspace', [sys '/fw_stuck'], 'VariableName', 'stuck', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value', 'Position', [20 470 100 495]);
dtS = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_stuck'], 'OutDataTypeStr', 'boolean', 'Position', [140 470 200 495]);
zeroS  = add_block('simulink/Sources/Constant', [sys '/zero_s'],  'Value', '0');
zeroS2 = add_block('simulink/Sources/Constant', [sys '/zero_s2'], 'Value', '0');
swIn  = add_block('simulink/Signal Routing/Switch', [sys '/sw_motor_in'],  'Criteria', 'u2 ~= 0');   % 걸리면 u1 = 0, 아니면 u3 = duty
swOut = add_block('simulink/Signal Routing/Switch', [sys '/sw_motor_out'], 'Criteria', 'u2 ~= 0');   % 걸리면 u1 = 0, 아니면 u3 = 모터 출력
motor = add_block('simulink/Discrete/Discrete Transfer Fcn', [sys '/motor'], 'Numerator', '[1.6*(1-exp(-0.01/0.2))]', 'Denominator', '[1 -exp(-0.01/0.2)]', 'SampleTime', '0.01');
add_line(sys, P(fwS).Outport(1), P(dtS).Inport(1));
add_line(sys, P(zeroS).Outport(1), P(swIn).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swIn).Inport(2)); add_line(sys, ph.Outport(1), P(swIn).Inport(3));
add_line(sys, P(swIn).Outport(1), P(motor).Inport(1));
add_line(sys, P(zeroS2).Outport(1), P(swOut).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swOut).Inport(2)); add_line(sys, P(motor).Outport(1), P(swOut).Inport(3));
add_line(sys, P(swOut).Outport(1), ph.Inport(8));
if numel(ph.Inport) >= 9, add_line(sys, P(swOut).Outport(1), ph.Inport(9)); end   % rpm_min = rpm_meas (이 시험에서는 같은 신호)
outs = {'duty', 'target_out', 'pwm_en', 'stop'};
for k = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' outs{k}], 'VariableName', ['o_' outs{k}], 'SaveFormat', 'Timeseries');
    add_line(sys, ph.Outport(k), get_param(tw, 'PortHandles').Inport(1));
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_rpm'], 'VariableName', 'o_rpm', 'SaveFormat', 'Timeseries');
add_line(sys, P(swOut).Outport(1), get_param(tw, 'PortHandles').Inport(1));

% 시나리오: [시각 값; ...] 구간 상수 신호
bt_cmd        = pw([0 0; 1 90; 17 0; 19 90]);                  % 0.75 s에 90 도달, 17 s에 0(Decel 해제 조건), 19 s에 다시 90
vref          = pw([0 0; 5 60]);
control_state = pw([0 0; 5 1]);
hb_ok         = pw([0 1]);
init_done     = pw([0 0; 0.1 1]);
bt_fault      = pw([0 0; 8 1; 8.6 0; 12 1; 16 0]);             % 8~8.6 s 짧은 끊김(Hold 안에 복구), 12~16 s 긴 끊김(Hold -> Decel)
stuck         = pw([0 0; 22 1; 23 0]);                         % 22~23 s 바퀴가 걸림: duty 높고 rpm 0 -> 0.5 s 뒤(22.5 s) 스톨 감지 -> PWM 차단 -> 2 s 뒤 복귀
reset_cmd     = pw([0 0]);
for n = [names, {'stuck'}], assignin('base', n{1}, eval(n{1})); end
out = sim(sys, 'StopTime', num2str(T));
at = @(sig, t) sig.Data(round(t / 0.01) + 1);

% 시각별 기대값: [시각, 기대 target_rpm, 기대 rpm, 기대 pwm_enable]  (RPM_MAX 160, 상한 전: 지령 90 -> 120 RPM)
want = [ 0.05  0    0  0;   % init_done 전(Init): PWM 차단
         0.5   0    0  1;   % 0.1 s에 init_done -> Drive, 지령은 아직 0
         4.5 120  120  1;   % Vref를 받기 전이라 상한 없음, 지령 90 -> 120 RPM
         7.0  80   80  1;   % 5 s에 Vref 60 인식 -> 상한 60 -> 80 RPM
         9.5  80   80  1;   % 8 s 짧은 끊김은 Hold 안에 복구, 속도 그대로
        12.5  80   80  1;   % 12 s 끊김 시작, Hold 중이라 지령 유지
        13.5  40   40  1;   % 13 s Decel 시작, 2 s 기울기(60 척도/s)로 감속
        14.5   0    0  1;
        18.0   0    0  1;   % 16 s 복구 + 17 s 지령 0 -> Recovering -> Drive
        20.5  80   80  1;   % 19 s 지령 90 -> 상한 60 -> 80 RPM
        22.3  NaN NaN  1;   % 22 s 걸림, 감지 시간(0.5 s) 안이라 아직 PWM 켜짐
        22.8  NaN NaN  0;   % 22.5 s 스톨 감지 -> pwm_enable 0, duty 0
        23.5  NaN NaN  0;   % Safe_Stop 대기 중
        27.0  80   80  1];  % 복귀 후 다시 80 RPM
want(:, 2:3) = want(:, 2:3) * 100/160;   % 위 기대값은 RPM_MAX 160 기준, 100으로 환산(2026-12-10)
n = size(want, 1); got = zeros(n, 4);
for k = 1:n
    t = want(k, 1);
    got(k, :) = [t, at(out.o_target_out, t), at(out.o_rpm, t), at(out.o_pwm_en, t)];
end
tbl = [want(:, 1), want(:, 2), got(:, 2), want(:, 3), got(:, 3), want(:, 4), got(:, 4)];
disp(array2table(tbl, 'VariableNames', {'t_s', 'tgt_expect', 'tgt_got', 'rpm_expect', 'rpm_got', 'en_expect', 'en_got'}));
ok = true(n, 1);
for k = 1:n
    if ~isnan(want(k, 2)), ok(k) = abs(got(k, 2) - want(k, 2)) < 2.5 && abs(got(k, 3) - want(k, 3)) < 4; end
    ok(k) = ok(k) && got(k, 4) == want(k, 4);
end
assert(all(ok), 'otmc_ctrl 출력이 기대와 다릅니다 (target 허용 2.5 RPM, rpm 허용 4 RPM)');
% 스톨 중에는 duty가 0, 정상 주행·걸림 직전에는 크다 (PWM 차단 확인)
assert(at(out.o_duty, 22.8) == 0 && at(out.o_duty, 23.5) == 0, '스톨 중 duty가 0이 아닙니다');
assert(at(out.o_duty, 20.5) > 20 && at(out.o_duty, 22.3) > 30, '정상 주행·걸림 직전 duty가 너무 작습니다');
% 오검출이 없다: 0.2 s ~ 22.4 s에는 pwm_enable이 계속 1 (정상 출발, 감속, BT 끊김 구간 포함)
assert(all(out.o_pwm_en.Data(round(0.2/0.01)+1 : round(22.4/0.01)+1) == 1), '정상 주행 중 스톨 오검출로 PWM이 꺼졌습니다');
close_system(sys, 0);
disp('check_otmc_ctrl OK');

function s = ternary(c, a, b), if c, s = a; else, s = b; end, end
function u = pw(pairs)   % [시각 값; ...] -> 같은 시각 두 줄로 계단을 만든 [시각 값] (From Workspace용)
    u = [0 pairs(1, 2)];
    for k = 2:size(pairs, 1), u = [u; pairs(k, 1) pairs(k-1, 2); pairs(k, 1) pairs(k, 2)]; end %#ok<AGROW>
    u = [u; 30 pairs(end, 2)];
end
function buildReference(sub, root)
    load_system(fullfile(root, 'models', 'mode_chart.slx'));
    load_system(fullfile(root, 'models', 'target_calc.slx'));
    add_block('built-in/Subsystem', sub); Simulink.SubSystem.deleteContents(sub);
    ports = {'bt_cmd', 'double'; 'vref', 'uint8'; 'control_state', 'uint8'; 'hb_ok', 'boolean'; 'init_done', 'boolean'; ...
             'bt_fault', 'boolean'; 'reset_cmd', 'boolean'; 'rpm_meas', 'double'; 'rpm_min', 'double'};
    for i = 1:9
        add_block('simulink/Sources/In1', [sub '/' ports{i,1}], 'Port', num2str(i), 'OutDataTypeStr', ports{i,2}, 'Position', [20 20+50*i 50 34+50*i]);
    end
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sub '/bt_cmd_zero'], 'relop', '<=', 'const', '1', 'Position', [120 40 190 70]);
    add_block('mode_chart/Chart', [sub '/Chart'], 'Position', [260 40 360 200]);
    add_block('target_calc/TargetCalc', [sub '/TargetCalc'], 'Position', [260 260 360 400]);
    buildStallDetect([sub '/StallDetect']);
    add_block('simulink/Math Operations/Sum', [sub '/err'], 'Inputs', '+-', 'Position', [440 270 460 290]);
    add_block('simulink/Continuous/PID Controller', [sub '/PID'], 'Controller', 'PID', 'TimeDomain', 'Discrete-time', ...
        'P', '5', 'I', '20', 'D', '0', 'LimitOutput', 'on', 'UpperSaturationLimit', '100', 'LowerSaturationLimit', '0', ...
        'AntiWindupMode', 'clamping', 'ExternalReset', 'level', 'Position', [500 255 560 305]);
    add_block('simulink/Logic and Bit Operations/Logical Operator', [sub '/not_en'], 'Operator', 'NOT', 'Position', [420 330 450 350]);
    add_block('simulink/Sources/Constant', [sub '/zero'], 'Value', '0', 'Position', [600 340 630 360]);
    add_block('simulink/Signal Routing/Switch', [sub '/gate'], 'Criteria', 'u2 ~= 0', 'Position', [660 250 710 330]);
    names = {'duty', 'target_rpm', 'pwm_enable', 'stop_cmd'};
    for i = 1:4
        add_block('simulink/Sinks/Out1', [sub '/' names{i}], 'Port', num2str(i), 'Position', [800 40+50*i 830 54+50*i]);
    end
    L = @(a, b) add_line(sub, a, b, 'autorouting', 'on');
    L('bt_cmd/1', 'bt_cmd_zero/1');
    L('init_done/1', 'Chart/1'); L('bt_fault/1', 'Chart/2'); L('StallDetect/1', 'Chart/3'); L('reset_cmd/1', 'Chart/4'); L('bt_cmd_zero/1', 'Chart/5');
    L('gate/1', 'StallDetect/1'); L('rpm_min/1', 'StallDetect/2');   % 스톨 감지는 두 바퀴 중 느린 쪽(rpm_min), PID는 평균(rpm_meas)
    L('bt_cmd/1', 'TargetCalc/1'); L('vref/1', 'TargetCalc/2'); L('control_state/1', 'TargetCalc/3'); L('hb_ok/1', 'TargetCalc/4'); L('Chart/2', 'TargetCalc/5');
    L('TargetCalc/1', 'err/1'); L('rpm_meas/1', 'err/2'); L('err/1', 'PID/1'); L('Chart/1', 'not_en/1'); L('not_en/1', 'PID/2');
    L('PID/1', 'gate/1'); L('Chart/1', 'gate/2'); L('zero/1', 'gate/3');
    L('gate/1', 'duty/1'); L('TargetCalc/1', 'target_rpm/1'); L('Chart/1', 'pwm_enable/1'); L('Chart/2', 'stop_cmd/1');
end
function buildStallDetect(sd)   % duty, rpm_meas -> stall. 조건이 50 스텝(0.5 s) 이어지면 1. cond_z가 gate -> Chart 루프(대수 루프)를 끊는다.
    add_block('built-in/Subsystem', sd); Simulink.SubSystem.deleteContents(sd);
    add_block('simulink/Sources/In1', [sd '/duty'], 'Port', '1');
    add_block('simulink/Sources/In1', [sd '/rpm_meas'], 'Port', '2');
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sd '/duty_hi'], 'relop', '>=', 'const', '30');
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sd '/rpm_low'], 'relop', '<=', 'const', '5');
    add_block('simulink/Logic and Bit Operations/Logical Operator', [sd '/stall_cond'], 'Operator', 'AND', 'Inputs', '2');
    add_block('simulink/Discrete/Unit Delay', [sd '/cond_z'], 'InitialCondition', '0', 'SampleTime', '-1');
    add_block('simulink/Sources/Constant', [sd '/one'], 'Value', '1');
    add_block('simulink/Math Operations/Sum', [sd '/cnt_add'], 'Inputs', '++');
    add_block('simulink/Discrete/Unit Delay', [sd '/cnt_prev'], 'InitialCondition', '0', 'SampleTime', '-1');
    add_block('simulink/Sources/Constant', [sd '/zero'], 'Value', '0');
    add_block('simulink/Signal Routing/Switch', [sd '/cnt_sw'], 'Criteria', 'u2 ~= 0');
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sd '/stall_det'], 'relop', '>=', 'const', '50');
    add_block('simulink/Sinks/Out1', [sd '/stall'], 'Port', '1');
    L = @(a, b) add_line(sd, a, b, 'autorouting', 'on');
    L('duty/1', 'duty_hi/1'); L('rpm_meas/1', 'rpm_low/1'); L('duty_hi/1', 'stall_cond/1'); L('rpm_low/1', 'stall_cond/2');
    L('stall_cond/1', 'cond_z/1'); L('cond_z/1', 'cnt_sw/2');
    L('cnt_prev/1', 'cnt_add/1'); L('one/1', 'cnt_add/2'); L('cnt_add/1', 'cnt_sw/1'); L('zero/1', 'cnt_sw/3');
    L('cnt_sw/1', 'cnt_prev/1'); L('cnt_sw/1', 'stall_det/1'); L('stall_det/1', 'stall/1');
end
