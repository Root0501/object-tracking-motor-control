# 최상위 모델 설계 (`otmc_top`) — 하드웨어 블록과 알고리즘 모델을 잇는 모델

작성 2026-11-25. 이 모델은 **보드에 올리는 모델**이다. 알고리즘 모델(`otmc_ctrl`, `BtParser`, `RpmMeas`)은 PC 시뮬레이션에서 시험을 마쳤고, 최상위 모델이 그 사이를 하드웨어 블록(UART, 엔코더, PWM, GPIO)으로 잇는다. 모두 **제안**이고 근호 님이 직접 만든다(Claude는 안내와 검증 스크립트).

## 1. 범위 (1차)

| 포함 | 제외(나중) |
| --- | --- |
| 폰 BT 수신(USART6) → `BtParser` → `otmc_ctrl` | CAN 수신과 파서(`vref`, `control_state`, `hb_ok`는 **상수**로 둠) |
| 엔코더 2개(TIM3, TIM2) → `RpmMeas` → `otmc_ctrl` | OLED, HC-05 `STATE` 핀(PB1) |
| `duty` → PWM 2채널, 방향 핀 4개, `STBY` | 4모터 따로 구동(좌우 2채널로 확정) |
| 디버그 UART(USART2)로 값 몇 개를 PC로 | |

CAN을 뺀 이유: CAN 수신 파서와 하트비트 판정이 아직 없고, BT 경로와 모터 경로를 먼저 보드에서 확인하는 것이 단계상 맞다(roadmap의 모터 한 개 → 좌우 → 4개 순서와 같다).

## 2. 구조

```
UART Read(USART6) ─ rx_data, rx_len ─► BtParser ─ bt_cmd, bt_fault, reset_cmd ─┐
                                                                                 ├─► otmc_ctrl ─ duty ─► PWM Output(TIM1 CH1~CH4, 2026-11-27)
Encoder_FL(TIM3) ─ cnt_fl ─┐                                                     │              ─ pwm_enable ─► STBY(PB0)
Encoder_RR(TIM2) ─ cnt_rr ─┴─► RpmMeas ─ rpm_meas, rpm_min ──────────────────────┘              ─ target_rpm, stop_cmd ─► (로그)
상수: vref, control_state, hb_ok, init_done ───────────────────────────────────────┘    방향 핀 상수 ─► PB5, PB10, PA12, PA4
```

## 3. 연결표

| 보내는 곳 | 받는 곳 | 형 | 비고 |
| --- | --- | --- | --- |
| `UART/USART Read`(USART6) `data` | `BtParser` `rx_data` | `uint8` 32칸 | 블록의 출력 모양(32×1 또는 32)과 형을 **컴파일해서 확인**(TODO) |
| `UART/USART Read` `length` | `BtParser` `rx_len` | `uint32` | 출력 형 확인(TODO) |
| `BtParser` `bt_cmd`, `bt_fault`, `reset_cmd` | `otmc_ctrl` 입력 1, 6, 7 | double, boolean, boolean | [check_bt_loop.m](../scripts/check_bt_loop.m)와 같은 연결 |
| `Encoder_FL` 카운트 | `RpmMeas` `cnt_fl` | `uint32` | 블록 출력 형을 확인하고 필요하면 `Data Type Conversion`(`uint32`, Saturate 끔) |
| `Encoder_RR` 카운트 | `RpmMeas` `cnt_rr` | `uint32` | 같음. TIM2는 32비트 |
| `RpmMeas` `rpm_meas`, `rpm_min` | `otmc_ctrl` 입력 8, 9 | double | |
| 상수 `vref` = 0, `control_state` = 0 | `otmc_ctrl` 입력 2, 3 | `uint8` | 0 = 상한 없음(인식한 적 없음) |
| 상수 `hb_ok` = 1, `init_done` = 1 | `otmc_ctrl` 입력 4, 5 | boolean | 차트가 `Init`에서 안 나오면 `init_done`을 0 → 1로 바꿔 본다(TODO) |
| `otmc_ctrl` `duty` | `PWM Output` 입력 1(왼쪽)과 2(오른쪽) | double 0~100 | 지금은 같은 값을 두 채널에 준다 |
| `otmc_ctrl` `pwm_enable` | `Digital Port Write`(PB0 = STBY) | boolean 또는 `uint8` | `STBY` Low = 대기(출력 꺼짐). 스톨 차단을 `STBY`로 할지는 미정이므로 **제안** |
| 상수 | `Digital Port Write`(PB5, PB10, PA12, PA4) | | 전진 레벨은 시험 중 확인. 시작값은 B7 시험의 `IN1` = 1, `IN2` = 0. 거울 배치라 한쪽이 반대일 수 있음 |

