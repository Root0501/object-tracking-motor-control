function [bt_cmd, bt_fault, reset_cmd] = bt_parser_fcn(rx_data, rx_len)
%BT_PARSER_FCN  폰 명령 프레임($075D76\n 형식)을 받아 속도 지령, 끊김, 오류 해제로 바꾼다.
%
%  Simulink의 MATLAB Function 블록(서브시스템 BtParser 안)에 이 파일 내용을 그대로 붙여 넣어 쓴다.
%  블록 편집기에서는 첫 줄의 함수 이름(bt_parser_fcn)을 fcn으로 바꿔도 되고 그대로 둬도 된다.
%  일반 함수로도 부를 수 있다(시험용). 상태를 지우려면 `clear bt_parser_fcn`.
%
%  호출 주기: 0.01 s(100 Hz)마다 한 번. 설계: docs/bt-parser-design.md, 프레임 사양: docs/bt-command-spec.md
%
%  ---- 입력 ----
%   rx_data : uint8 벡터(32칸). 이번 스텝에 UART로 받은 바이트. 앞쪽 rx_len개만 의미가 있다.
%   rx_len  : 이번 스텝에 받은 바이트 수(0이면 아무것도 안 온 것).
%  ---- 출력 ----
%   bt_cmd    : 속도 지령(0~120, double). 마지막으로 받은 유효 지령을 유지한다.
%   bt_fault  : 블루투스 끊김(boolean). 유효 프레임이 30스텝(0.3 s) 동안 없으면 1.
%   reset_cmd : 오류 해제(boolean). R 프레임을 받으면 5스텝(0.05 s) 동안 1.
%
%  ---- 프레임(8바이트 고정) ----
%   위치:  1    2 3 4     5     6 7        8
%   내용:  '$'  속도3자리  명령  체크섬2자리  '\n'
%   예:    $ 0 7 5 D 7 6 \n   (속도 75, 주행, 체크섬 0x76)
%   - 명령: D(주행), S(정지), R(오류 해제)
%   - 체크섬: 2~5번째 바이트를 XOR한 값을 16진수 대문자 두 글자로 쓴 것
%   - '$'가 나오면 언제나 새 프레임의 시작으로 본다(중간에 나와도 다시 맞춘다)

%% ---- 기억하는 변수(스텝이 끝나도 값이 남는다) ----
%  buf    : 지금 받는 중인 프레임 바이트를 모아 두는 8칸
%  idx    : buf를 몇 칸 채웠나(0이면 프레임을 받는 중이 아님)
%  age    : 마지막 유효 프레임 뒤 지난 스텝 수(30에서 멈춤)
%  spd    : 마지막으로 받은 유효 속도 지령
%  latched: S(정지)로 잠긴 상태인가. 잠기면 속도 1 이하의 D가 와야 풀린다
%  rt     : reset_cmd를 몇 스텝 더 켜 둘지 남은 횟수
persistent buf idx age spd latched rt

%% ---- 상수(글자는 ASCII 코드) ----
FRAME_LEN   = 8;     % 프레임 길이(바이트)
CH_SOF      = 36;    % '$' 프레임 시작
CH_LF       = 10;    % '\n' 프레임 끝
CH_D        = 68;    % 'D' 주행
CH_S        = 83;    % 'S' 정지
CH_R        = 82;    % 'R' 오류 해제
SPD_MAX     = 120;   % 속도 상한(고정 척도 0~120)
AGE_MAX     = 30;    % 끊김 판정 스텝 수(30 x 0.01 s = 0.3 s)
RESET_STEPS = 5;     % reset_cmd를 켜 둘 스텝 수(0.05 s)
MAX_BYTES   = 32;    % 한 스텝에 처리할 최대 바이트 수(rx_data 크기)

%% ---- 첫 실행에서만 초기화 ----
% persistent 변수는 처음에는 비어 있다. 그때만 참이므로 이 블록은 한 번만 실행된다.
if isempty(buf)
    buf     = zeros(FRAME_LEN, 1, 'uint8');
    idx     = 0;
    age     = AGE_MAX;   % 시작 직후는 "끊김"으로 본다(프레임을 받으면 풀린다)
    spd     = 0;
    latched = false;
    rt      = 0;
end

%% ---- 이번 스텝에 받은 바이트를 하나씩 처리 ----
got = false;                                    % 이번 스텝에 유효 프레임이 있었나(지역 변수, 매 스텝 새로 시작)
n   = min(min(double(rx_len), MAX_BYTES), numel(rx_data));   % 처리할 개수(범위를 넘지 않게 제한)

