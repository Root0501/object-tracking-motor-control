% 래치(Fault_Latched)를 R로 푼 뒤 재개 규칙을 시험한다. 규칙(제안 B, 2026-11-26): Init에서 Drive로 가려면 bt_cmd_zero(지령 <= 1)가 필요하다.
%   배경: 보드 시험(포트폴리오 18)에서 R로 래치를 풀자마자 이전 속도 지령(75)으로 바로 출발했다. 래치를 푼 뒤에는 지령이 0이 될 때까지 기다려야 한다.
% 시나리오(가상 모터, 엔코더는 참 RPM 직접): 1 s 지령 90 -> 5 s 바퀴 걸림 -> 스톨 4번 -> 래치 -> 19 s 걸림 해제 -> 20 s R 펄스(지령은 아직 90)
%   -> 24 s 지령 0 -> 26 s 지령 90
% 기대: 래치 중 pwm_enable 0, R 뒤 지령 90인 동안 pwm_enable 0 유지(Init 대기), 지령 0이 되면 pwm_enable 1, 이후 지령 90에서 다시 75 RPM(RPM_MAX 100)
% 시험 대상: models/otmc_ctrl.slx(Model 블록). 원본은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_reset_resume.m')"
% (다른 모델은 실행 전에 ctrlMdlPath 변수에 .slx 경로를 넣는다.)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('ctrlMdlPath', 'var'), ctrlPath = ctrlMdlPath; else, ctrlPath = fullfile(root, 'models', 'otmc_ctrl.slx'); end
assert(isfile(ctrlPath), '모델이 없다: %s', ctrlPath);
[~, cm] = fileparts(ctrlPath); load_system(ctrlPath);
nIn = numel(find_system(cm, 'SearchDepth', 1, 'BlockType', 'Inport'));
assert(nIn == 8 || nIn == 9, '%s 입력이 %d개다(8 또는 9개여야 한다)', cm, nIn);
Ts = 0.01; T = 30;
sys = 'rr_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(Ts));
add_block('simulink/Ports & Subsystems/Model', [sys '/ctrl'], 'ModelName', cm);
P = @(blk) get_param(blk, 'PortHandles');
pc = P([sys '/ctrl']);
names = {'bt_cmd', 'vref', 'control_state', 'hb_ok', 'init_done', 'bt_fault', 'reset_cmd'};
types = {'double', 'uint8', 'uint8', 'boolean', 'boolean', 'boolean', 'boolean'};
for i = 1:7
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_' names{i}], 'VariableName', names{i}, 'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value');
    if strcmp(types{i}, 'double')
        add_line(sys, P(b).Outport(1), pc.Inport(i));
    else
        c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_' names{i}], 'OutDataTypeStr', types{i});
        add_line(sys, P(b).Outport(1), P(c).Inport(1)); add_line(sys, P(c).Outport(1), pc.Inport(i));
    end
