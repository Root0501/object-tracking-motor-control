function tx = oled_text_fcn(vref, control_state, hb_ok, bt_fault)
% OLED(SSD1306 128x64)에 상한, 직전 상한, CAN, BT 상태를 4줄로 보여 준다. 샘플 시간 0.01 s.
% 한 스텝에 I2C 쓰기 한 번(13바이트)만 해서 10 ms 제어 주기를 깨지 않는다. 128스텝(1.28 s)마다 화면 전체를 다시 쓴다.
% tx -> I2C Controller Write (주소 60, register access 끔). tx(1)은 제어 바이트(0 = 명령, 64 = 화면 데이터).
%#codegen
persistent k cap prev
if isempty(k)
    k = uint8(0);
    cap = uint8(0);
    prev = uint8(0);
end

% 상한 보관 규칙은 TargetCalc와 같다: 수신 중이고 유효할 때만 바꾼다
if hb_ok && (control_state == uint8(1)) && (vref ~= cap)
    prev = cap;
    cap = vref;
end

tx = zeros(13, 1, 'uint8');
tx(2:13) = uint8(227);                    % 0xE3: 아무 일도 안 하는 명령(남는 칸 채우기)
if k == uint8(0)
    % 승압 켜기, 가로 주소 모드, 좌우·상하 방향, RAM 내용 표시, 화면 켜기
    tx(2:9) = uint8([141 20 32 0 161 200 164 175]);
elseif k == uint8(1)
    tx(2:7) = uint8([33 120 127 34 0 7]); % 글자가 안 닿는 오른쪽 8열 선택
elseif k < uint8(8)
    tx(1) = uint8(64);
    tx(2:13) = uint8(0);                  % 그 8열 지우기
else
    n = k - uint8(8);                     % 0..119 : 글자 40칸 x 3번
    idx = idivide(n, uint8(3));
    part = n - idx * uint8(3);
    row = idivide(idx, uint8(10));
    col = idx - row * uint8(10);
    if part == uint8(0)                   % 이 글자 자리(12열 x 2페이지) 선택
        x = col * uint8(12);
        tx(2:7) = [uint8(33); x; x + uint8(11); uint8(34); row * uint8(2); row * uint8(2) + uint8(1)];
    else                                  % part 1 = 윗 8줄, 2 = 아랫 8줄
        tx(1) = uint8(64);
        msg = screenText(cap, prev, hb_ok, bt_fault);
        g = glyph(msg(idx + uint8(1)));
        tx(2:13) = uint8(0);
        for i = 1:5
            tall = uint16(0);             % 5x7 글자를 세로 2배로
            for b = uint8(0):uint8(6)
                if bitand(g(i), bitshift(uint8(1), b)) ~= uint8(0)
                    tall = bitor(tall, bitshift(uint16(3), 2 * b));
                end
            end
            if part == uint8(1)
                v = uint8(bitand(tall, uint16(255)));
            else
                v = uint8(bitshift(tall, -8));
            end
            tx(2 * i) = v;                % 가로 2배
            tx(2 * i + 1) = v;
        end
    end
end

k = k + uint8(1);
if k >= uint8(128)
    k = uint8(0);
end
end

function msg = screenText(cap, prev, hb_ok, bt_fault)
% 4줄 x 10칸
msg = uint8('LIMIT     PREV      CAN       BT        ');
msg(8:10) = number(cap);
msg(18:20) = number(prev);
msg(28:29) = state(hb_ok);
msg(38:39) = state(~bt_fault);
end

function s = number(v)
if v == uint8(0)
    s = uint8(' --');
else
    h = idivide(v, uint8(100));
    t = idivide(v - h * uint8(100), uint8(10));
    s = uint8([32, 48 + t, 48 + v - h * uint8(100) - t * uint8(10)]);
    if h > uint8(0)
        s(1) = uint8(48) + h;
    end
end
end

function s = state(ok)
if ok
    s = uint8('OK');
else
    s = uint8('--');
end
end

function g = glyph(c)
% 5x7 글꼴(열 단위, 아래 비트가 아래쪽). 화면에 쓰는 글자만 있다.
chars = uint8(' -0123456789ABCEIKLMNOPRTV');
font = uint8([0 0 0 0 0;     8 8 8 8 8; ...
    62 81 73 69 62;   0 66 127 64 0;   66 97 81 73 70;  33 65 69 75 49;  24 20 18 127 16; ...
    39 69 69 69 57;   60 74 73 73 48;  1 113 9 5 3;     54 73 73 73 54;  6 73 73 41 30; ...
    126 17 17 17 126; 127 73 73 73 54; 62 65 65 65 34;  127 73 73 73 65; 0 65 127 65 0; ...
    127 8 20 34 65;   127 64 64 64 64; 127 2 12 2 127;  127 4 8 16 127;  62 65 65 65 62; ...
    127 9 9 9 6;      127 9 25 41 70;  1 1 127 1 1;     31 32 64 32 31]);
g = zeros(1, 5, 'uint8');
for i = 1:numel(chars)
    if chars(i) == c
        g = font(i, :);
    end
end
end
