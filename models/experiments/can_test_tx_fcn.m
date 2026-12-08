function [data, send] = can_test_tx_fcn()
% 보드 루프백 시험용 송신기: 팀원 프레임(0x100, 4바이트)을 흉내 낸다. 샘플 시간 0.01 s.
% 10 s 주기: 30 -> 60 -> 90 -> 120 을 2 s씩 10 Hz로 보내고, 마지막 2 s는 보내지 않는다(두절).
% data 는 CAN Write의 8바이트 입력(앞 4바이트만 전송), send 가 참인 스텝에만 CAN Write를 실행한다.
%#codegen
persistent k alive
if isempty(k)
    k = uint16(0);
    alive = uint8(0);
end

limits = uint8([30 60 90 120]);
phase = min(idivide(k, uint16(200)), uint16(3));    % 0..3
send = (k < uint16(800)) && (mod(k, uint16(10)) == uint16(0));

data = zeros(8, 1, 'uint8');
data(1) = limits(phase + uint16(1));
data(2) = uint8(1);
data(3) = alive;
data(4) = uint8(1);

if send
    if alive == uint8(255)      % uint8은 255에서 멈추므로 직접 0으로 돌린다
        alive = uint8(0);
    else
        alive = alive + uint8(1);
    end
end
k = mod(k + uint16(1), uint16(1000));
end
