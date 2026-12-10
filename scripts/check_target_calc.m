% 목표 계산 블록(TargetCalc)을 시나리오로 시험한다. 설계: docs/drive-control-design.md 2장, 3장, 4장.
%   입력 bt_cmd(0~120), vref(uint8), control_state(uint8), hb_ok, stop_cmd -> 출력 target_rpm
% models/target_calc.slx 안에 서브시스템 TargetCalc가 있으면 그것을(근호 님이 만든 것), 없으면 이 스크립트가 만든 기준 구현을 시험한다.
% 원본 모델은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_target_calc.m')"
root = fileparts(fileparts(mfilename('fullpath')));
userMdl = fullfile(root, 'models', 'target_calc.slx');
sys = 'tc_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.01');
useUser = false;
if isfile(userMdl)
    load_system(userMdl);
    if ~isempty(find_system('target_calc', 'SearchDepth', 1, 'Name', 'TargetCalc'))
        add_block('target_calc/TargetCalc', [sys '/TargetCalc']); useUser = true;
    end
end
if ~useUser, buildReference([sys '/TargetCalc']); end
fprintf('시험 대상: %s\n', ternary(useUser, 'models/target_calc.slx의 TargetCalc', '기준 구현(스크립트가 만든 것)'));

% 시험 모델: From Workspace 5개 -> 형 변환 -> TargetCalc -> To Workspace
T = 30;
ph = get_param([sys '/TargetCalc'], 'PortHandles');
names = {'bt_in', 'vref_in', 'cs_in', 'hb_in', 'stop_in'};
types = {'double', 'uint8', 'uint8', 'boolean', 'boolean'};
for i = 1:5
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_' names{i}], 'VariableName', names{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', [20 40+60*i 100 70+60*i]);
    if strcmp(types{i}, 'double')
        add_line(sys, get_param(b, 'PortHandles').Outport(1), ph.Inport(i));
    else
        c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_' names{i}], 'OutDataTypeStr', types{i}, 'Position', [140 40+60*i 200 70+60*i]);
        add_line(sys, get_param(b, 'PortHandles').Outport(1), get_param(c, 'PortHandles').Inport(1));
        add_line(sys, get_param(c, 'PortHandles').Outport(1), ph.Inport(i));
    end
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw'], 'VariableName', 'target_out', 'SaveFormat', 'Timeseries');
add_line(sys, ph.Outport(1), get_param(tw, 'PortHandles').Inport(1));

% 시나리오: [시각 값; ...] 형태의 구간 상수 신호
bt_in   = pw([0 0; 1 120]);
vref_in = pw([0 0; 6 60; 10 120; 12 120; 14 0; 16 120; 18 90]);
cs_in   = pw([0 0; 6 1; 12 0; 14 1; 18 0]);
hb_in   = pw([0 1; 10 0; 12 1]);
stop_in = pw([0 0; 20 1; 24 0]);
for n = names, assignin('base', n{1}, eval(n{1})); end
out = sim(sys, 'StopTime', num2str(T));
y = out.target_out;

% 시각별 기대 target_rpm (RPM_MAX = 160, 가속 120 척도/s, 감속 60 척도/s)
want = [ 0.5   0;   % 지령 0
         2.5 160;   % Vref를 받기 전이라 상한 없음, 지령 120 도달
         5.5 160;
         6.5 120;   % 6 s에 Vref 60 인식 -> 상한 60, 감속 중 (척도 90)
         7.5  80;   % 상한 60 도달
         9.5  80;
        11.0  80;   % 10 s CAN 두절(hb_ok=0)에 새 Vref 120이 와도 무시, 상한 유지
        13.0  80;   % 12 s control_state=0에 Vref 120이 와도 무시
        15.0  80;   % 14 s Vref 0은 범위 밖이라 무시
        16.25 120;  % 16 s 유효한 Vref 120 -> 상한 120, 가속 중 (척도 90)
        17.5 160;
        19.0 160;   % 18 s control_state=0 + Vref 90은 무시
        20.5 120;   % 20 s stop_cmd=1 -> 0으로 감속 중 (척도 90)
        21.5  40;
        22.5   0;
        24.25 40;   % 24 s stop_cmd=0 -> 다시 가속 중
        26.0 160];
want(:, 2) = want(:, 2) * 100/160;   % 위 기대값은 RPM_MAX 160 기준, 100으로 환산(2026-12-10)
got = zeros(size(want, 1), 1);
for k = 1:size(want, 1), got(k) = y.Data(round(want(k, 1) / 0.01) + 1); end
tbl = [want(:, 1), want(:, 2), got]; disp(array2table(tbl, 'VariableNames', {'t_s', 'expect_rpm', 'got_rpm'}));
assert(all(abs(got - want(:, 2)) < 2.5), 'target_rpm이 기대와 다릅니다 (허용 2.5 RPM)');
close_system(sys, 0);
disp('check_target_calc OK');