end
% 가상 모터와 바퀴 걸림(stuck = 1이면 모터 입력 0, 출력 0)
fwS = add_block('simulink/Sources/From Workspace', [sys '/fw_stuck'], 'VariableName', 'stuck', 'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value');
dtS = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_stuck'], 'OutDataTypeStr', 'boolean');
z1 = add_block('simulink/Sources/Constant', [sys '/z1'], 'Value', '0'); z2 = add_block('simulink/Sources/Constant', [sys '/z2'], 'Value', '0');
swIn = add_block('simulink/Signal Routing/Switch', [sys '/swIn'], 'Criteria', 'u2 ~= 0');
swOut = add_block('simulink/Signal Routing/Switch', [sys '/swOut'], 'Criteria', 'u2 ~= 0');
motor = add_block('simulink/Discrete/Discrete Transfer Fcn', [sys '/motor'], 'Numerator', '[1.6*(1-exp(-0.01/0.2))]', 'Denominator', '[1 -exp(-0.01/0.2)]', 'SampleTime', '0.01');
add_line(sys, P(fwS).Outport(1), P(dtS).Inport(1));
add_line(sys, P(z1).Outport(1), P(swIn).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swIn).Inport(2)); add_line(sys, pc.Outport(1), P(swIn).Inport(3));
add_line(sys, P(swIn).Outport(1), P(motor).Inport(1));
add_line(sys, P(z2).Outport(1), P(swOut).Inport(1)); add_line(sys, P(dtS).Outport(1), P(swOut).Inport(2)); add_line(sys, P(motor).Outport(1), P(swOut).Inport(3));
add_line(sys, P(swOut).Outport(1), pc.Inport(8));
if nIn == 9, add_line(sys, P(swOut).Outport(1), pc.Inport(9)); end
outs = {'duty', 'target', 'pwm_en', 'stop'};
for k = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' outs{k}], 'VariableName', ['o_' outs{k}], 'SaveFormat', 'Timeseries');
    add_line(sys, pc.Outport(k), P(tw).Inport(1));
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_rpm'], 'VariableName', 'o_rpm', 'SaveFormat', 'Timeseries'); add_line(sys, P(swOut).Outport(1), P(tw).Inport(1));

bt_cmd = pw([0 0; 1 90; 24 0; 26 90]); vref = pw([0 0]); control_state = pw([0 0]); hb_ok = pw([0 1]); init_done = pw([0 0; 0.1 1]);
bt_fault = pw([0 0]); reset_cmd = pw([0 0; 20 1; 20.05 0]); stuck = pw([0 0; 5 1; 19 0]);
for n = [names, {'stuck'}], assignin('base', n{1}, eval(n{1})); end
out = sim(sys, 'StopTime', num2str(T));
at = @(sig, t) double(sig.Data(round(t / Ts) + 1));

% 걸림 5 s부터 스톨이 반복되어 래치(약 13 s)
assert(at(out.o_pwm_en, 4) == 1 && at(out.o_rpm, 4) > 60, '스톨 전에 정상 주행하지 않는다');
assert(at(out.o_pwm_en, 16) == 0, '4번째 스톨 뒤 래치되지 않았다(16 s pwm_enable = %d)', at(out.o_pwm_en, 16));
% R(20 s) 뒤에도 지령이 90인 동안은 재개하지 않는다 (제안 B의 핵심)
assert(at(out.o_pwm_en, 22) == 0 && at(out.o_duty, 22) == 0 && at(out.o_target, 22) < 1, ...
    ['래치를 푼 직후 지령 90인데 재개했다(22 s pwm_enable %d, target %.1f). Init에서 Drive로 가는 전이에 bt_cmd_zero 조건이 필요하다'], at(out.o_pwm_en, 22), at(out.o_target, 22));
% 지령 0이 되면 Drive로 가고, 그 뒤 지령 90에서 다시 달린다
assert(at(out.o_pwm_en, 24.5) == 1 && at(out.o_target, 24.5) < 1, '지령 0이 된 뒤에도 재개하지 않았다(24.5 s pwm_enable %d)', at(out.o_pwm_en, 24.5));
assert(at(out.o_pwm_en, 28) == 1 && abs(at(out.o_target, 28) - 75) < 2.5 && abs(at(out.o_rpm, 28) - 75) < 4, '지령 90으로 다시 75 RPM이 되지 않았다(28 s target %.1f, rpm %.1f)', at(out.o_target, 28), at(out.o_rpm, 28));
close_system(sys, 0);
disp('check_reset_resume OK');

function u = pw(pairs)   % [시각 값; ...] -> 같은 시각 두 줄로 계단을 만든 [시각 값] (From Workspace용)
    u = [0 pairs(1, 2)];
    for k = 2:size(pairs, 1), u = [u; pairs(k, 1) pairs(k-1, 2); pairs(k, 1) pairs(k, 2)]; end %#ok<AGROW>
    u = [u; 30 pairs(end, 2)];
end
