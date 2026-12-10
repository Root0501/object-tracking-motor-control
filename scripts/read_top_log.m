function read_top_log(port, seconds, name)
% otmc_top이 USART2(ST-LINK 가상 COM)로 보내는 19바이트 로그 프레임을 읽는다. 설계: docs/top-model-design.md 8절.
%   프레임(100 Hz, 리틀 엔디안): 헤더 170, bt_cmd(uint8), bt_fault(uint8), pwm_enable(uint8), stop_cmd(uint8), duty(uint8),
%                                rx_len(uint8, 그 스텝에 USART6으로 받은 바이트 수), target_rpm x10(int16), rpm_meas x10(int16),
%                                cnt_fl(uint32), cnt_rr(uint32)
%   사용: read_top_log                 -> COM4, 3초
%         read_top_log("COM5", 10)
%         read_top_log("COM4", 10, "stop") -> 100 Hz 전체를 work/log_stop.mat에, 그래프를 portfolio/images/21-stop.png에 저장
%         read_top_log("selftest")     -> 보드 없이 파서와 그래프 저장 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다. 115200 baud.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
if string(port) == "selftest", selftest(); return; end

s = serialport(port, 115200);
flush(s);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
f = parse_top_log(b(:));

n = numel(f.cmd);
fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), n, n / seconds);
if n < 2, return; end
fprintf("USART6으로 받은 바이트 합계(rx_len 합): %d\n", sum(f.rxlen));
fprintf("bt_cmd 최대 %d, bt_fault = 1인 프레임 %d개, pwm_enable = 1인 프레임 %d개, duty 최대 %d, target_rpm 최대 %.1f, rpm_meas 최대 %.1f\n", ...
    max(f.cmd), sum(f.flt), sum(f.en), max(f.duty), max(f.tgt), max(f.meas));
[jfl, jrr] = backJumps(f.fl, f.rr);
fprintf("역방향 점프(10 ms에 30카운트 초과): FL %d회, RR %d회\n", jfl, jrr);
k = unique([1:25:n, n]);   % 약 0.25 s 간격으로 줄여서 보여 준다
t = (k - 1)' * 0.01;
disp(table(t, f.cmd(k), f.flt(k), f.en(k), f.stop(k), f.duty(k), f.rxlen(k), f.tgt(k), f.meas(k), f.fl(k), f.rr(k), ...
    'VariableNames', {'t_s', 'bt_cmd', 'bt_fault', 'pwm_en', 'stop', 'duty', 'rx_len', 'tgt_rpm', 'rpm_meas', 'cnt_fl', 'cnt_rr'}));
if nargin > 2
    root = fileparts(fileparts(mfilename('fullpath')));
    saveLog(f, name, fullfile(root, 'work'), fullfile(root, 'portfolio', 'images'));
end
end

function [jfl, jrr] = backJumps(fl, rr)
% 전진이면 FL(16비트 TIM3)은 늘고 RR(32비트 TIM2)은 준다. 손으로 급히 되돌려도 세어진다.
jfl = sum(mod(diff(double(fl)) + 32768, 65536) - 32768 < -30);
jrr = sum(mod(diff(double(rr)) + 2^31, 2^32) - 2^31 > 30);
end

function saveLog(f, name, matDir, pngDir)
save(fullfile(matDir, "log_" + name + ".mat"), 'f');
t = (0:numel(f.cmd) - 1) * 0.01;
fig = figure('Visible', 'off', 'Position', [100 100 900 700]);
tl = tiledlayout(fig, 3, 1);
title(tl, name, 'Interpreter', 'none');
nexttile(tl); plot(t, f.tgt, t, f.meas); grid on; ylabel('RPM'); legend('target', 'measured');
nexttile(tl); plot(t, f.duty); grid on; ylabel('duty (%)');
nexttile(tl); stairs(t, [f.en, f.flt + 1.5, f.stop + 3]); grid on; ylim([-0.2 4.5]); xlabel('time (s)');
yticks([0 1 1.5 2.5 3 4]); yticklabels({'en 0', 'en 1', 'fault 0', 'fault 1', 'stop 0', 'stop 1'});
png = fullfile(pngDir, "21-" + name + ".png");
exportgraphics(fig, png);
close(fig);
disp("저장: " + png);
end

function selftest()
fr = @(cmd, flt, en, stop, duty, rxl, tgt10, meas10, fl, rr) [170, cmd, flt, en, stop, duty, rxl, typecast(int16(tgt10), 'uint8'), ...
    typecast(int16(meas10), 'uint8'), typecast(uint32(fl), 'uint8'), typecast(uint32(rr), 'uint8')];
b = [7 7 7, fr(0, 1, 1, 0, 0, 0, 0, 0, 0, 0), fr(75, 0, 1, 0, 100, 8, 1000, -25, 65535, 4294967295), fr(75, 0, 0, 1, 0, 0, 1000, 1234, 170, 170)]'; % 쓰레기 3바이트, double: 실제 read와 같게
f = parse_top_log(b);
assert(isequal(f.cmd, [0; 75; 75]) && isequal(f.flt, [1; 0; 0]) && isequal(f.en, [1; 1; 0]) && isequal(f.stop, [0; 0; 1]), "플래그 파서 시험 실패");
assert(isequal(f.duty, [0; 100; 0]) && isequal(f.rxlen, [0; 8; 0]), "duty와 rx_len 파서 시험 실패");
assert(isequal(f.tgt, [0; 100; 100]) && isequal(f.meas, [0; -2.5; 123.4]), "int16 x10 파서 시험 실패");
assert(isequal(f.fl, uint32([0; 65535; 170])) && isequal(f.rr, uint32([0; 4294967295; 170])), "카운트 파서 시험 실패(값 안의 170 포함)");
[jfl, jrr] = backJumps(uint32([65530; 20; 40; 65400]), uint32([100; 74; 48; 200])); % 정상 전진(랩 포함) 뒤 점프 한 번씩
assert(jfl == 1 && jrr == 1, "점프 세기 시험 실패");
saveLog(f, "selftest", tempdir, tempdir);
assert(isfile(fullfile(tempdir, "21-selftest.png")), "그래프 저장 시험 실패");
disp("read_top_log selftest OK");
end
