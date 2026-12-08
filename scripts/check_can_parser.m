% 표지판 CAN 프레임 수신 파서(CanParser)를 시험한다. 설계: docs/can-parser-design.md
% 시험 대상: models/can_parser.slx 최상위의 서브시스템 CanParser (근호 님이 만든 것).
%   입력 rx_data(uint8 8개), rx_len(uint8), rx_id(uint32), rx_status(uint8)
%   출력 vref(uint8), control_state(uint8), hb_ok(boolean), lost_cnt(uint16)
% 6 s(600스텝) 시나리오를 넣고 (1) 기준 구현과 모든 스텝 비교, (2) 손으로 정한 시점의 값을 단언한다.
% 원본 모델은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_can_parser.m')"
% (다른 모델을 시험하려면 실행 전에 canMdlPath 변수에 .slx 경로를 넣는다.)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('canMdlPath', 'var'), userMdl = canMdlPath; else, userMdl = fullfile(root, 'models', 'can_parser.slx'); end
assert(isfile(userMdl), '시험 대상이 없다: %s (서브시스템 CanParser를 만든 뒤 다시 실행한다)', userMdl);
[~, mdl] = fileparts(userMdl);
load_system(userMdl);
src = [mdl '/CanParser'];
assert(~isempty(find_system(mdl, 'SearchDepth', 1, 'Name', 'CanParser')), '%s 최상위에 CanParser 서브시스템이 없다', mdl);
inNames = {'rx_data', 'rx_len', 'rx_id', 'rx_status'}; inTypes = {'uint8', 'uint8', 'uint32', 'uint8'};
outNames = {'vref', 'control_state', 'hb_ok', 'lost_cnt'}; outTypes = {'uint8', 'uint8', 'logical', 'uint16'};
assert(isequal(portNames(src, 'Inport'), inNames), '입력 포트 이름·순서가 %s 이(가) 아니다', strjoin(inNames, ', '));
assert(isequal(portNames(src, 'Outport'), outNames), '출력 포트 이름·순서가 %s 이(가) 아니다', strjoin(outNames, ', '));

% ---- 시나리오: 받은 것이 없는 스텝에는 그럴듯한 낡은 값을 남겨 둔다 ----
Ts = 0.01; N = 600;
data = repmat([30 1 99 1 0 0 0 0], N, 1); len = 4 * ones(N, 1); id = 256 * ones(N, 1); st = ones(N, 1);
% [스텝(0부터), id, dlc, byte0, byte1, alive, byte3]
fr = [100 256 4   0 0   0 0;   % 팀원의 첫 프레임
      110 256 4  60 1   1 1;
      120 256 4  60 0   2 1;   % byte1 = 0 이어도 상한 값은 그대로
      130 100 4  30 1   3 1;   % 다른 ID(10진 100)
      140 256 8  30 1   3 1;   % DLC 8
      150 256 4  90 1   3 1;
      160 256 4  90 1   6 1;   % alive 3 -> 6 : 2개 빠짐
      170 256 4  45 1   7 1;   % 정해지지 않은 속도
      180 256 4 120 1   7 1;   % 같은 alive
      190 256 4 120 1 254 1;   % 7 -> 254 : 246개 빠짐
      200 256 4 120 1 255 1;
      210 256 4 120 1   0 1;   % 255 -> 0 은 빠진 것 없음
      220 256 4  30 1   1 1;   % 여기서 두절
      400 256 4   0 0   0 0;   % 팀원 프로그램 재시작
      410 256 4  60 1   1 1];
for i = 1:size(fr, 1)
    k = fr(i, 1) + 1;
    id(k) = fr(i, 2); len(k) = fr(i, 3); data(k, 1:4) = fr(i, 4:7); st(k) = 0;
end
st(481:10:571) = 0; id(481:10:571) = 100;   % 480~570: 다른 ID만 온다 -> hb_ok 를 되살리지 않는다

% ---- 시험 모델 ----
t = (0:N-1)' * Ts;
sys = 'cp_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(Ts));
add_block(src, [sys '/CanParser']);
P = @(blk) get_param(blk, 'PortHandles');
ph = P([sys '/CanParser']);
vals = {data, len, id, st};
for i = 1:4
    assignin('base', ['cp_' inNames{i}], [t vals{i}]);
    b = add_block('simulink/Sources/From Workspace', [sys '/fw' num2str(i)], 'VariableName', ['cp_' inNames{i}], 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'SampleTime', num2str(Ts), 'Position', [20 40+80*i 100 70+80*i]);
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc' num2str(i)], 'OutDataTypeStr', inTypes{i}, 'Position', [140 40+80*i 200 70+80*i]);
    add_line(sys, P(b).Outport(1), P(c).Inport(1)); add_line(sys, P(c).Outport(1), ph.Inport(i));
