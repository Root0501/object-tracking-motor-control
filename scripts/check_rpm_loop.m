% otmc_ctrl + RpmMeas 폐루프 시험. 가상 모터 속도를 엔코더 카운트로 바꿔 RpmMeas에 넣고, 그 출력을 otmc_ctrl에 되먹인다.
%   가상 모터 -> (엔코더 모사: RPM * 64 카운트/s 적분 -> FL은 mod 65536, RR은 음수 방향 mod 2^32) -> RpmMeas -> otmc_ctrl(rpm_meas, rpm_min)
% 시험 대상: models/otmc_ctrl.slx (입력 9개: ... 8 rpm_meas, 9 rpm_min), models/rpm_meas.slx의 RpmMeas. 시나리오와 기대값은 check_otmc_ctrl.m과 같다.
% 엔코더 카운트 1개 = 1.5625 RPM이라 측정값에 양자화 잡음(약 +-1.6 RPM)이 생긴다. 이 잡음이 PID와 스톨 감지(오검출)에 주는 영향을 본다.
% 원본 모델은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_rpm_loop.m')"
% (다른 모델을 시험하려면 실행 전에 ctrlMdlPath, rpmMdlPath 변수에 .slx 경로를 넣는다.)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('ctrlMdlPath', 'var'), ctrlPath = ctrlMdlPath; else, ctrlPath = fullfile(root, 'models', 'otmc_ctrl.slx'); end
if exist('rpmMdlPath', 'var'), rpmPath = rpmMdlPath; else, rpmPath = fullfile(root, 'models', 'rpm_meas.slx'); end
assert(isfile(ctrlPath) && isfile(rpmPath), '모델이 없다: %s, %s', ctrlPath, rpmPath);
[~, cm] = fileparts(ctrlPath); [~, rm] = fileparts(rpmPath);
load_system(ctrlPath); load_system(rpmPath);
nIn = numel(find_system(cm, 'SearchDepth', 1, 'BlockType', 'Inport'));
assert(nIn == 9, '%s 입력이 %d개다. 9개(8 rpm_meas, 9 rpm_min)여야 한다. StallDetect 입력을 rpm_min으로 바꾸고 포트를 추가한다.', cm, nIn);
assert(~isempty(find_system(rm, 'SearchDepth', 1, 'Name', 'RpmMeas')), '%s 최상위에 RpmMeas가 없다', rm);

sys = 'rl_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.01');
add_block('simulink/Ports & Subsystems/Model', [sys '/ctrl'], 'ModelName', cm);
add_block([rm '/RpmMeas'], [sys '/RpmMeas']);
P = @(blk) get_param(blk, 'PortHandles');
ph = P([sys '/ctrl']); pr = P([sys '/RpmMeas']);

% 시나리오 입력 7개 + 걸림(stuck)
T = 30;
names = {'bt_cmd', 'vref', 'control_state', 'hb_ok', 'init_done', 'bt_fault', 'reset_cmd'};
types = {'double', 'uint8', 'uint8', 'boolean', 'boolean', 'boolean', 'boolean'};
for i = 1:7
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_' names{i}], 'VariableName', names{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', [20 20+50*i 100 45+50*i]);
    if strcmp(types{i}, 'double')
        add_line(sys, P(b).Outport(1), ph.Inport(i));
    else
        c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_' names{i}], 'OutDataTypeStr', types{i}, 'Position', [140 20+50*i 200 45+50*i]);
        add_line(sys, P(b).Outport(1), P(c).Inport(1));
        add_line(sys, P(c).Outport(1), ph.Inport(i));
    end
end
fwS = add_block('simulink/Sources/From Workspace', [sys '/fw_stuck'], 'VariableName', 'stuck', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value', 'Position', [20 470 100 495]);
dtS = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_stuck'], 'OutDataTypeStr', 'boolean', 'Position', [140 470 200 495]);
zeroS  = add_block('simulink/Sources/Constant', [sys '/zero_s'],  'Value', '0');
zeroS2 = add_block('simulink/Sources/Constant', [sys '/zero_s2'], 'Value', '0');
swIn  = add_block('simulink/Signal Routing/Switch', [sys '/sw_motor_in'],  'Criteria', 'u2 ~= 0');
swOut = add_block('simulink/Signal Routing/Switch', [sys '/sw_motor_out'], 'Criteria', 'u2 ~= 0');
motor = add_block('simulink/Discrete/Discrete Transfer Fcn', [sys '/motor'], 'Numerator', '[1.6*(1-exp(-0.01/0.2))]', 'Denominator', '[1 -exp(-0.01/0.2)]', 'SampleTime', '0.01');
add_line(sys, P(fwS).Outport(1), P(dtS).Inport(1));
add_line(sys, P(zeroS).Outport(1), P(swIn).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swIn).Inport(2)); add_line(sys, ph.Outport(1), P(swIn).Inport(3));
add_line(sys, P(swIn).Outport(1), P(motor).Inport(1));
add_line(sys, P(zeroS2).Outport(1), P(swOut).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swOut).Inport(2)); add_line(sys, P(motor).Outport(1), P(swOut).Inport(3));