function s = ternary(c, a, b), if c, s = a; else, s = b; end, end
function u = pw(pairs)   % [시각 값; ...] -> 같은 시각 두 줄로 계단을 만든 [시각 값] (From Workspace용)
    u = [0 pairs(1, 2)];
    for k = 2:size(pairs, 1), u = [u; pairs(k, 1) pairs(k-1, 2); pairs(k, 1) pairs(k, 2)]; end %#ok<AGROW>
    u = [u; 30 pairs(end, 2)];
end
function buildReference(sub)
    add_block('built-in/Subsystem', sub); Simulink.SubSystem.deleteContents(sub);
    ports = {'bt_cmd', 'double'; 'vref', 'uint8'; 'control_state', 'uint8'; 'hb_ok', 'boolean'; 'stop_cmd', 'boolean'};
    for i = 1:5
        add_block('simulink/Sources/In1', [sub '/' ports{i,1}], 'Port', num2str(i), 'OutDataTypeStr', ports{i,2}, 'Position', [20 40+50*i 50 54+50*i]);
    end
    add_block('simulink/Signal Attributes/Data Type Conversion', [sub '/vref_dbl'], 'OutDataTypeStr', 'double', 'Position', [100 130 150 160]);
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sub '/cs_is_1'], 'relop', '==', 'const', '1', 'Position', [100 190 170 220]);
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sub '/vref_ge_30'], 'relop', '>=', 'const', '30', 'Position', [200 130 270 160]);
    add_block('simulink/Logic and Bit Operations/Compare To Constant', [sub '/vref_le_120'], 'relop', '<=', 'const', '120', 'Position', [200 170 270 200]);
    add_block('simulink/Logic and Bit Operations/Logical Operator', [sub '/valid'], 'Operator', 'AND', 'Inputs', '4', 'Position', [320 120 350 220]);
    add_block('simulink/Signal Routing/Switch', [sub '/sw_cap'], 'Criteria', 'u2 ~= 0', 'Position', [420 120 470 200]);
    add_block('simulink/Discrete/Unit Delay', [sub '/cap_prev'], 'InitialCondition', '120', 'SampleTime', '-1', 'Position', [420 240 460 270], 'Orientation', 'left');
    add_block('simulink/Sources/Constant', [sub '/zero'], 'Value', '0', 'Position', [100 330 130 350]);
    add_block('simulink/Signal Routing/Switch', [sub '/sw_stop'], 'Criteria', 'u2 ~= 0', 'Position', [200 300 250 380]);
    add_block('simulink/Math Operations/MinMax', [sub '/limit'], 'Function', 'min', 'Inputs', '2', 'Position', [540 300 570 350]);
    add_block('simulink/Discontinuities/Saturation', [sub '/sat'], 'UpperLimit', '120', 'LowerLimit', '0', 'Position', [610 305 650 335]);
    add_block('simulink/Discontinuities/Rate Limiter', [sub '/rate'], 'RisingSlewLimit', '120', 'FallingSlewLimit', '-60', 'Position', [690 300 750 340]);
    add_block('simulink/Math Operations/Gain', [sub '/to_rpm'], 'Gain', '100/120', 'Position', [790 305 830 335]);
    add_block('simulink/Sinks/Out1', [sub '/target_rpm'], 'Port', '1', 'Position', [870 310 900 324]);
    L = @(a, b) add_line(sub, a, b, 'autorouting', 'on');
    L('vref/1', 'vref_dbl/1'); L('control_state/1', 'cs_is_1/1'); L('vref_dbl/1', 'vref_ge_30/1'); L('vref_dbl/1', 'vref_le_120/1');
    L('hb_ok/1', 'valid/1'); L('cs_is_1/1', 'valid/2'); L('vref_ge_30/1', 'valid/3'); L('vref_le_120/1', 'valid/4');
    L('vref_dbl/1', 'sw_cap/1'); L('valid/1', 'sw_cap/2'); L('cap_prev/1', 'sw_cap/3'); L('sw_cap/1', 'cap_prev/1');
    L('zero/1', 'sw_stop/1'); L('stop_cmd/1', 'sw_stop/2'); L('bt_cmd/1', 'sw_stop/3');
    L('sw_stop/1', 'limit/1'); L('sw_cap/1', 'limit/2'); L('limit/1', 'sat/1'); L('sat/1', 'rate/1'); L('rate/1', 'to_rpm/1'); L('to_rpm/1', 'target_rpm/1');
end
