function [vref, control_state, hb_ok, lost_cnt] = can_parser_fcn(rx_data, rx_len, rx_id, rx_status)
% 표지판 CAN 프레임(0x100, 4바이트) -> otmc_ctrl 입력. 규칙: docs/can-parser-design.md
% CanParser 서브시스템의 MATLAB Function 블록에 그대로 붙여 넣는 참고 코드. 샘플 시간 0.01 s.
%#codegen
persistent limit age prevAlive lost
if isempty(limit)
    limit = uint8(0);
    age = uint8(50);        % 처음에는 끊긴 상태
    prevAlive = uint8(0);
    lost = uint16(0);
end

% rx_status ~= 0 이면 rx_data, rx_len, rx_id 는 낡은 값이므로 쓰지 않는다
if (rx_status == uint8(0)) && (rx_id == uint32(256)) && (rx_len == uint8(4))
    alive = rx_data(3);
    if (age < uint8(50)) && (alive ~= prevAlive)
        % uint8 끼리 빼면 음수가 0이 되므로 double 로 계산한다
        gap = mod(double(alive) - double(prevAlive) - 1, 256);
        lost = lost + uint16(gap);
    end
    limit = rx_data(1);
    prevAlive = alive;
    age = uint8(0);
elseif age < uint8(50)
    age = age + uint8(1);
else
    % 이미 끊김으로 판단한 상태
end

vref = limit;
control_state = uint8((limit == uint8(30)) || (limit == uint8(60)) || (limit == uint8(90)) || (limit == uint8(120)));
hb_ok = age < uint8(50);    % 마지막 프레임 뒤 0.5 s
lost_cnt = lost;
end
