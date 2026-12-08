function ok = read_can_parser_uart(port, seconds)
% CanParser 보드 루프백 시험의 UART 로그(USART2, 100 Hz)를 읽고 판정한다.
%   프레임 7바이트: 헤더 170, vref, control_state, hb_ok, rx_status(0 = 받음), lost_cnt(uint16, 리틀 엔디안)
%   송신기: models/experiments/can_test_tx_fcn.m (10 s 주기, 마지막 2 s 두절)
%   사용: read_can_parser_uart              -> COM4, 25초
%         read_can_parser_uart("COM5", 30)
%         read_can_parser_uart("selftest")  -> 보드 없이 판정 코드만 시험
%   숫자 벡터를 주면 그 바이트를 판정한다.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 25; end
if isnumeric(port), ok = judge(parseFrames(port)); return; end
if string(port) == "selftest", selftest(); ok = true; return; end

s = serialport(port, 115200);
flush(s);
fprintf("%d초 동안 받는 중...\n", seconds);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
f = parseFrames(b);
fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), size(f, 1), size(f, 1) / seconds);
ok = judge(f);
if isempty(f), return; end

root = fileparts(fileparts(mfilename('fullpath')));
if ~isfolder(fullfile(root, 'work')), mkdir(fullfile(root, 'work')); end
save(fullfile(root, 'work', 'log_can_parser.mat'), 'f');
t = (0:size(f, 1) - 1)' / 100;
fig = figure('Visible', 'off', 'Position', [100 100 900 500]);
names = {'vref', 'control\_state', 'hb\_ok', 'lost\_cnt'}; cols = [1 2 3 5];
for i = 1:4
    subplot(4, 1, i); stairs(t, f(:, cols(i))); ylabel(names{i}); grid on
end
xlabel('t (s)');
exportgraphics(fig, fullfile(root, 'portfolio', 'images', '23-can-parser-loopback.png'));
close(fig);
fprintf("저장: work/log_can_parser.mat, portfolio/images/23-can-parser-loopback.png\n");
end

function f = parseFrames(b)
% 열: vref, control_state, hb_ok, rx_status, lost_cnt. 헤더가 7바이트 간격으로 이어질 때만 인정한다.
L = 7;
b = uint8(b(:));
f = zeros(floor(numel(b) / L), 5);
n = 0; i = 1;
while i + L - 1 <= numel(b)
    if b(i) == 170 && (i + L > numel(b) || b(i + L) == 170)
        n = n + 1;
        f(n, :) = [double(b(i + 1:i + 4))', double(b(i + 5)) + 256 * double(b(i + 6))];
        i = i + L;
    else
        i = i + 1;
    end
end
f = f(1:n, :);
end

function ok = judge(f)
ok = false;
if size(f, 1) < 1500, fprintf("판정 불가: 프레임이 %d개뿐이다(15 s 이상 필요)\n", size(f, 1)); return; end
vref = f(:, 1); cs = f(:, 2); hb = f(:, 3); st = f(:, 4); lost = f(:, 5);
rate = sum(st == 0) / (size(f, 1) / 100);
seen = unique(vref(hb == 1))';
d = diff([1; hb; 1]);                       % 처음과 끝에 걸친 두절은 세지 않는다
from = find(d == -1); to = find(d == 1);
whole = from > 1 & to <= numel(hb);
off = (to(whole) - from(whole))' / 100;
pass = [rate >= 7 && rate <= 9, ...
        all(ismember([30 60 90 120], seen)), ...
        all(cs == ismember(vref, [30 60 90 120])), ...
        ~isempty(off) && all(off >= 1.5 & off <= 1.7), ...
        max(lost) == 0];
text = [sprintf("프레임 수신 %.1f개/초 (기대 약 8)", rate), ...
        "hb_ok일 때 받은 vref: " + mat2str(seen) + " (기대 30 60 90 120)", ...
        "control_state가 vref와 맞음", ...
        "두절 구간(s): " + mat2str(off, 3) + " (기대 약 1.6)", ...
        sprintf("lost_cnt 최대 %d (기대 0)", max(lost))];
mark = ["실패", "통과"];
for i = 1:numel(pass), fprintf("[%s] %s\n", mark(pass(i) + 1), text(i)); end
ok = all(pass);
fprintf("판정: %s\n", mark(ok + 1));
end

function selftest()
% 기대 동작을 직접 만든 바이트(2500프레임)는 통과, 빠진 프레임이 생긴 것은 실패해야 한다.
k = mod((0:2499)', 1000);
lim = [30; 60; 90; 120];
vref = lim(min(floor(k / 200), 3) + 1);
hb = double(k < 840);
st = double(~(k < 800 & mod(k, 10) == 0));
m = [170 * ones(2500, 1), vref, ones(2500, 1), hb, st, zeros(2500, 2)]';
assert(read_can_parser_uart(m(:)), '정상 데이터가 통과하지 못했다');
m(6, 2000:end) = 1;
assert(~read_can_parser_uart(m(:)), '빠진 프레임이 걸러지지 않았다');
disp('selftest OK');
end
