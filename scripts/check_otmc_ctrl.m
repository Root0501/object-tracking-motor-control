% 알고리즘 모델 otmc_ctrl(mode_chart + TargetCalc + 속도 PID)를 시나리오로 시험한다. 설계: docs/drive-control-design.md.
%   입력 9개: bt_cmd, vref, control_state, hb_ok, init_done, bt_fault, stall, reset_cmd, rpm_meas
%   출력 4개: duty(0~100), target_rpm, pwm_enable, stop_cmd
% models/otmc_ctrl.slx가 있으면 그것을(근호 님이 만든 것) Model 블록으로, 없으면 이 스크립트가 만든 기준 구현을 시험한다.
% 가상 모터(K=1.6, tau=0.2, 임시)는 시험 모델에만 있다. 원본은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_otmc_ctrl.m')"
root = fileparts(fileparts(mfilename('fullpath')));
userMdl = fullfile(root, 'models', 'otmc_ctrl.slx');
sys = 'oc_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.01');
useUser = isfile(userMdl);
if useUser
    load_system(userMdl);
    add_block('simulink/Ports & Subsystems/Model', [sys '/ctrl'], 'ModelName', 'otmc_ctrl');
else
    buildReference([sys '/ctrl'], root);
end
fprintf('시험 대상: %s\n', ternary(useUser, 'models/otmc_ctrl.slx', '기준 구현(스크립트가 만든 것)'));

% 시험 모델: From Workspace 8개 -> 형 변환 -> ctrl -> 가상 모터 -> rpm_meas
T = 30;
ph = get_param([sys '/ctrl'], 'PortHandles');
names = {'bt_cmd', 'vref', 'control_state', 'hb_ok', 'init_done', 'bt_fault', 'stall', 'reset_cmd'};
types = {'double', 'uint8', 'uint8', 'boolean', 'boolean', 'boolean', 'boolean', 'boolean'};
for i = 1:8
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
motor = add_block('simulink/Discrete/Discrete Transfer Fcn', [sys '/motor'], 'Numerator', '[1.6*(1-exp(-0.01/0.2))]', 'Denominator', '[1 -exp(-0.01/0.2)]', 'SampleTime', '0.01');
add_line(sys, ph.Outport(1), get_param(motor, 'PortHandles').Inport(1));
add_line(sys, get_param(motor, 'PortHandles').Outport(1), ph.Inport(9));
outs = {'duty', 'target_out', 'pwm_en', 'stop'};
for k = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' outs{k}], 'VariableName', ['o_' outs{k}], 'SaveFormat', 'Timeseries');
    add_line(sys, ph.Outport(k), get_param(tw, 'PortHandles').Inport(1));
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_rpm'], 'VariableName', 'o_rpm', 'SaveFormat', 'Timeseries');
add_line(sys, get_param(motor, 'PortHandles').Outport(1), get_param(tw, 'PortHandles').Inport(1));

% 시나리오: [시각 값; ...] 구간 상수 신호
bt_cmd        = pw([0 0; 1 90; 17 0; 19 90]);                  % 0.75 s에 90 도달, 17 s에 0(Decel 해제 조건), 19 s에 다시 90
vref          = pw([0 0; 5 60]);
control_state = pw([0 0; 5 1]);
hb_ok         = pw([0 1]);
init_done     = pw([0 0; 0.1 1]);
bt_fault      = pw([0 0; 8 1; 8.6 0; 12 1; 16 0]);             % 8~8.6 s 짧은 끊김(Hold 안에 복구), 12~16 s 긴 끊김(Hold -> Decel)
stall         = pw([0 0; 22 1; 22.2 0]);                       % 22 s 스톨 펄스(PWM 즉시 차단 -> 2 s 뒤 복귀)
reset_cmd     = pw([0 0]);
for n = names, assignin('base', n{1}, eval(n{1})); end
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
        22.05 NaN NaN  0;   % 22 s 스톨 -> pwm_enable 0, duty 0
        23.5  NaN NaN  0;
        27.0  80   80  1];  % 24.2 s 복귀 후 다시 80 RPM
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
% 스톨 중에는 duty가 0, 정상 주행에서는 0보다 크다 (PWM 차단 확인)
assert(at(out.o_duty, 22.05) == 0 && at(out.o_duty, 23.5) == 0, '스톨 중 duty가 0이 아닙니다');
assert(at(out.o_duty, 20.5) > 20, '정상 주행 중 duty가 너무 작습니다');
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
             'bt_fault', 'boolean'; 'stall', 'boolean'; 'reset_cmd', 'boolean'; 'rpm_meas', 'double'};
    for i = 1:9
        add_block('simulink/Sources/In1', [sub '/' ports{i,1}], 'Port', num2str(i), 'OutDataTypeStr', ports{i,2}, 'Position', [20 20+50*i 50 34+50*i]);
    end
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sub '/bt_cmd_zero'], 'relop', '<=', 'const', '1', 'Position', [120 40 190 70]);
    add_block('mode_chart/Chart', [sub '/Chart'], 'Position', [260 40 360 200]);
    add_block('target_calc/TargetCalc', [sub '/TargetCalc'], 'Position', [260 260 360 400]);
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
    L('init_done/1', 'Chart/1'); L('bt_fault/1', 'Chart/2'); L('stall/1', 'Chart/3'); L('reset_cmd/1', 'Chart/4'); L('bt_cmd_zero/1', 'Chart/5');
    L('bt_cmd/1', 'TargetCalc/1'); L('vref/1', 'TargetCalc/2'); L('control_state/1', 'TargetCalc/3'); L('hb_ok/1', 'TargetCalc/4'); L('Chart/2', 'TargetCalc/5');
    L('TargetCalc/1', 'err/1'); L('rpm_meas/1', 'err/2'); L('err/1', 'PID/1'); L('Chart/1', 'not_en/1'); L('not_en/1', 'PID/2');
    L('PID/1', 'gate/1'); L('Chart/1', 'gate/2'); L('zero/1', 'gate/3');
    L('gate/1', 'duty/1'); L('TargetCalc/1', 'target_rpm/1'); L('Chart/1', 'pwm_enable/1'); L('Chart/2', 'stop_cmd/1');
end
