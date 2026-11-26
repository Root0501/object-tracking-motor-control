% models/mode_chart.slx(근호 님이 직접 만든 차트)를 임시 복사본에서 시험 5가지로 돌려 단언으로 확인하고 그림을 저장한다.
% 원본은 건드리지 않는다. 입력 5개를 From Workspace로 바꿔서 시나리오를 넣는다.
% 실행: matlab -batch "run('scripts/check_mode_chart.m')"
% 그림: work/mode_chart_scenarios/*.png (work/는 git에서 제외됨)
root = fileparts(fileparts(mfilename('fullpath')));
tmp = tempname; mkdir(tmp); copyfile(fullfile(root, 'models', 'mode_chart.slx'), fullfile(tmp, 'mode_chart.slx'));
oldpath = cd(tmp); cleanup = onCleanup(@() cd(oldpath)); %#ok<NASGU>
figdir = fullfile(root, 'work', 'mode_chart_scenarios'); if ~isfolder(figdir), mkdir(figdir); end
m = 'mode_chart'; load_system(m);

ph = get_param([m '/Chart'], 'PortHandles');
names = {'init_in', 'bt_in', 'zero_in', 'stall_in', 'reset_in'};   % init_done, bt_fault, bt_cmd_zero, stall, reset_cmd
order = [1 2 5 3 4];                                                % 위 입력이 연결된 Chart 입력 포트 번호
for i = 1:5, swapSource(ph.Inport(order(i)), [m '/fw_' names{i}], names{i}); end
outn = {'pwm_out', 'stop_out'};
for i = 1:2
    b = add_block('simulink/Sinks/To Workspace', [m '/tw' num2str(i)], 'VariableName', outn{i}, 'SaveFormat', 'Timeseries');
    add_line(m, ph.Outport(i), get_param(b, 'PortHandles').Inport(1));
end

T = 25; none = zeros(0, 2);
% 2026-11-26: Init -> Drive가 [init_done && bt_cmd_zero]로 바뀌어(래치 해제 뒤 이전 지령 출발 방지) 시작(0~1.5 s)과 리셋(시나리오 C의 13 s) 때 지령 0(bt_cmd_zero = 1)을 준다.
sc = struct('name', {}, 'title', {}, 'in', {}, 'stop', {}, 'pwm', {});
% A: BT 두절 4.0~4.6 s(Hold 중 복구)와 8~11 s(Decel까지), 속도 지령 0은 12~14 s
sc(end+1) = mk('A', 'BT 두절 4.0~4.6 s(Hold 중 복구), 8~11 s(Decel), 속도 지령 0은 12~14 s', ...
    {steps([1 T], T), steps([4 4.6; 8 11], T), steps([0 1.5; 12 14], T), steps(none, T), steps(none, T)}, [1 0; 9 1; 12.5 0], [1 1]);
% B: BT 두절 4~9 s, 5.5 s에 스톨(Decel 중)
sc(end+1) = mk('B', 'BT 두절 4~9 s, 5.5 s 스톨(Decel 중)', ...
    {steps([1 T], T), steps([4 9], T), steps([0 1.5], T), steps([5.5 5.8], T), steps(none, T)}, [1 0; 5 1; 9 0], [1 1; 5.5 0; 9 1]);
% C: 스톨 3번 복귀 후 4번째 래치, 13 s 리셋
sc(end+1) = mk('C', '스톨 3.0, 5.8, 8.6, 11.4 s (3번 복귀 후 래치), 13 s 리셋', ...
    {steps([1 T], T), steps(none, T), steps([0 1.5; 13 T], T), steps([3 3.3; 5.8 6.1; 8.6 8.9; 11.4 11.7], T), steps([13 T], T)}, ...
    [1 0; 3 1; 5 0; 5.8 1; 7.8 0; 8.6 1; 10.6 0; 11.4 1; 13.01 0], [1 1; 3 0; 5 1; 5.8 0; 7.8 1; 8.6 0; 10.6 1; 11.4 0; 13.01 1]);
% D: BT 두절 4~20 s, 6.0 s 스톨(Decel 중) -> 통신이 돌아오는 20 s에 복귀
sc(end+1) = mk('D', 'BT 두절 4~20 s, 6.0 s 스톨(Decel 중)', ...
    {steps([1 T], T), steps([4 20], T), steps([0 1.5], T), steps([6 6.3], T), steps(none, T)}, [1 0; 5 1; 20 0], [1 1; 6 0; 20 1]);
% E: BT 두절 4~9 s, 4.5 s 스톨(Hold 중)
sc(end+1) = mk('E', 'BT 두절 4~9 s, 4.5 s 스톨(Hold 중)', ...
    {steps([1 T], T), steps([4 9], T), steps([0 1.5], T), steps([4.5 4.8], T), steps(none, T)}, [1 0; 4.5 1; 9 0], [1 1; 4.5 0; 9 1]);

for k = 1:numel(sc)
    s = sc(k);
    for i = 1:5, assignin('base', names{i}, s.in{i}); end
    out = sim(m, 'StopTime', num2str(T));
    expectEdges(out.stop_out, s.stop, [s.name ' stop_cmd']);
    expectEdges(out.pwm_out, s.pwm, [s.name ' pwm_enable']);
    f = figure('Visible', 'off', 'Position', [100 100 900 620]);
    rows = {s.in{2}, 'bt\_fault'; s.in{3}, 'bt\_cmd\_zero'; s.in{4}, 'stall'};
    for r = 1:3
        subplot(5, 1, r); plot(rows{r, 1}(:, 1), rows{r, 1}(:, 2), 'b', 'LineWidth', 1.5); ylim([-0.2 1.2]); ylabel(rows{r, 2}); grid on; xlim([0 T]);
        if r == 1, title(['시험 ' s.name ': ' s.title]); end
    end
    subplot(5, 1, 4); stairs(out.pwm_out.Time, double(out.pwm_out.Data), 'r', 'LineWidth', 1.5); ylim([-0.2 1.2]); ylabel('pwm\_enable'); grid on; xlim([0 T]);
    subplot(5, 1, 5); stairs(out.stop_out.Time, double(out.stop_out.Data), 'r', 'LineWidth', 1.5); ylim([-0.2 1.2]); ylabel('stop\_cmd'); xlabel('시간 [s]'); grid on; xlim([0 T]);
    exportgraphics(f, fullfile(figdir, ['scenario_' s.name '.png']), 'Resolution', 110); close(f);
end
close_system(m, 0);
disp('check_mode_chart OK');

function s = mk(name, title, in, stopEdges, pwmEdges)
    s = struct('name', name, 'title', title, 'in', {in}, 'stop', stopEdges, 'pwm', pwmEdges);
end
function u = steps(iv, T)   % iv = [켜짐 꺼짐; ...] -> From Workspace용 [시각 값] (같은 시각 두 줄 = 계단)
    u = [0 0];
    for k = 1:size(iv, 1), u = [u; iv(k,1) 0; iv(k,1) 1; iv(k,2) 1; iv(k,2) 0]; end %#ok<AGROW>
    u = [u; T 0];
    if size(iv, 1) > 0 && iv(end, 2) >= T, u(end, :) = [T 1]; end
end
function expectEdges(ts, want, label)   % want = [시각 새값; ...] (0.02 s 허용)
    v = double(ts.Data(:)); k = find(diff(v) ~= 0);
    got = [ts.Time(k + 1), v(k + 1)];
    assert(size(got, 1) == size(want, 1) && all(abs(got(:, 1) - want(:, 1)) < 0.02) && all(got(:, 2) == want(:, 2)), ...
        '%s 변화 불일치:\n기대 %s\n실제 %s', label, mat2str(want), mat2str(got));
end
function swapSource(inport, newName, varname)   % Chart 입력 앞의 Data Type Conversion 입력을 From Workspace로 바꿈
    ln  = get_param(inport, 'Line');
    dtc = get_param(ln, 'SrcBlockHandle');
    dph = get_param(dtc, 'PortHandles');
    ln2 = get_param(dph.Inport(1), 'Line');
    old = get_param(ln2, 'SrcBlockHandle');
    pos = get_param(old, 'Position');
    delete_line(ln2); delete_block(old);
    nb = add_block('simulink/Sources/From Workspace', newName, 'VariableName', varname, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', pos);
    add_line(bdroot(newName), get_param(nb, 'PortHandles').Outport(1), dph.Inport(1));
end