핀과 포트는 [pin-assignment](pin-assignment.md)와 배선 지도([png](images/nucleo-wiring-map.png)), `Digital Port Write`의 `Port name`과 `Pin number` 설정은 [설정 노트 2-13](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)을 따른다.

## 4. 만드는 순서 (근호 님)

1. **복사로 시작:** `models/experiments/nucleo_motor_test.slx`를 `models/otmc_top.slx`로 **다른 이름으로 저장**한다. 이 모델에 이미 PWM Output(TIM1), Encoder 블록 2개(TIM3, TIM2), Digital Port Write 5개, UART Write(USART2), 고정 스텝 0.01 s, 하드웨어 보드 설정이 있다(2026-11-25 블록 목록으로 확인). 모델 설정과 `.ioc` 연결이 그대로 따라오는 것이 새로 만드는 것보다 쉽다.
2. **시험 입력 블록 정리:** 이 모델의 `Constant`(듀티 계단 등)와 시험용 `Byte Pack`은 쓰지 않을 것을 지운다. 지우기 전에 어느 블록이 어느 포트에 연결됐는지 메모한다.
3. **알고리즘 모델 넣기:** `Model` 블록 세 개(`otmc_ctrl`, `bt_parser`, `rpm_meas`)나 서브시스템을 넣는다. 시뮬레이션 시험 스크립트가 `Model` 블록(`otmc_ctrl`)과 서브시스템 복사(`BtParser`, `RpmMeas`)를 섞어 썼으니, 어느 쪽이든 입력 포트 이름과 형이 같으면 된다.
4. **연결표(3절) 순서대로 선을 잇는다.** 한 번에 하나씩 이어 **컴파일(Ctrl+D)** 하고, 형 불일치 오류가 나면 그 줄만 고친다.
5. **시뮬레이션 상태로 확인:** 하드웨어 블록은 PC에서 돌지 않으므로 컴파일만 확인한다. 시나리오 시험은 이미 `check_bt_loop.m`이 한다.
6. **보드에 올리기(모터는 아직 연결하지 않은 상태):** 폰에서 `$075D76`을 보내면 `target_rpm`이 올라가는 것을 UART 로그(USART2)로 본다. 엔코더가 안 돌면 스톨 감지가 0.5 s 뒤 PWM을 끄는 것이 **정상 동작**이다(듀티는 높은데 속도가 0).
7. **모터 1개 연결(전원 체인 A1~A5 후):** 방향·STBY·듀티와 엔코더 부호를 시험한다([hardware-build-plan](hardware-build-plan.md) 단계 A).

## 5. 시험·기록

- 컴파일 통과, 보드 올리기, 폰으로 `$075D76`을 보내 로그가 변하는 것까지 확인하면 [test-summary](test-summary.md)의 보드 표(B8)와 포트폴리오 항목으로 남긴다(실패 화면 포함).
- 확인 전 값은 `TODO`로 둔다: `UART Read`의 출력 형과 모양, `Encoder` 블록의 카운트 형, `init_done` 필요 여부, 스톨 차단을 `STBY`로 할지 PWM 듀티 0으로 할지.

## 6. 나중에 더하는 것

- CAN 수신 → `vref`, `control_state`, `hb_ok`(상수 대체). [teammate-can-interface](teammate-can-interface.md)
- OLED 표시(상한 변화 등), HC-05 `STATE`(PB1)로 `bt_fault`에 연결 상태 반영
- 좌우 따로 듀티(두 바퀴 속도 차 보정), 모터 구성(FIT0450과 일반 DC 혼합)에 따른 재식별

## 7. 블록 이름 (2026-11-25 제안)

영문, 공백 없음, 밑줄(생성 코드의 변수 이름이 된다). `Digital Port Write`는 **설정(Port name, Pin number)을 보고** 이름을 붙인다(기본 이름의 번호가 핀과 맞는다는 보장이 없다).

