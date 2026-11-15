function read_encoder_uart(port, seconds, countsPerRev)
% nucleo_encoder_uart_test가 USART2(ST-LINK 가상 COM)로 보내는 6바이트 프레임을 읽는다.
%   프레임: 헤더 170(uint8), 카운트(uint32, 리틀 엔디안), 방향(uint8, 0 증가 / 1 감소). 100 Hz.
%   사용: read_encoder_uart            -> COM4, 3초
%         read_encoder_uart("COM5", 5)
%         read_encoder_uart("selftest") -> 보드 없이 파서만 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다. 포트는 serialportlist로 확인한다.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
if nargin < 3, countsPerRev = []; end % 출력축 1회전당 카운트를 주면 RPM도 출력한다(FIT0450: 3840 = 32 × 120, 판매처 사양값으로 결정, 실측 평균 약 3883, 2026-11-16)
if string(port) == "selftest", selftest(); return; end

s = serialport(port, 115200);
flush(s);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
[cnt, dir] = parseFrames(b(:));

fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), numel(cnt), numel(cnt)/seconds);
if isempty(cnt), return; end
fprintf("카운트 최소 %d, 최대 %d / 방향 0: %d개, 1: %d개\n", min(cnt), max(cnt), sum(dir == 0), sum(dir == 1));
fprintf("순 카운트(처음→끝, 0~65535 순환 보정, 증가 +/감소 -): %d\n", netCounts(cnt));
rate = netCounts(cnt) / ((numel(cnt) - 1) * 0.01); % 프레임 간격 0.01 s(모델 샘플 시간)
fprintf("평균 카운트 속도 %.1f 카운트/s\n", rate);
if ~isempty(countsPerRev), fprintf("→ 출력축 %.1f RPM (회전당 %g 카운트 가정)\n", rate / countsPerRev * 60, countsPerRev); end
disp(table(cnt(1:min(10, end)), dir(1:min(10, end)), 'VariableNames', {'count', 'dir'}));
end

function [cnt, dir] = parseFrames(b)
% 헤더 170이 6바이트 간격으로 이어질 때만 프레임으로 인정한다(카운트 안의 170과 구분).
b = uint8(b(:)); % read는 "uint8"을 지정해도 double을 돌려주므로 여기서 변환한다
n = numel(b);
cnt = zeros(0, 1, 'uint32');
dir = zeros(0, 1, 'uint8');
i = 1;
while i + 5 <= n
    if b(i) == 170 && (i + 6 > n || b(i + 6) == 170)
        cnt(end + 1, 1) = typecast(b(i + 1:i + 4), 'uint32'); %#ok<AGROW>
        dir(end + 1, 1) = b(i + 5); %#ok<AGROW>
        i = i + 6;
    else
        i = i + 1;
    end
end
end

function n = netCounts(cnt)
% 16비트 카운터는 0~65535를 순환하므로 샘플 사이 차이를 -32768~32767로 접어서 더한다.
d = mod(diff(double(cnt)) + 32768, 65536) - 32768;
n = sum(d);
end

function selftest()
b = [7 7 7, 170 1 0 0 0 0, 170 2 0 0 0 1, 170 2 1 0 0 1]';
[cnt, dir] = parseFrames(b); % b는 double: 실제 read 반환 형식과 같게
assert(isequal(cnt, uint32([1; 2; 258])) && isequal(dir, uint8([0; 1; 1])), "파서 시험 실패");
assert(netCounts(uint32([65534; 65535; 1])) == 3 && netCounts(uint32([2; 0; 65535])) == -3, "순 카운트 시험 실패"); % 순환 경계
disp("read_encoder_uart selftest OK");
end