for i = 1:n                                     % n이 0이면 한 번도 안 돈다
    b = rx_data(i);                             % i번째 바이트(번호는 1부터)

    if b == CH_SOF
        % (a) '$': 새 프레임의 시작. 받던 중이었어도 버리고 다시 시작한다.
        buf(1) = b;
        idx    = 1;

    elseif idx >= 1
        % (b) 프레임을 받는 중: 다음 칸에 저장한다.
        idx      = idx + 1;
        buf(idx) = b;

        if idx >= FRAME_LEN
            % 8바이트가 모였다. 검사 결과와 상관없이 다음 프레임을 위해 비운다.
            idx = 0;

            % -- 검사 1: 속도 3자리가 숫자인가, 120 이하인가 --
            % uint8끼리 빼면 0 밑으로 내려갈 때 0으로 잘리므로(포화) 먼저 double로 바꾼다.
            d1 = double(buf(2)) - 48;           % '0'(48)을 빼서 글자를 숫자로
            d2 = double(buf(3)) - 48;
            d3 = double(buf(4)) - 48;
            s  = 100 * d1 + 10 * d2 + d3;       % 속도 값

            ok = (buf(8) == CH_LF) ...                          % 끝 글자가 '\n'
              && (d1 >= 0 && d1 <= 9) ...                       % 세 칸 모두 0~9
              && (d2 >= 0 && d2 <= 9) ...
              && (d3 >= 0 && d3 <= 9) ...
              && (s <= SPD_MAX);                                % 범위 초과 아님

            % -- 검사 2: 명령 글자가 D, S, R 중 하나인가 --
            c  = buf(5);
            ok = ok && (c == CH_D || c == CH_S || c == CH_R);

            % -- 검사 3: 체크섬(6~7번째, 16진수 두 글자)이 2~5번째 XOR과 같은가 --
            x = buf(2); for q = uint8(3):uint8(5), x = bitxor(x, buf(q)); end   % uint8 XOR
            h1 = hexv(buf(6));                  % 16진수 글자 -> 0~15(아니면 -1)
            h2 = hexv(buf(7));
            ok = ok && (h1 >= 0) && (h2 >= 0) && (16 * h1 + h2 == double(x));

            % -- 검사를 모두 통과한 프레임만 적용 --
            if ok
                got = true;                     % 이번 스텝에 유효 프레임이 있었다
                age = 0;                        % 감시 시간 초기화(끊김 해제)

                if c == CH_D
                    % 주행: 정지 잠금이 없으면 속도를 반영한다.
                    % 잠겨 있으면 속도 1 이하의 D가 올 때만 풀리고(재개), 그 외 D는 무시한다.
                    if ~latched
                        spd = s;
                    elseif s <= 1
                        latched = false;
                        spd     = s;
                    end
                elseif c == CH_S
                    % 정지: 지령 0 + 잠금(감속은 TargetCalc의 감속 제한이 한다). 속도 칸은 무시.
                    latched = true;
                    spd     = 0;
                else
                    % 오류 해제(R): reset_cmd를 5스텝 켠다. 속도 칸은 무시.
                    rt = RESET_STEPS;
                end
            end
            % ok가 거짓이면 아무것도 하지 않는다(버림). age를 0으로 만들지 않으므로
            % 불량 프레임만 계속 와도 끊김 감시는 풀리지 않는다.
        end
    end
    % (c) 그 밖의 바이트(프레임 밖의 잡음): 아무것도 하지 않고 버린다.
end

%% ---- 끊김 감시 갱신 ----
% 이번 스텝에 유효 프레임이 없었으면 경과를 1 늘린다(AGE_MAX를 넘지 않게).
if ~got
    age = min(age + 1, AGE_MAX);
end

%% ---- 출력 ----
bt_cmd    = double(spd);            % 마지막 유효 속도 지령(끊겨도 값은 유지, 후속 처리는 otmc_ctrl이 한다)
bt_fault  = (age >= AGE_MAX);       % 비교 결과(참/거짓)가 그대로 boolean 출력이 된다
reset_cmd = (rt > 0);               % 남은 횟수가 있으면 켠다(이번 스텝 값은 감소 전 기준)
rt        = max(rt - 1, 0);         % 다음 스텝을 위해 1 줄인다(0 밑으로는 안 내려감)
end

%% ---- 보조 함수: 16진수 글자 하나를 숫자로 ----
% 입력 c: 글자의 ASCII 코드(uint8). '0'~'9'는 0~9, 'A'~'F'는 10~15, 그 밖은 -1(16진수가 아님).
% 체크섬은 대문자만 허용한다(사양이 대문자로 고정).
function v = hexv(c)
v = -1;                             % 모든 경로에서 값이 들어가도록 기본값을 먼저 준다
if c >= 48 && c <= 57               % '0'~'9'
    v = double(c) - 48;
elseif c >= 65 && c <= 70           % 'A'~'F'
    v = double(c) - 55;             % 'A'(65)는 10
end
end
