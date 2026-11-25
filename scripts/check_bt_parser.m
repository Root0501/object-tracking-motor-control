% 폰 명령 수신 파서(BtParser)를 시험한다. 설계: docs/bt-parser-design.md, 프레임 사양: docs/bt-command-spec.md.
% 시험 대상: models/bt_parser.slx 최상위의 서브시스템 BtParser (근호 님이 만든 것).
%   입력 1 rx_data(uint8 벡터 32), 2 rx_len -> 출력 1 bt_cmd(double), 2 bt_fault(boolean), 3 reset_cmd(boolean)
% 12 s(1200스텝) 시나리오로 바이트 스트림을 만들어 넣고, (1) 독립 기준 구현과 모든 스텝을 비교, (2) 손으로 정한 시점의 값을 단언한다.
% 원본 모델은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_bt_parser.m')"
% (다른 모델을 시험하려면 실행 전에 btMdlPath 변수에 .slx 경로를 넣는다.)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('btMdlPath', 'var'), userMdl = btMdlPath; else, userMdl = fullfile(root, 'models', 'bt_parser.slx'); end
assert(isfile(userMdl), '시험 대상이 없다: %s (서브시스템 BtParser를 만든 뒤 다시 실행한다)', userMdl);
[~, mdl] = fileparts(userMdl);
load_system(userMdl);
src = [mdl '/BtParser'];
assert(~isempty(find_system(mdl, 'SearchDepth', 1, 'Name', 'BtParser')), '%s 최상위에 BtParser 서브시스템이 없다', mdl);
inNames = {'rx_data', 'rx_len'}; outNames = {'bt_cmd', 'bt_fault', 'reset_cmd'};
[inBlk, inPorts] = portBlocks(src, 'Inport');
assert(isequal(inPorts, inNames), '입력 포트가 {rx_data, rx_len} 순서가 아니다');
[~, outPorts] = portBlocks(src, 'Outport');
assert(isequal(outPorts, outNames), '출력 포트가 {bt_cmd, bt_fault, reset_cmd} 순서가 아니다');
lenType = get_param(inBlk{2}, 'OutDataTypeStr');
if startsWith(lenType, 'Inherit'), lenType = 'uint32'; end

% ---- 시나리오: 스텝 k(0부터)마다 도착하는 바이트 ----
Ts = 0.01; N = 1200;
chunks = repmat({uint8([])}, N, 1);
reg = 20:5:295; reg(ismember(reg, [60 100 105 150 155])) = [];
for k = reg
    if k < 100, s = 75; elseif k < 200, s = 30; else, s = 120; end
    chunks = put(chunks, k, mkFrame(s, 'D'));
end
f = mkFrame(45, 'D');  chunks = put(chunks, 60, f(1:3));  chunks = put(chunks, 61, f(4:8));     % 두 스텝에 나뉨
f = mkFrame(33, 'D');  for i = 1:8, chunks = put(chunks, 99 + i, f(i)); end                       % 바이트 하나씩(100~107)
chunks = put(chunks, 150, [mkFrame(30, 'D'), mkFrame(31, 'D')]);                                    % 한 스텝에 두 프레임
chunks = put(chunks, 178, uint8([97 98 99 13 10]));                                                 % 잡음(`$` 없음)
chunks = put(chunks, 182, badSum(mkFrame(90, 'D')));                                                % 체크섬 틀림
chunks = put(chunks, 187, mkFrame(130, 'D'));                                                       % 범위 초과(체크섬은 맞음)
chunks = put(chunks, 192, mkFrame(75, 'X'));                                                        % 명령 종류 틀림(체크섬은 맞음)
f = mkFrame(75, 'D');  chunks = put(chunks, 212, [f(1:6) 10]);                                      % 길이 부족 `$075D7\n`(7바이트)
chunks = put(chunks, 213, mkFrame(110, 'D'));                                                       % 바로 뒤의 정상 프레임(재동기)
for k = 400:5:495, chunks = put(chunks, k, badSum(mkFrame(60, 'D'))); end                           % 불량 프레임만 1 s
for k = 500:5:695, chunks = put(chunks, k, mkFrame(60, 'D')); end
for k = 700:5:795, chunks = put(chunks, k, mkFrame(0, 'S')); end
for k = 800:5:895, chunks = put(chunks, k, mkFrame(90, 'D')); end                                   % 정지 래치 중 속도 90 (무시)
for k = 900:5:945, chunks = put(chunks, k, mkFrame(1, 'D')); end                                    % 속도 1에서 해제
for k = 950:5:995, chunks = put(chunks, k, mkFrame(60, 'D')); end
for k = 1000:5:1015, chunks = put(chunks, k, mkFrame(0, 'R')); end
for k = 1020:5:1195, chunks = put(chunks, k, mkFrame(60, 'D')); end

