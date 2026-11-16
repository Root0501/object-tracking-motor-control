function read_can_uart(port, seconds)
% nucleo_can_test가 USART2(ST-LINK 가상 COM)로 보내는 24바이트 프레임을 읽는다(CAN 루프백 시험).
%   프레임(100 Hz, 리틀 엔디안): 헤더 170, CAN Read 데이터 8바이트, 길이(uint8), 식별자(uint32),
%   수신 FIFO 채움(uint32), 수신 상태(uint8, 0 = 수신함 / 1 = 수신 없음), 송신 빈 메일박스(uint32), 송신 상태(uint8, 0 = 성공).
%   상태가 1이면 데이터·길이·식별자는 이전 값이 남은 것이라 수신으로 보면 안 된다.
%   사용: read_can_uart            -> COM4, 3초
%         read_can_uart("COM5", 5)
%         read_can_uart("selftest") -> 보드 없이 파서만 시험
% 보드 연결 후 다른 시리얼 프로그램은 닫아 둔다. 포트는 serialportlist로 확인한다.
if nargin < 1, port = "COM4"; end
if nargin < 2, seconds = 3; end
if string(port) == "selftest", selftest(); return; end

s = serialport(port, 115200);
flush(s);
pause(seconds);
b = read(s, s.NumBytesAvailable, "uint8");
clear s
f = parseFrames(b(:));

n = numel(f.rxStatus);
fprintf("받은 바이트 %d, 프레임 %d (%.1f개/초, 기대값 약 100)\n", numel(b), n, n / seconds);
if n == 0, return; end
fprintf("수신 상태: 0(수신함) %d개, 1(수신 없음) %d개\n", sum(f.rxStatus == 0), sum(f.rxStatus == 1));
fprintf("송신 상태: 0(성공) %d개, 그 밖 %d개 / 송신 빈 메일박스 값: %s\n", sum(f.txStatus == 0), sum(f.txStatus ~= 0), mat2str(unique(f.txFifo')));
fprintf("수신 FIFO 채움 값: %s / 길이 값: %s / 식별자 값: %s\n", mat2str(unique(f.rxFifo')), mat2str(unique(f.len')), mat2str(unique(f.id')));
ok = f.rxStatus == 0;
if any(ok)
    step = mod(diff(double(f.data(ok, 1))), 256);
    fprintf("수신한 프레임의 첫 바이트 증가량: 1 %d개, 그 밖 %d개\n", sum(step == 1), sum(step ~= 1));
end
k = 1:min(8, n);
disp(table(f.data(k, 1), f.len(k), f.id(k), f.rxStatus(k), f.rxFifo(k), f.txStatus(k), f.txFifo(k), ...
    'VariableNames', {'data1', 'len', 'id', 'rxSt', 'rxFifo', 'txSt', 'txFifo'}));
end

function f = parseFrames(b)
% 헤더 170이 24바이트 간격으로 이어질 때만 프레임으로 인정한다(데이터 안의 170과 구분).
L = 24;
b = uint8(b(:)); % read는 "uint8"을 지정해도 double을 돌려주므로 여기서 변환한다
n = numel(b);
f = struct('data', zeros(0, 8, 'uint8'), 'len', zeros(0, 1, 'uint8'), 'id', zeros(0, 1, 'uint32'), ...
    'rxFifo', zeros(0, 1, 'uint32'), 'rxStatus', zeros(0, 1, 'uint8'), ...
    'txFifo', zeros(0, 1, 'uint32'), 'txStatus', zeros(0, 1, 'uint8'));
i = 1;
while i + L - 1 <= n
    if b(i) == 170 && (i + L > n || b(i + L) == 170)
        f.data(end + 1, :) = b(i + 1:i + 8)'; %#ok<AGROW>
        f.len(end + 1, 1) = b(i + 9); %#ok<AGROW>
        f.id(end + 1, 1) = typecast(b(i + 10:i + 13), 'uint32'); %#ok<AGROW>
        f.rxFifo(end + 1, 1) = typecast(b(i + 14:i + 17), 'uint32'); %#ok<AGROW>
        f.rxStatus(end + 1, 1) = b(i + 18); %#ok<AGROW>
        f.txFifo(end + 1, 1) = typecast(b(i + 19:i + 22), 'uint32'); %#ok<AGROW>
        f.txStatus(end + 1, 1) = b(i + 23); %#ok<AGROW>
        i = i + L;
    else
        i = i + 1;
    end
end
end

function selftest()
fr = @(c) [170, c 0 0 0 0 0 0 0, 8, 100 0 0 0, 1 0 0 0, 0, 3 0 0 0, 0];
b = [7 7 7, fr(5), fr(6)]'; % 앞의 쓰레기 바이트 3개, double: 실제 read 반환 형식과 같게
f = parseFrames(b);
assert(isequal(f.data(:, 1), uint8([5; 6])) && all(f.len == 8) && all(f.id == 100) && all(f.rxFifo == 1) ...
    && all(f.rxStatus == 0) && all(f.txFifo == 3) && all(f.txStatus == 0), "파서 시험 실패");
disp("read_can_uart selftest OK");
end
