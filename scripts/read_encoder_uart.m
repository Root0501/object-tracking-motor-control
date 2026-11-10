function read_encoder_uart(port, seconds)
% nucleo_encoder_uart_test가 USART2(ST-LINK 가상 COM)로 보내는 6바이트 프레임을 읽는다.
%   프레임: 헤더 170(uint8), 카운트(uint32, 리틀 엔디안), 방향(uint8, 0 증가 / 1 감소). 100 Hz.
%   사용: read_encoder_uart            -> COM4, 3초
%         read_encoder_uart("COM5", 5)
%         read_encoder_uart("selftest") -> 보드 없이 파서만 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다. 포트는 serialportlist로 확인한다.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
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

function selftest()
b = [7 7 7, 170 1 0 0 0 0, 170 2 0 0 0 1, 170 2 1 0 0 1]';
[cnt, dir] = parseFrames(b); % b는 double: 실제 read 반환 형식과 같게
assert(isequal(cnt, uint32([1; 2; 258])) && isequal(dir, uint8([0; 1; 1])), "파서 시험 실패");
disp("read_encoder_uart selftest OK");
end