% ---- 시험 모델 ----
rx = zeros(N, 32); len = zeros(N, 1);
for k = 1:N, b = chunks{k}; assert(numel(b) <= 32, '한 스텝 바이트가 32개를 넘는다(스텝 %d)', k - 1); rx(k, 1:numel(b)) = double(b); len(k) = numel(b); end
t = (0:N-1)' * Ts;
sys = 'bp_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(Ts));
add_block(src, [sys '/BtParser']);
P = @(blk) get_param(blk, 'PortHandles');
ph = P([sys '/BtParser']);
assignin('base', 'bp_rx', [t rx]); assignin('base', 'bp_len', [t len]);
dtype = {'uint8', lenType}; vname = {'bp_rx', 'bp_len'};
for i = 1:2
    b = add_block('simulink/Sources/From Workspace', [sys '/fw' num2str(i)], 'VariableName', vname{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'SampleTime', num2str(Ts), 'Position', [20 40+80*i 100 70+80*i]);
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc' num2str(i)], 'OutDataTypeStr', dtype{i}, 'Position', [140 40+80*i 200 70+80*i]);
    add_line(sys, P(b).Outport(1), P(c).Inport(1)); add_line(sys, P(c).Outport(1), ph.Inport(i));
end
for i = 1:3
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw' num2str(i)], 'VariableName', [outNames{i} '_out'], 'SaveFormat', 'Array', 'Position', [400 20+60*i 470 50+60*i]);
    add_line(sys, ph.Outport(i), P(tw).Inport(1));
end
out = sim(sys, 'StopTime', num2str((N-1) * Ts));
cmd = out.bt_cmd_out(:); flt = double(out.bt_fault_out(:)); rst = double(out.reset_cmd_out(:));
assert(numel(cmd) == N && numel(flt) == N && numel(rst) == N, '출력 점 수가 %d개가 아니다', N);
close_system(sys, 0);

% ---- (1) 독립 기준 구현과 모든 스텝 비교 ----
[rc, rf, rr] = refParser(chunks);
bad = find(abs(cmd - rc) > 1e-9 | flt ~= rf | rst ~= rr);
if ~isempty(bad)
    for n = bad(1:min(end, 10))'
        fprintf('불일치 스텝 %d: 기대 [cmd %g, fault %d, reset %d], 실제 [cmd %g, fault %d, reset %d]\n', n - 1, rc(n), rf(n), rr(n), cmd(n), flt(n), rst(n));
    end
    error('check_bt_parser:diff', '기준 구현과 다른 스텝이 %d개다', numel(bad));
end
fprintf('기준 구현과 %d스텝 모두 일치\n', N);

% ---- (2) 손으로 정한 시점 단언: [스텝, 기대 bt_cmd, 기대 bt_fault, 기대 reset_cmd] ----
want = [  10   0 1 0;   % 아무것도 안 옴
          20  75 0 0;   % 첫 프레임, 같은 스텝에 반영
          60  75 0 0;   % 두 스텝에 나뉜 프레임(앞 3바이트만)
          61  45 0 0;   % 뒤 5바이트가 오면 완성
          65  75 0 0;
         106  75 0 0;   % 바이트 하나씩 오는 프레임(7바이트까지)
         107  33 0 0;   % 8번째 바이트에서 완성
         150  31 0 0;   % 한 스텝에 프레임 두 개(마지막 값 31)
         178  30 0 0;   % 잡음은 버려짐
         182  30 0 0;   % 체크섬 틀림은 버려짐
         187  30 0 0;   % 범위 초과(130)는 버려짐
         192  30 0 0;   % 명령 종류 X는 버려짐
         212 120 0 0;   % 길이 부족 프레임은 아무 일도 없음
         213 110 0 0;   % 바로 뒤 정상 프레임으로 재동기
         215 120 0 0;
         295 120 0 0;   % 마지막 유효 프레임
         324 120 0 0;   % 29스텝째까지 정상
         325 120 1 0;   % 30스텝째 끊김, 지령은 마지막 값 유지
         450 120 1 0;   % 불량 프레임만 오는 동안 끊김 유지(감시 시간 초기화 안 됨)
         499 120 1 0;
         500  60 0 0;   % 유효 프레임이 오면 즉시 복구
         699  60 0 0;
         700   0 0 0;   % S: 지령 0
         799   0 0 0;
         850   0 0 0;   % 정지 래치 중 D090은 무시(유효 프레임이라 끊김은 아님)
         899   0 0 0;
         900   1 0 0;   % D001로 해제
         950  60 0 0;   % 이후 정상 재개
        1000  60 0 1;   % R: reset_cmd 1, 지령은 그대로
        1019  60 0 1;
        1020  60 0 0;   % 마지막 R(1015)로부터 5스텝 뒤 0
        1199  60 0 0];
got = [want(:, 1), cmd(want(:, 1) + 1), flt(want(:, 1) + 1), rst(want(:, 1) + 1)];
disp(array2table([want got(:, 2:4)], 'VariableNames', {'step', 'cmd_e', 'flt_e', 'rst_e', 'cmd', 'flt', 'rst'}));
okRows = all(abs(got(:, 2:4) - want(:, 2:4)) < 1e-9, 2);
assert(all(okRows), '손으로 정한 시점 %d개가 기대와 다르다: 스텝 %s', sum(~okRows), mat2str(want(~okRows, 1)'));
assert(all(flt(326:500) == 1), '불량 프레임만 오는 구간에서 bt_fault가 풀렸다');
disp('check_bt_parser OK');

function chunks = put(chunks, k, bytes)   % 스텝 k(0부터)에 도착하는 바이트를 덧붙인다
chunks{k + 1} = [chunks{k + 1}, uint8(bytes(:)')];
end
function f = mkFrame(spd, c)   % '$' + 속도 3자리 + 명령 + XOR 2자리(16진 대문자) + '\n'
body = [sprintf('%03d', spd) c];
x = uint8(0); for ch = body, x = bitxor(x, uint8(ch)); end
f = uint8(['$' body sprintf('%02X', x) 10]);
end
function f = badSum(f)   % 체크섬 마지막 글자를 바꿔 틀리게 만든다
v = mod(hex2dec(char(f(7))) + 1, 16); f(7) = uint8(dec2hex(v));
end
function [blk, names] = portBlocks(sub, type)   % 포트 번호 순서의 블록 경로와 이름
b = find_system(sub, 'SearchDepth', 1, 'BlockType', type);
p = cellfun(@(x) str2double(get_param(x, 'Port')), b);
[~, i] = sort(p); blk = b(i); names = cellstr(get_param(blk, 'Name'))';
end
function ok = validFrame(seg)   % 8바이트 프레임 검사 (spd, cmd는 호출한 쪽이 다시 읽는다)
ok = false;
if seg(1) ~= 36 || seg(8) ~= 10, return; end
d = double(seg(2:4)); if any(d < 48 | d > 57), return; end
if 100 * (d(1) - 48) + 10 * (d(2) - 48) + (d(3) - 48) > 120, return; end
if ~ismember(seg(5), uint8('DSR')), return; end
h = double(seg(6:7)); if any(~((h >= 48 & h <= 57) | (h >= 65 & h <= 70))), return; end
x = uint8(0); for i = 2:5, x = bitxor(x, seg(i)); end
ok = (hex2dec(char(seg(6:7))) == double(x));
end
function [cmd, flt, rst] = refParser(chunks)   % 독립 기준 구현: 스트림 전체를 훑어 프레임을 찾고 스텝별 출력을 계산한다
N = numel(chunks); bytes = uint8([]); stepOf = [];
for k = 1:N, b = chunks{k}; bytes = [bytes, b]; stepOf = [stepOf, k * ones(1, numel(b))]; end %#ok<AGROW>
ev = zeros(0, 3); i = 1; M = numel(bytes);
while i <= M
    if bytes(i) ~= 36, i = i + 1; continue; end
    if i + 7 > M, break; end
    seg = bytes(i:i+7);
    j = find(seg(2:end) == 36, 1);
    if ~isempty(j), i = i + j; continue; end              % 도중의 $에서 다시 맞춤
    if validFrame(seg)
        ev(end+1, :) = [stepOf(i+7), 100*(double(seg(2))-48) + 10*(double(seg(3))-48) + (double(seg(4))-48), double(seg(5))]; %#ok<AGROW>
    end
    i = i + 8;
end
cmd = zeros(N, 1); flt = zeros(N, 1); rst = zeros(N, 1);
age = 30; spd = 0; latch = false; rt = 0;
for k = 1:N
    got = false;
    for r = find(ev(:, 1) == k)'
        got = true; age = 0; s = ev(r, 2); c = char(ev(r, 3));
        switch c
            case 'D'
                if ~latch, spd = s; elseif s <= 1, latch = false; spd = s; end
            case 'S'
                latch = true; spd = 0;
            case 'R'
                rt = 5;
        end
    end
    if ~got, age = min(age + 1, 30); end
    cmd(k) = spd; flt(k) = age >= 30; rst(k) = rt > 0; rt = max(rt - 1, 0);
end
end
