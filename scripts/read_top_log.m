function read_top_log(port, seconds)
% otmc_top이 USART2(ST-LINK 가상 COM)로 보내는 19바이트 로그 프레임을 읽는다. 설계: docs/top-model-design.md 8절.
%   프레임(100 Hz, 리틀 엔디안): 헤더 170, bt_cmd(uint8), bt_fault(uint8), pwm_enable(uint8), stop_cmd(uint8), duty(uint8),
%                                rx_len(uint8, 그 스텝에 USART6으로 받은 바이트 수), target_rpm x10(int16), rpm_meas x10(int16),
%                                cnt_fl(uint32), cnt_rr(uint32)
%   사용: read_top_log                 -> COM4, 3초
%         read_top_log("COM5", 10)
%         read_top_log("selftest")     -> 보드 없이 파서만 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다. 115200 baud.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
if string(port) == "selftest", selftest(); return; end

s = serialport(port, 115200);
flush(s);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
f = parseFrames(b(:));

n = numel(f.cmd);
fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), n, n / seconds);
if n < 2, return; end
fprintf("USART6으로 받은 바이트 합계(rx_len 합): %d\n", sum(f.rxlen));
fprintf("bt_cmd 최대 %d, bt_fault = 1인 프레임 %d개, pwm_enable = 1인 프레임 %d개, duty 최대 %d, target_rpm 최대 %.1f, rpm_meas 최대 %.1f\n", ...
    max(f.cmd), sum(f.flt), sum(f.en), max(f.duty), max(f.tgt), max(f.meas));
k = unique([1:25:n, n]);   % 약 0.25 s 간격으로 줄여서 보여 준다
t = (k - 1)' * 0.01;
disp(table(t, f.cmd(k), f.flt(k), f.en(k), f.stop(k), f.duty(k), f.rxlen(k), f.tgt(k), f.meas(k), f.fl(k), f.rr(k), ...
    'VariableNames', {'t_s', 'bt_cmd', 'bt_fault', 'pwm_en', 'stop', 'duty', 'rx_len', 'tgt_rpm', 'rpm_meas', 'cnt_fl', 'cnt_rr'}));
end

function f = parseFrames(b)
% 헤더 170이 19바이트 간격으로 이어질 때만 프레임으로 인정한다(값 안의 170과 구분).
L = 19;
b = uint8(b(:)); % read는 "uint8"을 지정해도 double을 돌려주므로 여기서 변환한다
n = numel(b);
f = struct('cmd', zeros(0, 1), 'flt', zeros(0, 1), 'en', zeros(0, 1), 'stop', zeros(0, 1), 'duty', zeros(0, 1), 'rxlen', zeros(0, 1), ...
    'tgt', zeros(0, 1), 'meas', zeros(0, 1), 'fl', zeros(0, 1, 'uint32'), 'rr', zeros(0, 1, 'uint32'));
i = 1;
while i + L - 1 <= n
    if b(i) == 170 && (i + L > n || b(i + L) == 170)
        f.cmd(end + 1, 1) = b(i + 1); %#ok<AGROW>
        f.flt(end + 1, 1) = b(i + 2); %#ok<AGROW>
        f.en(end + 1, 1) = b(i + 3); %#ok<AGROW>
        f.stop(end + 1, 1) = b(i + 4); %#ok<AGROW>
        f.duty(end + 1, 1) = b(i + 5); %#ok<AGROW>
        f.rxlen(end + 1, 1) = b(i + 6); %#ok<AGROW>
        f.tgt(end + 1, 1) = double(typecast(b(i + 7:i + 8), 'int16')) / 10; %#ok<AGROW>
        f.meas(end + 1, 1) = double(typecast(b(i + 9:i + 10), 'int16')) / 10; %#ok<AGROW>
        f.fl(end + 1, 1) = typecast(b(i + 11:i + 14), 'uint32'); %#ok<AGROW>
        f.rr(end + 1, 1) = typecast(b(i + 15:i + 18), 'uint32'); %#ok<AGROW>
        i = i + L;
    else
        i = i + 1;
    end
end
end

function selftest()
fr = @(cmd, flt, en, stop, duty, rxl, tgt10, meas10, fl, rr) [170, cmd, flt, en, stop, duty, rxl, typecast(int16(tgt10), 'uint8'), ...
    typecast(int16(meas10), 'uint8'), typecast(uint32(fl), 'uint8'), typecast(uint32(rr), 'uint8')];
b = [7 7 7, fr(0, 1, 1, 0, 0, 0, 0, 0, 0, 0), fr(75, 0, 1, 0, 100, 8, 1000, -25, 65535, 4294967295), fr(75, 0, 0, 1, 0, 0, 1000, 1234, 170, 170)]'; % 쓰레기 3바이트, double: 실제 read와 같게
f = parseFrames(b);
assert(isequal(f.cmd, [0; 75; 75]) && isequal(f.flt, [1; 0; 0]) && isequal(f.en, [1; 1; 0]) && isequal(f.stop, [0; 0; 1]), "플래그 파서 시험 실패");
assert(isequal(f.duty, [0; 100; 0]) && isequal(f.rxlen, [0; 8; 0]), "duty와 rx_len 파서 시험 실패");
assert(isequal(f.tgt, [0; 100; 100]) && isequal(f.meas, [0; -2.5; 123.4]), "int16 x10 파서 시험 실패");
assert(isequal(f.fl, uint32([0; 65535; 170])) && isequal(f.rr, uint32([0; 4294967295; 170])), "카운트 파서 시험 실패(값 안의 170 포함)");
disp("read_top_log selftest OK");
end