| 새 이름 | 핀 | Port name / Pin number | 연결 대상 |
| --- | --- | --- | --- |
| `DO_L_IN1` | PB5 (D4) | `GPIOB` / `[5]` | TB6612 #1(왼쪽) `AIN1`+`BIN1` |
| `DO_L_IN2` | PB10 (D6) | `GPIOB` / `[10]` | #1 `AIN2`+`BIN2` |
| `DO_R_IN1` | PA12 (Morpho CN10-12, 2026-11-27에 PA10에서 이동) | `GPIOA` / `[12]` | TB6612 #2(오른쪽) `AIN1`+`BIN1` |
| `DO_R_IN2` | PA4 (A2) | `GPIOA` / `[4]` | #2 `AIN2`+`BIN2` |
| `DO_STBY` | PB0 (A3) | `GPIOB` / `[0]` | #1과 #2의 `STBY` |
| `PWM_LR` | TIM1 CH1(PA8), CH2(PA9), CH3(PA10), CH4(PA11) | `PWM Output` | 입력은 **채널 순서**: 1 = FL, 2 = RR, 3 = RL, 4 = FR. 처음에는 입력 1, 3 = 왼쪽 듀티, 입력 2, 4 = 오른쪽 듀티(같은 신호, 비율 곱은 측정 후) |
| `Encoder_FL`, `Encoder_RR` | TIM3, TIM2 | 그대로 | |
| `UART2_Log` | USART2 | `UART//USART Write` | 디버그 로그 |
| `ctrl` | | `Model` 블록(`otmc_ctrl`) | `BtParser`, `RpmMeas`는 서브시스템 이름 그대로 |

## 8. 진행 기록과 로그 프레임 (2026-11-25)

**진행:** 1단계(복사 저장), 2단계(알고리즘 블록 3개와 연결), 3단계(상수, 출력 연결), 4단계(엔코더 → `RpmMeas`, `USART6 Read` → `BtParser`)까지 만들고 컴파일 통과(근호 님). 화면으로 확인한 것: `Encoder_FL`, `Encoder_RR`의 `Count`는 모두 `uint32`, `Dir`은 `boolean`, `USART6 Read`는 USART6, `uint8`, Data length 32, 블로킹 끔, Output read length 켬, Sample time 0.01, `Length` 출력은 `double`. 방향 상수는 `L_IN1` = 1, `L_IN2` = 0, `R_IN1` = 1, `R_IN2` = 0(시작값, 모터 시험에서 확정). 맨 아래 `Digital Port Write`는 GPIOA[5](LD2)로 엔코더 `Dir` 표시용이라 지워도 된다.

**로그 프레임(제안, USART2, 115200 baud, 100 Hz, 19바이트, 리틀 엔디안):**

| 바이트 | 내용 | 형 | 만드는 법 |
| --- | --- | --- | --- |
| 1 | 헤더 170 | `uint8` | 기존 `Constant1` |
| 2 | `bt_cmd` | `uint8` | `BtParser` 출력 → `Data Type Conversion`(`uint8`) |
| 3 | `bt_fault` | `uint8` | `boolean` → `uint8` |
| 4 | `pwm_enable` | `uint8` | `ctrl` 출력 3 → `uint8` |
| 5 | `stop_cmd` | `uint8` | `ctrl` 출력 4 → `uint8` |
| 6 | `duty` | `uint8` | `ctrl` 출력 1(0~100) → `uint8` |
| 7 | `rx_len` | `uint8` | `USART6 Read`의 `Length`(`double`) → `uint8`(그 스텝에 받은 바이트 수) |
| 8~9 | `target_rpm` × 10 | `int16` | `ctrl` 출력 2 → `Gain` 10 → `int16` |
| 10~11 | `rpm_meas` × 10 | `int16` | `RpmMeas` 출력 1 → `Gain` 10 → `int16` |
| 12~15 | `cnt_fl` | `uint32` | `Encoder_FL`의 `Count` 그대로 |
| 16~19 | `cnt_rr` | `uint32` | `Encoder_RR`의 `Count` 그대로 |

`Byte Pack` 블록은 마스크 파라미터 `datatypes`(입력 형 목록)로 입력 개수가 정해진다(2026-11-25 모델에서 확인: 지금 `{'uint8','uint32','uint8','uint32','uint8'}`). 새 목록은 `{'uint8','uint8','uint8','uint8','uint8','uint8','uint8','int16','int16','uint32','uint32'}`(입력 11개). 기존 `Data Type Conversion`(방향 `uint8` 2개)은 쓰지 않는다. PC에서는 [scripts/read_top_log.m](../scripts/read_top_log.m)로 읽는다(`read_top_log("selftest")`로 파서 시험, 2026-11-25 통과).

**보드 올리기 전 안전 확인:** 모터 전원(`VM`)은 연결하지 않는다. 방향·`STBY` 핀은 로직 신호만 나온다.

**첫 보드 시험(2026-11-26, 통과, [포트폴리오 18](../portfolio/18-otmc-top-board-test.md)):** `Model` 블록으로 넣은 `ctrl`은 `Hardware board`/`Production hardware`/`Coder Target` 불일치로 빌드가 안 되어 **서브시스템 복사본으로 교체**했다. 폰 줄 끝은 `LF`만, 매크로는 `Send` + `Repeat Infinite` + `Delay 50 ms`. 남은 것: `R`로 래치 해제, 모터 연결 후 방향·엔코더 부호, 차트 상태 번호를 로그에 추가하는 방안.