% 엔코더 모사: 참 RPM -> 위치(카운트) = 적분(RPM * 3840/60) -> 정수 카운트 -> uint32 카운터(순환)
% RR 엔코더만 멈추는 시험(rr_stuck = 1이면 RR 카운트가 멈춤): 한 바퀴만 멈춘 상태를 만든다. rpm_meas는 평균이라 절반으로 남지만 rpm_min은 0이 된다.
fwR = add_block('simulink/Sources/From Workspace', [sys '/fw_rr_stuck'], 'VariableName', 'rr_stuck', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value', 'Position', [20 520 100 545]);
oneC = add_block('simulink/Sources/Constant', [sys '/one_c'], 'Value', '1');
oneM = add_block('simulink/Math Operations/Sum', [sys '/one_minus'], 'Inputs', '+-');
rrRpm = add_block('simulink/Math Operations/Product', [sys '/rr_rpm'], 'Inputs', '**');
add_line(sys, P(oneC).Outport(1), P(oneM).Inport(1)); add_line(sys, P(fwR).Outport(1), P(oneM).Inport(2));
add_line(sys, P(swOut).Outport(1), P(rrRpm).Inport(1)); add_line(sys, P(oneM).Outport(1), P(rrRpm).Inport(2));
rpmSrc = {swOut, rrRpm}; pos = cell(1, 2);
for i = 1:2
    kc = add_block('simulink/Math Operations/Gain', [sys '/rpm_to_cnt' num2str(i)], 'Gain', '3840/60');
    pos{i} = add_block('simulink/Discrete/Discrete-Time Integrator', [sys '/pos' num2str(i)], 'IntegratorMethod', 'Integration: Forward Euler', 'SampleTime', '0.01');
    add_line(sys, P(rpmSrc{i}).Outport(1), P(kc).Inport(1)); add_line(sys, P(kc).Outport(1), P(pos{i}).Inport(1));
end
neg = add_block('simulink/Math Operations/Gain', [sys '/neg'], 'Gain', '-1');
add_line(sys, P(pos{2}).Outport(1), P(neg).Inport(1));
mods = [65536, 2^32]; src = {pos{1}, neg};   % FL(16비트, 전진 +), RR(32비트, 전진 -)
for i = 1:2
    fl = add_block('simulink/Math Operations/Rounding Function', [sys '/floor' num2str(i)], 'Operator', 'floor');
    md = add_block('simulink/Math Operations/Math Function', [sys '/mod' num2str(i)], 'Operator', 'mod');
    cn = add_block('simulink/Sources/Constant', [sys '/modc' num2str(i)], 'Value', num2str(mods(i), '%.0f'));
    dt = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/cnt' num2str(i)], 'OutDataTypeStr', 'uint32');
    add_line(sys, P(src{i}).Outport(1), P(fl).Inport(1));
    add_line(sys, P(fl).Outport(1), P(md).Inport(1)); add_line(sys, P(cn).Outport(1), P(md).Inport(2));
    add_line(sys, P(md).Outport(1), P(dt).Inport(1)); add_line(sys, P(dt).Outport(1), pr.Inport(i));
end
add_line(sys, pr.Outport(1), ph.Inport(8));   % rpm_meas
add_line(sys, pr.Outport(2), ph.Inport(9));   % rpm_min

outs = {'duty', 'target_out', 'pwm_en', 'stop'};
for k = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' outs{k}], 'VariableName', ['o_' outs{k}], 'SaveFormat', 'Timeseries');
    add_line(sys, ph.Outport(k), P(tw).Inport(1));
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_rpm'], 'VariableName', 'o_rpm', 'SaveFormat', 'Timeseries');   % 참 RPM(가상 모터)
add_line(sys, P(swOut).Outport(1), P(tw).Inport(1));
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_meas'], 'VariableName', 'o_meas', 'SaveFormat', 'Timeseries');  % RpmMeas가 만든 rpm_meas
add_line(sys, pr.Outport(1), P(tw).Inport(1));

% 시나리오 (check_otmc_ctrl.m과 같음)
bt_cmd        = pw([0 0; 1 90; 17 0; 19 90]);
vref          = pw([0 0; 5 60]);
control_state = pw([0 0; 5 1]);
hb_ok         = pw([0 1]);
init_done     = pw([0 0; 0.1 1]);
bt_fault      = pw([0 0; 8 1; 8.6 0; 12 1; 16 0]);
stuck         = pw([0 0; 22 1; 23 0]);
rr_stuck      = pw([0 0; 28 1; 29.5 0]);   % 28~29.5 s RR 엔코더만 멈춤 (FL은 계속 돈다)
reset_cmd     = pw([0 0]);
for n = [names, {'stuck', 'rr_stuck'}], assignin('base', n{1}, eval(n{1})); end
out = sim(sys, 'StopTime', num2str(T));
at = @(sig, t) sig.Data(round(t / 0.01) + 1);

% 시각별 기대값: [시각, 기대 target_rpm, 기대 참 rpm, 기대 pwm_enable]
want = [ 0.05  0    0  0;
         0.5   0    0  1;
         4.5 120  120  1;
         7.0  80   80  1;
         9.5  80   80  1;
        12.5  80   80  1;
        13.5  40   40  1;
        14.5   0    0  1;
        18.0   0    0  1;
        20.5  80   80  1;
        22.3  NaN NaN  1;
        22.8  NaN NaN  0;
        23.5  NaN NaN  0;
        27.0  80   80  1];
want(:, 2:3) = want(:, 2:3) * 100/160;   % 위 기대값은 RPM_MAX 160 기준, 100으로 환산(2026-12-10)
n = size(want, 1); got = zeros(n, 5);
for k = 1:n
    t = want(k, 1);
    got(k, :) = [t, at(out.o_target_out, t), at(out.o_rpm, t), at(out.o_pwm_en, t), at(out.o_meas, t)];
end
tbl = [want(:, 1), want(:, 2), got(:, 2), want(:, 3), got(:, 3), got(:, 5), want(:, 4), got(:, 4)];
disp(array2table(tbl, 'VariableNames', {'t_s', 'tgt_expect', 'tgt_got', 'rpm_expect', 'rpm_true', 'rpm_meas', 'en_expect', 'en_got'}));
ok = true(n, 1);
for k = 1:n
    if ~isnan(want(k, 2)), ok(k) = abs(got(k, 2) - want(k, 2)) < 2.5 && abs(got(k, 3) - want(k, 3)) < 4; end
    ok(k) = ok(k) && got(k, 4) == want(k, 4);
end
assert(all(ok), 'otmc_ctrl 출력이 기대와 다릅니다 (target 허용 2.5 RPM, 참 rpm 허용 4 RPM)');
% 정상 상태(일정 속도)에서 RpmMeas 측정이 참 속도를 따라간다: 카운트 1개(1.5625 RPM) 양자화 안
steady = [4.5 7.0 9.5 18.0 20.5 27.0];
for t = steady
    assert(abs(at(out.o_meas, t) - at(out.o_rpm, t)) <= 2.0, 't = %.1f s: rpm_meas %.2f, 참 rpm %.2f (차이 2 RPM 초과)', t, at(out.o_meas, t), at(out.o_rpm, t));
end
assert(at(out.o_duty, 22.8) == 0 && at(out.o_duty, 23.5) == 0, '스톨 중 duty가 0이 아닙니다');
assert(at(out.o_duty, 20.5) > 20 && at(out.o_duty, 22.3) > 30, '정상 주행·걸림 직전 duty가 너무 작습니다');
% 오검출 없음: 양자화된 rpm_min이 스톨 감지를 건드리지 않는다
assert(all(out.o_pwm_en.Data(round(0.2/0.01)+1 : round(22.4/0.01)+1) == 1), '정상 주행 중 스톨 오검출로 PWM이 꺼졌습니다(엔코더 양자화 잡음 영향 가능)');
% 한 바퀴만 멈춘 경우: rpm_meas(평균)는 약 절반이 남지만 rpm_min이 0이라 StallDetect가 0.5 s 뒤 PWM을 끈다. 이것이 평균이 아니라 rpm_min을 StallDetect에 연결한 이유다.
assert(at(out.o_pwm_en, 27.9) == 1, 'RR 정지 전(27.9 s)에 PWM이 꺼져 있다');
assert(at(out.o_meas, 28.3) > 20, 'RR만 멈췄는데 rpm_meas(평균)가 너무 낮다(%.1f). 시험 구성을 확인한다', at(out.o_meas, 28.3));
assert(at(out.o_pwm_en, 28.8) == 0 && at(out.o_duty, 28.8) == 0, ['한 바퀴(RR)만 멈췄는데 스톨이 감지되지 않았다. StallDetect 입력 2가 rpm_min이 아니라 rpm_meas가 아닌지 확인한다 (28.8 s pwm_enable = ' num2str(at(out.o_pwm_en, 28.8)) ')']);
fprintf('최대 |rpm_meas - 참 rpm| (정상 상태 점) = %.3f RPM\n', max(abs(arrayfun(@(t) at(out.o_meas, t) - at(out.o_rpm, t), steady))));
close_system(sys, 0);
disp('check_rpm_loop OK');

function u = pw(pairs)   % [시각 값; ...] -> 같은 시각 두 줄로 계단을 만든 [시각 값] (From Workspace용)
    u = [0 pairs(1, 2)];
    for k = 2:size(pairs, 1), u = [u; pairs(k, 1) pairs(k-1, 2); pairs(k, 1) pairs(k, 2)]; end %#ok<AGROW>
    u = [u; 30 pairs(end, 2)];
end
