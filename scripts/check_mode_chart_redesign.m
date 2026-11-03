% 재설계한 mode_chart(Drive, BT_Lost[Hold/Decel/Recovering], Safe_Stop, Fault_Latched)를
% 새 모델 mc_new에 만들어 시나리오 4개를 돌리고 출력 시각을 단언으로 확인한다.
% 근호 님의 models/mode_chart.slx는 건드리지 않는다. 설계: docs/drive-control-design.md 5장.
% 실행: matlab -batch "run('scripts/check_mode_chart_redesign.m')"
m = 'mc_new';
if bdIsLoaded(m), close_system(m, 0); end
new_system(m);
set_param(m, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.01', 'SignalLogging', 'on');
add_block('sflib/Chart', [m '/Chart']);
rt = sfroot; ch = rt.find('-isa', 'Stateflow.Chart', 'Path', [m '/Chart']);
ch.ActionLanguage = 'MATLAB'; ch.ChartUpdate = 'DISCRETE'; ch.SampleTime = '0.01';
ch.SupportVariableSizing = false; ch.SaturateOnIntegerOverflow = false;

% 데이터: 입력 5개(포트 순서), 출력 2개, 변수 1개, 상수 5개
for n = {'init_done', 'bt_fault', 'bt_cmd_zero', 'stall', 'reset_cmd'}
    d = Stateflow.Data(ch); d.Name = n{1}; d.Scope = 'Input'; d.Props.Array.Size = '1';
end
for n = {'stop_cmd', 'pwm_enable'}
    d = Stateflow.Data(ch); d.Name = n{1}; d.Scope = 'Output'; d.DataType = 'boolean';
end
d = Stateflow.Data(ch); d.Name = 'retry_cnt'; d.Scope = 'Local'; d.DataType = 'uint8'; d.Props.InitialValue = '0';
consts = {'T_RETRY_WAIT', '2'; 'N_RETRY_MAX', '3'; 'T_OK_RESET', '10'; 'T_STABLE', '0.5'; 'T_BT_HOLD', '1'};
for i = 1:size(consts, 1)
    d = Stateflow.Data(ch); d.Name = consts{i, 1}; d.Scope = 'Constant'; d.DataType = 'double'; d.Props.InitialValue = consts{i, 2};
end

% 상태 (Position은 차트 전체 좌표. 하위 상태도 상위 상태 안쪽 좌표로 준다)
nl = newline;
init   = setState(ch, [40 40 260 90],    ['Init' nl 'entry: pwm_enable = false; stop_cmd = true; retry_cnt = 0;']);
drive  = setState(ch, [380 40 300 110],  ['Drive' nl 'entry: pwm_enable = true; stop_cmd = false;' nl 'on after(T_OK_RESET, sec): retry_cnt = 0;']);
safe   = setState(ch, [40 260 300 100],  ['Safe_Stop' nl 'entry: pwm_enable = false; stop_cmd = true;' nl 'retry_cnt = retry_cnt + 1;']);
latch  = setState(ch, [40 420 300 80],   ['Fault_Latched' nl 'entry: pwm_enable = false; stop_cmd = true;']);
btlost = setState(ch, [380 240 520 300], 'BT_Lost');
hold   = setState(btlost, [400 300 140 100], 'Hold');
decel  = setState(btlost, [570 300 140 100], ['Decel' nl 'entry: stop_cmd = true;']);
recov  = setState(btlost, [740 300 140 100], 'Recovering');

% 전이
addTr(ch, [], init, '');
addTr(ch, init, drive, '[init_done]');
addTr(ch, drive, safe, '[stall]');
addTr(ch, drive, btlost, '[bt_fault && ~stall]');
addTr(ch, btlost, safe, '[stall]');
addTr(ch, safe, drive, ['after(T_RETRY_WAIT, sec)' nl '[~bt_fault && retry_cnt <= N_RETRY_MAX]']);
addTr(ch, safe, latch, '[retry_cnt > N_RETRY_MAX]');
addTr(ch, latch, init, '[hasChangedTo(reset_cmd, 1) && ~stall]');
addTr(btlost, [], hold, '');
addTr(btlost, hold, decel, 'after(T_BT_HOLD, sec)');
addTr(ch, hold, drive, '[~bt_fault]');
addTr(btlost, decel, recov, '[~bt_fault && bt_cmd_zero]');
addTr(btlost, recov, decel, '[bt_fault || ~bt_cmd_zero]');
addTr(ch, recov, drive, 'after(T_STABLE, sec)');

% 시험 입력(From Workspace -> boolean) 과 출력 기록
ph = get_param([m '/Chart'], 'PortHandles');
names = {'init_in', 'bt_in', 'zero_in', 'stall_in', 'reset_in'};
for i = 1:5
    b = add_block('simulink/Sources/From Workspace', [m '/' names{i}], 'VariableName', names{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', [20 40+60*i 100 70+60*i]);
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [m '/dtc' num2str(i)], 'OutDataTypeStr', 'boolean', 'Position', [140 40+60*i 200 70+60*i]);
    add_line(m, get_param(b, 'PortHandles').Outport(1), get_param(c, 'PortHandles').Inport(1));
    add_line(m, get_param(c, 'PortHandles').Outport(1), ph.Inport(i));
end
outn = {'stop_out', 'pwm_out'};
for i = 1:2
    b = add_block('simulink/Sinks/To Workspace', [m '/' outn{i}], 'VariableName', outn{i}, 'SaveFormat', 'Timeseries', 'Position', [400 40+60*i 480 70+60*i]);
    add_line(m, ph.Outport(i), get_param(b, 'PortHandles').Inport(1));
end
for s = ch.find('-isa', 'Stateflow.State')', try, s.LoggingInfo.DataLogging = true; catch, end, end

T = 25; none = zeros(0, 2);
% A: BT 두절 4.0~4.6 s(Hold 중 복구)와 8~11 s(Decel까지), 12~14 s에 속도 지령 0
out = runSc(m, T, steps([1 T], T), steps([4 4.6; 8 11], T), steps([12 14], T), steps(none, T), steps(none, T));
expectEdges(out.stop_out, [1 0; 9 1; 12.5 0]);
expectEdges(out.pwm_out,  [1 1]);
% B: BT 두절 4~9 s, 5.5 s에 스톨 펄스(이때 Decel 중)
out = runSc(m, T, steps([1 T], T), steps([4 9], T), steps(none, T), steps([5.5 5.8], T), steps(none, T));
expectEdges(out.stop_out, [1 0; 5 1; 9 0]);
expectEdges(out.pwm_out,  [1 1; 5.5 0; 9 1]);
% C: 스톨 펄스 3.0, 5.8, 8.6, 11.4 s (3번 복귀 후 4번째 래치), 13 s에 리셋
out = runSc(m, T, steps([1 T], T), steps(none, T), steps(none, T), steps([3 3.3; 5.8 6.1; 8.6 8.9; 11.4 11.7], T), steps([13 T], T));
expectEdges(out.pwm_out, [1 1; 3 0; 5 1; 5.8 0; 7.8 1; 8.6 0; 10.6 1; 11.4 0; 13.01 1]);
% D: BT 두절 4~20 s, 6.0 s에 스톨 펄스(Decel 중) -> 통신이 돌아오는 20 s에 복귀
out = runSc(m, T, steps([1 T], T), steps([4 20], T), steps(none, T), steps([6 6.3], T), steps(none, T));
expectEdges(out.pwm_out, [1 1; 6 0; 20 1]);
close_system(m, 0);
disp('check_mode_chart_redesign OK');

function s = setState(par, pos, lab)
    s = Stateflow.State(par); s.Position = pos; s.LabelString = lab;
end
function t = addTr(parent, src, dst, label)
    t = Stateflow.Transition(parent);
    if isempty(src)
        t.SourceEndpoint = dst.Position(1:2) + [dst.Position(3)/2, -25];   % 순서 중요: SourceEndpoint를 Destination보다 먼저
        t.Destination = dst; t.DestinationOClock = 0;
    else
        t.Source = src; t.Destination = dst;
    end
    if ~isempty(label), t.LabelString = label; end
end
function u = steps(iv, T)   % iv = [켜짐 꺼짐; ...] 구간 -> From Workspace용 [시각 값] (같은 시각 두 줄 = 계단)
    u = [0 0];
    for k = 1:size(iv, 1), u = [u; iv(k,1) 0; iv(k,1) 1; iv(k,2) 1; iv(k,2) 0]; end %#ok<AGROW>
    u = [u; T 0];
    if size(iv, 1) > 0 && iv(end, 2) >= T, u(end, :) = [T 1]; end
end
function out = runSc(m, T, init_in, bt_in, zero_in, stall_in, reset_in)
    assignin('base', 'init_in', init_in); assignin('base', 'bt_in', bt_in); assignin('base', 'zero_in', zero_in);
    assignin('base', 'stall_in', stall_in); assignin('base', 'reset_in', reset_in);
    out = sim(m, 'StopTime', num2str(T));
end
function expectEdges(ts, want)   % want = [시각 새값; ...]: 출력이 바뀐 시각과 값 (0.02 s 허용)
    v = double(ts.Data(:)); k = find(diff(v) ~= 0);
    got = [ts.Time(k + 1), v(k + 1)];
    assert(size(got, 1) == size(want, 1) && all(abs(got(:, 1) - want(:, 1)) < 0.02) && all(got(:, 2) == want(:, 2)), ...
        '%s 변화 불일치:\n기대 %s\n실제 %s', inputname(1), mat2str(want), mat2str(got));
end
