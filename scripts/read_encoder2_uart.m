function read_encoder2_uart(port, seconds, countsPerRev)
% nucleo_dual_test가 USART2(ST-LINK 가상 COM)로 보내는 11바이트 프레임을 읽는다(엔코더 2개).
%   프레임(100 Hz, 리틀 엔디안): 헤더 170, FL 카운트(uint32, TIM3 16비트), FL 방향(uint8),
%                                RR 카운트(uint32, TIM2 32비트), RR 방향(uint8). 방향 0 = 증가, 1 = 감소.
%   전진 방향 부호: FL은 카운트 증가, RR은 카운트 감소(포트폴리오 11). RPM은 이 부호를 반영해 전진을 양수로 출력한다.
%   사용: read_encoder2_uart            -> COM4, 3초, 회전당 3840
%         read_encoder2_uart("COM5", 5)
%         read_encoder2_uart("selftest") -> 보드 없이 파서만 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
if nargin < 3, countsPerRev = 3840; end % 출력축 1회전당 카운트(32 x 120, 2026-11-16 결정)
if string(port) == "selftest", selftest(); return; end

s = serialport(port, 115200);
flush(s);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
f = parseFrames(b(:));

n = numel(f.fl);
fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), n, n / seconds);
if n < 2, return; end
dt = (n - 1) * 0.01; % 프레임 간격 0.01 s(모델 샘플 시간)
sfl = stepCounts(f.fl, 2^16);
srr = stepCounts(f.rr, 2^32);
nfl = sum(sfl);
nrr = sum(srr);
rfl = nfl / dt;          % FL: 전진 = 카운트 증가
rrr = -nrr / dt;         % RR: 전진 = 카운트 감소, 부호를 뒤집어 전진을 양수로
fprintf("FL(TIM3): 순 카운트 %d, 카운트 속도 %.1f/s, 전진 RPM %.1f (회전당 %g 카운트 가정), 방향 0: %d개, 1: %d개\n", nfl, nfl / dt, rfl / countsPerRev * 60, countsPerRev, sum(f.dfl == 0), sum(f.dfl == 1));
fprintf("RR(TIM2): 순 카운트 %d, 카운트 속도 %.1f/s, 전진 RPM %.1f (부호 반전 후), 방향 0: %d개, 1: %d개\n", nrr, nrr / dt, rrr / countsPerRev * 60, sum(f.drr == 0), sum(f.drr == 1));
% 정지 중에는 방향 비트가 마지막 방향을 유지하는 것으로 보이므로(2026-11-16 시험, 미검증) 카운트가 변한 프레임만 센다
dfl = f.dfl(2:end); drr = f.drr(2:end);
fprintf("움직인 프레임(카운트가 변한 프레임)의 방향 비트: FL 0: %d개, 1: %d개 / RR 0: %d개, 1: %d개\n", ...
    sum(dfl(sfl ~= 0) == 0), sum(dfl(sfl ~= 0) == 1), sum(drr(srr ~= 0) == 0), sum(drr(srr ~= 0) == 1));
k = 1:min(6, n);
disp(table(f.fl(k), f.dfl(k), f.rr(k), f.drr(k), 'VariableNames', {'cnt_fl', 'dir_fl', 'cnt_rr', 'dir_rr'}));
end

function f = parseFrames(b)
% 헤더 170이 11바이트 간격으로 이어질 때만 프레임으로 인정한다(카운트 안의 170과 구분).
L = 11;
b = uint8(b(:)); % read는 "uint8"을 지정해도 double을 돌려주므로 여기서 변환한다
n = numel(b);
f = struct('fl', zeros(0, 1, 'uint32'), 'dfl', zeros(0, 1, 'uint8'), 'rr', zeros(0, 1, 'uint32'), 'drr', zeros(0, 1, 'uint8'));
i = 1;
while i + L - 1 <= n
    if b(i) == 170 && (i + L > n || b(i + L) == 170)
        f.fl(end + 1, 1) = typecast(b(i + 1:i + 4), 'uint32'); %#ok<AGROW>
        f.dfl(end + 1, 1) = b(i + 5); %#ok<AGROW>
        f.rr(end + 1, 1) = typecast(b(i + 6:i + 9), 'uint32'); %#ok<AGROW>
        f.drr(end + 1, 1) = b(i + 10); %#ok<AGROW>
        i = i + L;
    else
        i = i + 1;
    end
end
end

function d = stepCounts(cnt, modulus)
% 카운터는 0 ~ modulus-1을 순환하므로 샘플 사이 차이를 -modulus/2 ~ modulus/2-1로 접는다. 합이 순 카운트다.
d = mod(diff(double(cnt)) + modulus / 2, modulus) - modulus / 2;
end

function selftest()
fr = @(fl, dfl, rr, drr) [170, typecast(uint32(fl), 'uint8'), dfl, typecast(uint32(rr), 'uint8'), drr];
b = [7 7 7, fr(65534, 0, 2, 1), fr(1, 0, 0, 1), fr(3, 0, 4294967295, 1)]'; % 쓰레기 3바이트, double: 실제 read와 같게
f = parseFrames(b);
assert(isequal(f.fl, uint32([65534; 1; 3])) && isequal(f.rr, uint32([2; 0; 4294967295])) && isequal(f.dfl, uint8([0; 0; 0])) && isequal(f.drr, uint8([1; 1; 1])), "파서 시험 실패");
assert(sum(stepCounts(f.fl, 2^16)) == 5, "FL 순환 시험 실패");   % 65534 -> 1 -> 3
assert(sum(stepCounts(f.rr, 2^32)) == -3, "RR 순환 시험 실패");  % 2 -> 0 -> 4294967295(= -1): 감소 3
disp("read_encoder2_uart selftest OK");
end