end
for i = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw' num2str(i)], 'VariableName', [outNames{i} '_out'], 'SaveFormat', 'Array', 'Position', [400 20+60*i 470 50+60*i]);
    add_line(sys, ph.Outport(i), P(tw).Inport(1));
end
out = sim(sys, 'StopTime', num2str((N-1) * Ts));
got = zeros(N, 4);
for i = 1:4
    v = out.([outNames{i} '_out']);
    assert(isa(v, outTypes{i}), '%s 의 형이 %s 이(가) 아니라 %s 이다', outNames{i}, outTypes{i}, class(v));
    assert(numel(v) == N, '%s 의 점 수가 %d개가 아니다', outNames{i}, N);
    got(:, i) = double(v(:));
end
close_system(sys, 0);

% ---- (1) 기준 구현과 모든 스텝 비교 ----
ref = refParser(data, len, id, st);
bad = find(any(got ~= ref, 2));
if ~isempty(bad)
    for n = bad(1:min(end, 10))'
        fprintf('불일치 스텝 %d: 기대 [vref %d, cs %d, hb %d, lost %d], 실제 [vref %d, cs %d, hb %d, lost %d]\n', n - 1, ref(n, :), got(n, :));
    end
    error('check_can_parser:diff', '기준 구현과 다른 스텝이 %d개다', numel(bad));
end
fprintf('기준 구현과 %d스텝 모두 일치\n', N);

% ---- (2) 손으로 정한 시점: [스텝, vref, control_state, hb_ok, lost_cnt] ----
want = [  50   0 0 0   0;   % 낡은 값만 남아 있음
         100   0 0 1   0;
         110  60 1 1   0;
         120  60 1 1   0;
         130  60 1 1   0;   % 다른 ID 무시
         140  60 1 1   0;   % 다른 DLC 무시
         150  90 1 1   0;   % 130, 140 은 alive 를 쓰지 않았으므로 2 -> 3
         160  90 1 1   2;
         170  45 0 1   2;
         180 120 1 1   2;
         190 120 1 1 248;
         210 120 1 1 248;
         269  30 1 1 248;   % 마지막 프레임(220) 뒤 49스텝
         270  30 1 0 248;   % 50스텝째 끊김, 값은 유지
         399  30 1 0 248;
         400   0 0 1 248;   % 재시작 첫 프레임: 손실로 세지 않음
         410  60 1 1 248;
         459  60 1 1 248;
         460  60 1 0 248;
         599  60 1 0 248];
at = got(want(:, 1) + 1, :);
disp(array2table([want at], 'VariableNames', {'step', 'vref_e', 'cs_e', 'hb_e', 'lost_e', 'vref', 'cs', 'hb', 'lost'}));
okRows = all(at == want(:, 2:5), 2);
assert(all(okRows), '손으로 정한 시점 %d개가 기대와 다르다: 스텝 %s', sum(~okRows), mat2str(want(~okRows, 1)'));
disp('check_can_parser OK');

function names = portNames(sub, type)   % 포트 번호 순서의 이름
b = find_system(sub, 'SearchDepth', 1, 'BlockType', type);
[~, i] = sort(cellfun(@(x) str2double(get_param(x, 'Port')), b));
names = cellstr(get_param(b(i), 'Name'))';
end
function r = refParser(data, len, id, st)   % 기준 구현: 받아들인 스텝 목록에서 스텝별 출력을 계산한다
N = numel(st); r = zeros(N, 4);
last = -inf; vref = 0; alive = 0; lost = 0;
for k = 1:N
    if st(k) == 0 && id(k) == 256 && len(k) == 4
        if k - last <= 50 && data(k, 3) ~= alive, lost = lost + mod(data(k, 3) - alive - 1, 256); end
        last = k; vref = data(k, 1); alive = data(k, 3);
    end
    r(k, :) = [vref, any(vref == [30 60 90 120]), k - last < 50, lost];
end
end
