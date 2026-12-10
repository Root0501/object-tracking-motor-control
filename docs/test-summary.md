# 시험 정리 (한눈에 보는 목록)

마지막 갱신: 2026-12-10. 요구사항별로 보려면 [추적표](requirements-traceability.md). 지금까지 한 시험이 **무엇을 확인하려던 것이고, 어떻게 했고, 무엇이 확인됐고, 무엇이 확인되지 않았는지**를 한 곳에 모은 문서다. 세부 화면·문제 해결 과정은 `portfolio/`의 각 항목에 있고, 여기서는 링크만 건다. 값은 기록에서 확인된 것만 적었고, 모르는 값은 `TODO`로 남겼다.

**갱신 규칙:** 시험을 새로 하거나 결과를 받으면 아래 알맞은 표에 한 줄을 추가·수정하고, 4장 "아직 하지 않은 시험"에서 해당 항목을 옮긴다(CLAUDE.md 작업 원칙).

## 0. 시험 단계(수준) 구분

같은 "통과"라도 무엇을 보증하는지가 다르다. 표의 "수준" 열이 이것이다.

| 수준 | 뜻 | 보증하는 것 | 보증하지 않는 것 |
| --- | --- | --- | --- |
| **시뮬(가상 모터)** | PC에서 시나리오를 돌려 단언(assert)으로 확인. 모터는 1차 지연 모델(K = 1.6, τ = 0.2, **임시값**) | 알고리즘 논리가 설계대로 동작 | 실제 모터·관성·엔코더 잡음, 임시값의 타당성 |
| **보드(무부하)** | Nucleo-F446RE에 올려 책상에서 확인. 모터 없이 손으로 돌리거나 점퍼, 멀티미터 사용 | 블록·CubeMX 설정이 보드에서 빌드·동작, 핀 배정 | 모터 구동, 부하, 전원 노이즈 |
| **측정** | 부품·전원·모터를 멀티미터·영상으로 잰 값 | 전압, 속도, 카운트 등 실제 값 | 폐루프 제어 동작 |
| **실주행** | 바닥에서 차체를 제어기로 구동 | 부하가 걸린 상태의 실제 움직임(3-1절) | 로그가 없으면 내부 값(RPM, 듀티), 장시간, 다른 바닥 |

## 1. PC 시뮬레이션 시험 (알고리즘)

| # | 시험 | 확인하려던 것 | 방법 | 결과 | 한계 | 수준 | 근거 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 모터 속도 루프 | PID로 목표 속도를 따라가는지, 포화 시 안티와인드업이 필요한지 | `motor_pid.slx`, 목표 200(모터 최대보다 큼)과 200 → 100 하강. 안티와인드업 없음/역계산(Kb=1)/고정 3방식 비교 | 목표 200: 약 2.7 s에 160 RPM에서 멈춤, 오버슈트 없음. 하강 시 **없음**은 약 0.6 s 지연 후 느리게 감소, **역계산**은 약 120까지 급강하 후 느림, **고정**은 즉시 하강(약 96까지 언더슈트 약 4 %, 105 이내 진입 약 0.4 s) → 고정(clamping) 채택 | 가상 모터 | 시뮬 | [01](../portfolio/01-motor-speed-loop.md) |
| S2 | PID 이득 튜닝 | P, I 조합별 응답으로 이득 정하기 | P {1, 2, 5, 10} × I {0, 1, 5, 10, 20} 격자 20회 | I = 0이면 목표에 못 닿고 정상값이 이론 `100·KP/(1+KP)`와 일치(P = 1: 61.5 이론, 61 관찰 / 2: 76.2, 76 / 5: 88.9, 88 / 10: 94.1, 94). **P = 5, I = 20 채택**(약 2 s, 오버슈트 없음) | 가상 모터 기준 이득, 실물에서 재튜닝 필요 | 시뮬 | [02](../portfolio/02-pid-gain-tuning.md) |
| S3 | 감속 제한 | 최고 속도에서 2 s 안에 정지시키는 기울기가 맞는지 | `Rate Limiter` 80 RPM/s(= 60 척도/s), 160 → 0, SDI 커서로 시각 측정 | 감속 시작 후 5 % 이하(8 RPM) **1.96 s**, 1 RPM 이하 **2.43 s** | 실물 관성 미측정 | 시뮬 | [04](../portfolio/04-decel-rate-limiter.md) |
| S4 | mode_chart 초기 차트 | `Init → Run → Safe_Stop`, 스톨 복귀와 래치 | `check_mode_chart.m` 시나리오 5가지(단언) | 스톨 시험으로 3번 복귀 후 4번째 래치 확인 | 이후 재설계로 대체됨 | 시뮬 | [03](../portfolio/03-stateflow-mode-chart.md), `scripts/check_mode_chart.m` |
| S5 | mode_chart 재설계 | `Drive`, `BT_Lost`(Hold → Decel → Recovering), `Safe_Stop`, `Fault_Latched` 전이 | `check_mode_chart_redesign.m` 시나리오 단언(기록상 5개 통과), 상태 전이 시각을 단언 | 전이 시각이 설계(2 s 감속, 복구 조건 등)와 일치 | 목표 계산과는 아직 분리된 시험 | 시뮬 | [05](../portfolio/05-mode-chart-redesign.md), `scripts/check_mode_chart_redesign.m` |
| S6 | TargetCalc | 목표 = min(폰 지령, Vref 상한), CAN 두절 시 상한 유지, 상한을 받은 적 없으면 상한 없음, Vref 범위 밖은 무시 | `check_target_calc.m` 30 s 시나리오, **시각별 17점** 단언 | 17점 통과 | 가상 입력 | 시뮬 | [06](../portfolio/06-target-calc.md), `scripts/check_target_calc.m` |
| S7 | otmc_ctrl 통합 | 차트 + TargetCalc + PID + PWM 차단이 합쳐서 동작, 스톨 중 `duty` = 0 | `check_otmc_ctrl.m` 30 s 시나리오(현재 14개 시각 점검 + `duty` 단언 + 오검출 없음) | 통과(`check_otmc_ctrl OK`): 지령 → 목표 120 → Vref 60으로 80 RPM, BT 끊김 Hold → Decel → 복귀, 스톨 시 `pwm_enable` = 0 | 가상 모터, 임시값 | 시뮬 | [07](../portfolio/07-otmc-ctrl-integration.md), `scripts/check_otmc_ctrl.m` |
| S8 | StallDetect | 듀티 높음 + 속도 0이 0.5 s 이어지면 스톨 감지, 정상 구간에서 오검출 없음 | 같은 시나리오에 바퀴 걸림(22~23 s) 추가 | 22.5 s 감지, 24.5 s 복귀, 0.2~22.4 s 오검출 없음 | **임계값(`DUTY_MIN` 30, `RPM_STALL` 5, `T_STALL` 0.5 s)은 임시.** 실물 기동 시험으로 확정 필요 | 시뮬 | [08](../portfolio/08-stall-detect.md) |
| S9 | RpmMeas | 엔코더 카운트 두 개에서 바퀴 RPM을 만들고, 카운터 순환(16비트, 32비트)을 안전하게 처리하는지 | `check_rpm_meas.m`: 스텝별 증가량으로 카운터를 만들어 20스텝 × 4출력을 기대값과 비교. 손 계산 시험점 ±64 → 100 RPM, ±102 → 159.375, +16 → 25, 3 → 4.6875, 한 바퀴만 정지(평균 50, min 0), 16비트 경계 3회·32비트 경계 2회 통과 | 1e-9 안에서 일치 | 입력이 모사값. 회전당 3840은 확정 사양(실측 약 3883과 1.1 % 차이, 재확인 대기) | 시뮬 | [16](../portfolio/16-rpm-meas.md), `scripts/check_rpm_meas.m` |
| S10 | otmc_ctrl + RpmMeas 폐루프 | 엔코더 양자화 잡음(카운트 1개 = 1.5625 RPM)이 있어도 PID와 스톨 감지가 정상인지, `StallDetect`가 `rpm_min`을 쓰는지 | `check_rpm_loop.m`: 가상 모터 → 엔코더 모사 → `RpmMeas` → `otmc_ctrl`. 14개 시점 + RR 엔코더만 멈춘 구간(28~29.5 s) + **음성 대조군**(`StallDetect`를 `rpm_meas`에 연결한 복사본은 실패해야 함) | 통과. 정상 상태 측정 오차 최대 1.12 RPM, 오검출 없음, RR만 멈추면 28.8 s에 `pwm_enable` = 0. 음성 대조군은 `pwm_enable` = 1로 실패(의도대로) | 엔코더 모사가 이상적(잡음·지연 없음, 두 바퀴 같은 속도). 엔코더 없는 두 바퀴(FR, RL)는 못 봄 | 시뮬 | [16](../portfolio/16-rpm-meas.md), `scripts/check_rpm_loop.m` |
| S11 | BtParser | 8바이트 프레임을 찾고, 깨진 프레임을 버리고, 0.3 s 끊김과 `S`/`R` 규칙을 지키는지 | `check_bt_parser.m`: 12 s(1200스텝) 시나리오(두 스텝에 나뉜 프레임, 바이트 하나씩, 한 스텝에 두 프레임, 잡음, 체크섬 틀림, 범위 초과, 명령 X, 길이 부족, 불량 프레임만 1 s, `S` 후 `D090`, `D001` 해제, `R`). 독립 기준 구현과 전 스텝 비교 + 지정 시점 32개 단언 | 통과(`check_bt_parser OK`, 2026-11-25). 1200스텝 모두 기준 구현과 일치. 처음 오류 3건(서브시스템 이름, `rx_data` 형, `bt_cmd` 형)은 모델 설정 문제로 수정 | 바이트 입력이 모사값(보드 UART 아님). 기준 구현이 같은 설계에서 나와 독립성이 제한적(그래서 지정 시점 단언 병행). `UART Read`의 길이 출력 형과 `rx_data` 모양은 보드에서 확인 필요 | 시뮬 | [17](../portfolio/17-bt-parser.md), `scripts/check_bt_parser.m` |
| S12 | BtParser + otmc_ctrl 폐루프 | 폰 명령 바이트 스트림만으로 끊김(Hold → Decel), 복구, `S` 정지 잠금과 `D001` 재개, `R` 오류 해제가 제어기에서 설계대로 보이는지, 데이터형이 그대로 이어지는지 | `check_bt_loop.m`: 30 s 시나리오(D090 → Vref 60 상한 → 프레임 중단 → 복구 → D000 → D090 → `S` → 잠금 중 D090 → D001 → D090 → `R`). BtParser 출력 1·2·3을 `otmc_ctrl` 입력 1·6·7에 연결, 가상 모터(rpm_meas = rpm_min = 참 RPM). 14개 시점 + 끊김·해제 시각 + `reset_cmd` 5스텝 단언 | 통과(`check_bt_loop OK`, 2026-11-25). 4.5 s 120 RPM, 7 s 80 RPM(상한), 13 s 80(Hold 중), 15 s 0, 16.5 s 0(복구했지만 지령 90이라 정지 유지), 20.5 s 80, 24 s 0(`S`), 25.5 s 0(잠금 중 D090 무시), 28.5 s 80(재개). 스톨 오검출 없음 | 가상 모터, 엔코더·`RpmMeas` 없이 참 RPM을 직접 되먹임, 바이트 입력은 모사. 스톨·`reset_cmd`가 래치를 푸는 동작은 이 시험에서 보지 않음 | 시뮬 | [17](../portfolio/17-bt-parser.md), `scripts/check_bt_loop.m` |
| S13 | 래치 해제(R) 뒤 재개 규칙(제안 B) | 스톨 4번 래치 → R(지령 90 유지) 뒤 지령 0이 될 때까지 재개하지 않는지 | `check_reset_resume.m`: 1 s 지령 90, 5 s 바퀴 걸림, 래치(약 13 s), 19 s 걸림 해제, 20 s R 펄스, 24 s 지령 0, 26 s 지령 90 | **B안 반영 전에는 실패, 반영 후 통과(2026-11-26).** 반영 전: 22 s에 `pwm_enable` 1, target 120(R 직후 이전 지령으로 출발). 반영 후(`Init → Drive` = `[init_done && bt_cmd_zero]`, `otmc_ctrl`과 `otmc_top`의 `ctrl`): 22 s `pwm_enable` 0, 24.5 s 지령 0에서 1, 28 s 120 RPM. 기존 시험 5개(`check_otmc_ctrl`, `check_rpm_loop`, `check_bt_loop`, `check_mode_chart_redesign`, `check_target_calc`)도 통과. 보드 재시험은 아직 | 가상 모터. R은 reset_cmd 펄스로 모사 | 시뮬 | `scripts/check_reset_resume.m`, [18](../portfolio/18-otmc-top-board-test.md) |
| S14 | CanParser | 표지판 CAN 프레임(0x100, 4바이트)에서 `vref`, `control_state`, `hb_ok`, 손실 수를 만들고, 받은 것이 없는 스텝의 낡은 값을 무시하는지 | `check_can_parser.m`: 6 s(600스텝), 낡은 값, 다른 ID(100), DLC 8, `byte1`=0, 속도 45, alive 건너뜀과 255→0, 두절, 송신 쪽 재시작. 기준 구현과 전 스텝 비교 + 지정 시점 20개 단언 | 통과(`check_can_parser OK`, 근호 실행, 2026-12-08) | 입력이 모사값. 기준 구현이 같은 설계에서 나옴. 코드 생성·보드·실제 버스는 아직 | 시뮬 | `scripts/check_can_parser.m`, [can-parser-design](can-parser-design.md) |
| S15 | OLED 글자 표시 코드 | 상한·직전 상한·CAN·BT 4줄이 맞게 그려지고, 두절·송신 쪽 재시작 때 상한 표시가 유지되는지 | `check_oled_text.m`: 보내는 바이트를 가상 SSD1306에 넣어 화면 생성(처음 RAM은 무작위) | 통과(2026-12-09). 그림으로도 글자 확인. `MATLAB Function` 블록에서 시뮬 실행 확인 | 가상 화면은 이 코드가 쓰는 명령만 흉내냄. 실제 화면 방향·보드 동작은 아직 | 시뮬 | `scripts/check_oled_text.m` |

## 2. 보드(Nucleo-F446RE) 시험, 무부하

| # | 시험 | 확인하려던 것 | 방법 | 결과 | 한계 | 근거 |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | 첫 구동, LED | Simulink 모델 → 코드 생성 → 다운로드가 되는지 | `nucleo_f446_test.slx`(Pulse Generator → Digital Port Write, LD2) | 빌드·다운로드·LD2 깜빡임 확인(주기 약 3.1 s, 영상 프레임으로 측정) | PWM·Encoder·CAN은 이 시점에 미확인 | [09](../portfolio/09-nucleo-f446re-bringup.md) |
| B2 | PWM 출력 | TIM1 PWM 블록이 보드에서 동작하는지, 20 kHz 듀티 | `nucleo_pwm_test.slx`, 멀티미터 | 듀티 25/50/75 %와 20.02 kHz 확인. CubeMX 설정 오류 3개를 거쳐 해결 | 모터 미연결, 무부하 | [10](../portfolio/10-pwm-output-tim1.md) |
| B3 | 엔코더(TIM3) + UART | Encoder 블록 빌드, B상 레벨에 따른 방향, 카운트·방향을 UART로 PC에 전송 | 점퍼 시험(PWM을 A상, B상 GND/3V3), `nucleo_encoder_uart_test.slx` + `read_encoder_uart.m`, 이후 실제 FIT0450 엔코더(3.3 V 구동)를 손/축으로 회전 | B 레벨에 따라 방향 변화, UART 3초 300프레임(100 Hz). 모터축 1회전 = **32카운트**(원판 10바퀴 ±320). 출력축 5바퀴 직접 시험 −19431, −19402(RR), +19415(FL) → 회전당 약 **3883**(3840 대비 +1.1 %). 전진 시 FL 증가, RR 감소 | 모터 구동 아님, 손 회전. 영상+UART로 얻은 4106(기어비 128 가설)은 직접 시험과 충돌해 취소 | [11](../portfolio/11-encoder-tim3-uart.md) |
| B4 | CAN 루프백 | CAN Write → CAN Read가 보드 안에서 동작하는지, 겉보기 성공 가려내기 | `nucleo_can_test.slx` + `read_can_uart.m`, 레지스터로 원인 확인 | 식별자 100, 길이 8, 3초 300프레임, 첫 바이트 증가가 빠짐없이 1. CANRX(PB8)를 High로 잡아야 했고(점퍼 → CubeMX 내부 풀업) | **트랜시버, 라즈베리파이 연결, 500 kbps 일치, 종단 저항은 확인 안 함.** 실제 버스 시험 아님 | [13](../portfolio/13-can-loopback.md) |
| B5 | 두 엔코더 + 두 PWM | TIM2 엔코더와 TIM1 CH2를 추가해 한 모델에서 동작 | `nucleo_dual_test.slx`, 멀티미터, 20초 손 회전 | PWM 75 %/25 % = 2.484 V/0.828 V, 20.05 kHz. 20초 FL **+11519**, RR **−11616**(전진 약 3바퀴씩, 부호 FL +, RR −). `Dir` 비트는 정지 중 마지막 방향을 유지하는 것으로 보여 속도에 쓰지 않기로 함(미검증) | 무부하 손 회전 | [14](../portfolio/14-dual-encoder-dual-pwm.md) |
| B6 | HC-05 블루투스 | 폰 ↔ HC-05 ↔ Nucleo UART 양방향 | 구간 분리: 루프백 → USART2 에코 → PC6 도통 → AT 중계(`nucleo_hc05_at`) → 폰 터미널 수신(`nucleo_hc05_test`) → 폰에서 보낸 글자 에코(`nucleo_hc05_echo`) | 보내기: A~Z 순환 수신(9600 baud). 받기: `A`, `B`, `hello`, 46자 포함 손실 없음, 왕복 29~38 ms가 많고 170~356 ms도 있음. 폰에서 안 보이던 원인 = 모듈이 **마스터 모드(ROLE:1)** → `AT+ROLE=0`으로 해결 | 지연 통계(수십 회) 미측정, `AT+CMODE` 값 미확인, 8바이트 명령 프레임 **파서는 아직 없음** | [15](../portfolio/15-hc05-bluetooth-bringup.md) |
| B7 | TB6612 방향·STBY 핀 로직 레벨 | 새 GPIO 5개(PB5, PB10, PA10, PA4, PB0)가 의도한 소켓에서 `Digital Port Write` 값대로 나오는지 | `nucleo_motor_test.slx`, 멀티미터(TB6612·VM 미연결). 1회차 `1,0,1,0,1`, 2회차 반대 | 1회차 D4 3.3 V, D6 0 V, D2 3.3 V, A2 0 V, A3(STBY) 3.3 V. 2회차 모두 반대로 바뀜 | **모터 방향·브레이크 실동작 미확인.** 배포 실패(`No STM32 MCU connected`)는 JP5 `E5V` + 외부 전원 없음이 원인(`U5V`로 해결) | [설정 정리 2-13](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md), [전원 노트](../study-notes/STM32-하드웨어/Nucleo-커넥터와-솔더-브리지.md) |
| B8 | 최상위 모델 `otmc_top` 첫 보드 시험(모터 전원·엔코더 없음) | 폰 명령 → HC-05 → USART6 → `BtParser` → `ctrl`이 보드에서 동작하는지, USART2 로그(19바이트)가 맞게 오는지, 스톨 감지·재시도·래치가 보드에서도 설계대로인지 | `otmc_top.slx` 빌드·배포(참조 모델 설정 불일치 3건 때문에 `ctrl`을 서브시스템으로 바꿈), `read_top_log.m`, 폰 Serial Bluetooth Terminal 매크로(D000 → D075 → D030 → D000 → S, 약 19 Hz) | **통과(2026-11-26).** 로그 3004프레임/30 s(100.1개/초), 바이트가 19의 배수로 맞음. 줄 끝 CR+LF는 프레임이 버려짐(`rx_len` 9, `bt_cmd` 0), LF에서 `bt_cmd` 75, `bt_fault` 0은 정확히 30프레임. 연속 송신: `D075`에서 `target_rpm`이 약 160 RPM/s로 상승, 0.5 s 안에 스톨(`pwm_en` 0), 80 RPM/s 감속, 2 s 뒤 재시도 3회(`pwm_en` 1), 4번째 스톨에서 래치(11.25 s부터 끝까지 `pwm_en` 0). `D030`에서 목표 40 RPM. `rx_len` 합 2288 = 286 × 8 | 모터·엔코더 없음(`rpm_meas`, 카운트 0)이라 속도 피드백은 못 봄. `R`로 래치 해제와 `S` 효과는 아직. 차트 상태는 로그 플래그로 추정 | [18](../portfolio/18-otmc-top-board-test.md), `scripts/read_top_log.m` |
| B9 | `R` 프레임으로 `Fault_Latched` 해제(`otmc_top`, 모터·엔코더 없음) | 래치 상태가 프레임으로 안 풀리고 `R`로만 풀리는지, 풀린 뒤 동작 | 래치 상태에서 `D000`, `D075`(11 s)를 보낸 뒤 `R` 매크로(`$000R62`, 한 번)를 보내고 35초 로그 | **풀림 확인(2026-11-26).** 래치 중 `D000`/`D075` 프레임 17 s 동안 `pwm_en` 0 유지. `R` 도착 직후(17.25 s) `pwm_en` 1, 이후 `Drive`로 들어가 `target_rpm` 상승(9.6 → 82.4), 0.5 s 뒤 스톨로 다시 `Safe_Stop`. **발견: 래치를 풀자마자 이전 `bt_cmd`(75)로 출발**(`Fault_Latched → Init → Drive`에는 지령 0 조건이 없음). 마지막 `D075`는 공백 1.3 s로 `BT_Lost` 감속 상태에 들어가 지령이 0이 아니라 재개 안 함(설계 규칙) | 모터 없음. 차트 상태는 로그 플래그로 추정. `reset_cmd` 자체는 로그에 없음 | [18](../portfolio/18-otmc-top-board-test.md)|
| B10 | B안 반영 후 `R` 재시험(`otmc_top`, 모터·엔코더 없음) | `Init → Drive`에 `bt_cmd_zero`를 넣은 뒤 `R`로 래치를 풀어도 지령이 0이 될 때까지 재개하지 않는지 | 같은 매크로 순서(`D000` → `D075` 12 s → `R` 한 번 → `D000` → `D075`), 35초 로그 | **통과(2026-11-26).** 11.5 s에 4번째 스톨로 래치, `R`(16.5 s) 뒤에도 `pwm_en` 0 유지(지령 75), `D000` 도착(18.75 s)에 `pwm_en` 1, 이어서 `D075`에서 스톨 4번 뒤 다시 래치(29.0 s, **재시도 횟수 초기화 확인**). 반영 전(B9)에는 `R` 직후 바로 출발 | 모터 없음. `reset_cmd`와 차트 상태는 로그에 없어 `pwm_en`/`stop`/`bt_fault`로 추정 | [18](../portfolio/18-otmc-top-board-test.md) |
| B11 | 모터별 PWM 4채널 핀 레벨(TIM1 CH1~CH4)과 `R_IN1`을 PA12로 이동 | CH3(PA10), CH4(PA11)가 나오는지, 오른쪽 방향 1이 PA12에서 `Digital Port Write` 값대로 나오는지 | `nucleo_motor_test4.slx`(PWM 입력 FL 75, RR 25, RL 50, FR 25), 멀티미터(TB6612·VM 미연결) | **통과(2026-11-27).** `Constant5` = 0으로 빌드했을 때 PA12 0 V(생성 코드: 마스크 4096, 값 0이라 정상), 1로 바꿔 재빌드 후 CN10-12 **3.3 V**. PA8~PA11은 근호 님이 "맞다"고 확인(전압 수치는 TODO) | **모터·TB6612 미연결, 핀 레벨만.** CH3, CH4 주파수(20 kHz) 미측정, 4모터 동시 전진·부호·듀티 비율은 아직 | [설정 정리 2-15](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) |
| B12 | `otmc_top` 4채널 PWM 반영 후 핀 확인(모터·엔코더 없음) | 4채널 변경과 `R_IN1` PA12 이동이 최상위 모델에 들어갔는지 | 모델·생성 코드 읽기 확인 후 보드에서 멀티미터 | **일부 확인(2026-12-04).** CN10-12(PA12) 3.3 V. D7(PA8), D2(PA10), CN10-14(PA11)는 0 V. 모터·엔코더가 없으면 스톨 보호(듀티 30 이상·속도 5 이하가 0.5 s)가 PWM을 끊으므로 예상되는 값으로 판단(추정). 생성 코드는 CH1~CH4에 같은 듀티를 씀 | **`otmc_top`에서 CH3, CH4가 실제로 펄스를 내는 것은 보지 못함**(핀 자체는 B11에서 확인). 측정 때 명령 송신 여부, 폰 명령·`R` 재시험(B8, B10) 결과는 TODO | [설정 정리 2-16](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) |
| B13 | TB6612 두 모듈 로직 배선 확인(`VM` 없음, `nucleo_motor_test4`) | Nucleo 핀에서 TB6612 모듈 핀까지 4채널 PWM, 방향, `STBY`, `Vcc` 배선이 맞는지 | USB 전원, 모듈 쪽 핀에서 멀티미터. 상수: PWM FL 75, RR 25, RL 50, FR 10, 방향 1/0, `STBY` 1(생성 코드로 확인) | **통과(2026-12-04, 근호 님 확인: 모두 기대값과 일치).** 기대값: `Vcc`·`STBY`·`IN1` 3.3 V, `IN2` 0 V, PWM 약 2.48(FL) / 1.65(RL) / 0.83(RR) / 0.33 V(FR) | 개별 측정값 TODO. 평균 전압만 봄(20 kHz 파형 아님). `VM`·모터 없음 | [설정 정리 2-17](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) |
| B14 | 조립한 배선에서 엔코더 2개 손 회전(5 V 벅 + BSS138 경유, `nucleo_motor_test4`, `STBY` 0) | 레벨시프터를 거친 카운트가 오는지, 회전당 카운트와 FL·RR 부호 | `read_encoder2_uart("COM4", 10)`, 바퀴를 전진 방향으로 손으로 1회전씩 | **통과(2026-12-07).** FL 회전: FL **+3840**, RR 0. RR 회전: RR **−3894**, FL 0(3840 대비 +1.4 %). 프레임 100.1개/s. 부호는 기존 결정과 같음 | 손 회전 1바퀴라 정밀도 확인용 아님. 저속(약 6 RPM)만, 모터 전원 구동 중 노이즈는 미확인 | [19](../portfolio/19-first-power-on-encoder.md) |
| B15 | 모터 한 개씩 첫 구동, 듀티 25 %(바퀴 띄움, `nucleo_motor_test4`) | 구동 중 엔코더 카운트, FL·RR의 전진 부호 | `STBY` 1, 한 바퀴만 PWM 25, `read_encoder2_uart("COM4", 3)` | **FL·RR 통과(2026-12-07).** FL **+30.6 RPM**(RR 0), RR **27.6 RPM**(부호 반전 후, FL 0). RL·FR 시험 때는 두 카운트 0(엔코더 없음, 정상) | 5번에서 네 바퀴 모두 전진(눈 확인). 1회 측정, 무부하, `VM`·전류 미기록 | [20](../portfolio/20-first-motor-drive.md) |
| B16 | 네 모터 동시 구동, 듀티 25/50/75 %(바퀴 띄움, 개루프) | 듀티 대 RPM, `VM` 처짐, 발열 | `nucleo_motor_test4`, `read_encoder2_uart("COM4", 3)`, 멀티미터 | **(2026-12-07)** FL 29.7 / 63.2 / 96.6 RPM, RR 28.6 / 63.2 / 94.8 RPM. `VM` 모두 5.96 V, 뜨겁지 않음. 기울기 약 1.3 RPM/%(두 바퀴) | 무부하, 점 3개, 각 1회. 100 %는 재지 않음(직선 연장 약 130 RPM은 추정). 전류 미측정, RL·FR 속도 모름 | [20](../portfolio/20-first-motor-drive.md) |
| B17 | **폐루프 첫 주행** `otmc_top` + 폰 `$030D77`(바퀴 띄움) | 실물 모터에서 속도 PID가 목표를 따라가는지 | `read_top_log("COM4", 10)` | **(2026-12-07)** 목표 40 RPM, 측정(두 바퀴 평균) 39.0~41.4 RPM, 듀티 24~36 %, `bt_fault` 0, `pwm_enable` 1 유지. TIM3 16비트 순환 구간에서 속도 튐 없음. 카운트로 계산한 평균은 **FL 41.5, RR 38.5 RPM** | 정상 상태 한 구간, 무부하, 40 RPM 한 점. 기동·감속 응답 미기록. 좌우를 따로 제어하지 않음 | [21](../portfolio/21-closed-loop-first-drive.md) |
| B18 | 실물 모터 안전 기능 3종(`otmc_top`, 바퀴 띄움, 100 Hz 로그) | `S` 정지, 블루투스 끊김, 스톨 차단의 시간 | 목표 40 RPM 주행 중 `read_top_log("COM4", 10~15, 이름)` | **통과(2026-12-07).** 정지: `S` → 목표 0까지 0.49 s. 끊김: 마지막 수신 → `bt_fault` 0.30 s → 감속 시작 1.00 s 뒤 → 목표 0까지 0.49 s. 스톨: 차단까지 0.48~0.50 s(4회), 재시도 2.00 s(3회), 4번째 래치 | 무부하. **정지 부근에서 FL 카운트 점프 발견(B19).** FL을 잡으면 RR이 약 79 RPM(목표의 2배)까지 오름. `R` 해제는 모터 상태에서 미확인 | [21](../portfolio/21-closed-loop-first-drive.md) |
| B19 | **발견: 정지 부근 FL 엔코더 카운트 점프** | B18 로그의 측정 RPM 음의 스파이크 원인 | 100 Hz 로그의 원시 카운트 확인 | **문제(2026-12-07).** 감속해 거의 멈춘 구간에서 FL(TIM3) 카운트가 10 ms에 −46~−398 뛰고 돌아오지 않음(물리적으로 불가능한 크기). 측정 −56~−310 RPM → 듀티가 10 ms 동안 100 %. `stop` 로그 2회, `btloss` 4회, RR은 없음. **6회 모두 직전 듀티가 1~2 %**(정지 구간의 1~2 % 스텝 44개 중 6회, 3~19 % 914개와 0 % 73개에서는 0회). FL 모터 선 0.1 µF는 달려 있고 접속 불량은 안 보임, 모터 선과 엔코더 선이 붙어 있음. 조치 전 재측정(`read_top_log("COM4", 45)`, 주행·정지 반복): FL 10회, RR 0회. **해결: TIM3·TIM2 채널 1 `Input Filter` 15 → 같은 절차 45 s(주행 4회)에서 FL 0회, RR 0회, 듀티 100 % 0회**(정지 중 듀티 1~2 % 스텝 58개에서도 0회). **채널 2도 15로 바꾼 뒤 같은 절차: FL 0회, RR 0회**, 정속 38.2~41.4 RPM(평균 39.9) | 무부하 45 s씩 두 번이라 부하·장시간은 미확인. 노이즈 파형은 직접 재지 않음(오실로스코프 없음) | [21](../portfolio/21-closed-loop-first-drive.md) |
| B20 | **9V 배터리 단독 구동**(USB 없음, 바퀴 띄움) | PC 없이 켜서 폰 명령으로 움직이는지 | 9V만 Nucleo에 연결, `$000D74` → `$030D77` → `$000S63` | **통과(2026-12-08).** 처음에는 배터리만 연결하면 **LD3가 꺼지고** LD1만 깜빡였다(타깃 STM32 전원 없음). **원인: JP5가 `U5V`.** `E5V`로 옮기니 LD3 켜지고 바퀴 구동(근호 님 확인) | 눈으로 확인, 로그 없음. 9V 단독에서의 `S` 정지 재확인, 9V 전압·전류, 장시간, 바닥 부하는 미확인 | [바닥 주행 준비](floor-drive-checklist.md) |
| B21 | 100 RPM 추종(`$075D76`, 바퀴 띄움) | 고속에서 제어·엔코더에 이상이 있는지(D2 원인 가르기) | `read_top_log("COM4", 20, "high75")` | **정상(2026-12-08):** 정속 17.9 s 측정 98.4~101.5(평균 100.0) RPM, 듀티 64~83 %(평균 73.6, 최대 90), FL 98.3 / RR 101.7 RPM, 역방향 점프 0, 차단·두절 0 | 무부하라 바닥 부하의 듀티 여유는 모름. RL·FR은 엔코더가 없어 로그에 안 보임(눈·소리로는 끊김 없음, 발열 없음, 근호 님 확인) | [22](../portfolio/22-first-floor-drive.md) |
| B22 | `CanParser` 보드 루프백(`nucleo_can_parser_test`) | 팀원 프레임(0x100, 4바이트, 10 Hz)을 받아 `vref`, `control_state`, `hb_ok`, 손실 수가 맞는지 | Nucleo가 30→60→90→120을 2 s씩 보내고 2 s 멈춤, `read_can_parser_uart` 25 s | 통과: 로그 100.6개/초, 수신 8.4개/초, 네 값 모두, 두절 1.6 s 2회, 손실 0 (첫 실행은 프레임 0개: 보드에 `otmc_top`이 남아 있었던 것으로 추정) | 루프백이라 트랜시버·배선·비트타이밍·종단은 미확인. 다른 ID·길이·손실은 시뮬에서만. `otmc_top`에는 아직 안 넣음 | [23](../portfolio/23-can-parser-loopback.md) |
| B23 | **표지판 상한 → 모터 속도**(`otmc_top` + `CanParser`, 바퀴 띄움) | 목표 = min(폰 지령, 상한), 송신 중지 중 마지막 상한 유지, 100 Hz 주기 유지 | 보드가 120→90→60→30을 2 s씩 보내고 2 s 멈춤(루프백), 폰 `$075D76`, `read_top_log` 25 s | 통과: 목표 100/80/40, 측정 평균 99.9/80.0/40.0, 중지 구간에도 40 유지, 표본 2511, BT 끊김·PWM 차단·엔코더 점프 0 | 루프백이라 실제 버스 미확인. 바닥 부하 아님. 응답 시간은 안 잼 | [24](../portfolio/24-can-speed-cap.md) |
| B24 | OLED(SSD1306) 첫 점등(`nucleo_oled_test`) | 배선, I2C1(PB6/PB7), 주소 0x3C가 맞는지 | 전체 점등 명령 전송, 상태 0이면 LD2 | 통과(2026-12-09, 근호 확인): 화면 켜짐, LD2 켜짐 | 글자 표시와 `otmc_top` 통합은 아직 | TODO: 사진 |
| B25 | OLED 글자 표시(`nucleo_oled_test` + `oled_text_fcn`) | 보드에서 4줄이 바른 방향으로 보이는지 | 입력을 상수(60, 1, true, false)로 두고 0.01 s 주기 | 통과(2026-12-09, 근호 확인): 글자 잘 나옴 | 상수 입력. 값이 바뀔 때와 `otmc_top`의 주기 영향은 아직 | TODO: 사진 |
| B26 | `otmc_top` + OLED(모터 전원 끔) | 실제 상한·CAN·BT 값이 표시되고 100 Hz가 유지되는지 | 시험용 CAN 송신 켬, 폰 `$000D74`, `read_top_log` 10 s | 통과(2026-12-09): 화면 값이 바뀜(근호 확인), 로그 100.5개/초(1005개), BT 끊김 0 | 모터 구동 중 표시, 화면이 빠진 상태, I2C 전송 시간 측정은 안 함 | [25](../portfolio/25-oled-status-display.md) |
| B27 | **실제 CAN 버스 첫 수신**(라즈베리파이 → SN65HVD230 → `otmc_top`) | 트랜시버 배선, 500 kbit/s 일치, 보드 `Normal` 모드 | CAN1 `Normal`로 다시 빌드(2026-12-10), HAT `CAN1` 단자에 연결, Pi `can0`(`spi0.1`)에서 송신 | **수신됨(2026-12-10, 근호 확인)** | 처음에는 보드가 `Loopback`이었고, 이어서 단자 연결이 달랐던 것으로 추정. 오류 카운터, 지속 시간은 TODO(종단 저항은 M9) | [teammate-can-interface 6장](teammate-can-interface.md) |
| B28 | 실제 버스에서 속도 값 수신(`cansend` 30→60→90→120, 각 2 s) | 값이 차례로 상한이 되고 송신이 끝난 뒤에도 남는지 | Pi `can0`에서 `cansend` 반복, OLED 확인 | **OLED `LIMIT 120`, `PREV 90`(2026-12-10, 근호 확인)**: 마지막 두 값이 순서대로 반영됨 | 30·60 표시, `CAN OK`/`--` 전환, 지속 시간, 화면 사진은 TODO | [teammate-can-interface 6장](teammate-can-interface.md) |
| B29 | **표지판 인식 → OLED 전체 연결** | 팀원 인식 프로그램의 CAN 프레임이 보드에서 상한 표시로 이어지는지 | 카메라에 표지판을 보여 주고 OLED 확인 | **OLED 값이 바뀜(2026-12-10, 근호 확인)** | 응답 시간, 인식 종료 때 상한 유지는 TODO(모터 연결은 B30) | [26](../portfolio/26-can-real-bus-end-to-end.md) |
| B30 | **표지판 상한 → 바퀴 속도(실제 CAN 버스, 바퀴 띄움)** | 폰 지령 100 RPM이 표지판 값에 따라 제한되는지 | 폰 `$075D76`, 표지판을 바꿔 보여 줌, 47.5 s 영상, `wheel_rpm_from_video.m` | **통과(2026-12-10):** 상한 없음 98.3, 30 → 38~39, 60 → 78~80, 90·120 → 98.4 RPM(목표 100/40/80/100). 영상에서 `CAN`, `BT`는 계속 `OK` | 영상 측정, 보이는 바퀴 1개, 엔코더 로그 없음, 바닥 부하 아님, 응답 시간은 안 잼 | [26](../portfolio/26-can-real-bus-end-to-end.md) |

## 3. 하드웨어 측정 (제어기 없이 잰 값)

| # | 측정 | 확인하려던 것 | 결과 | 한계 | 근거 |
| --- | --- | --- | --- | --- | --- |
| M1 | 벅 컨버터(XL4015) 6 V, 모터 전압 | 리튬 2직렬(약 8 V)에서 모터 6 V 공급, 전압 처짐 | 무부하 6.00 V → 모터 1개 구동 중 벅 출력 5.96~5.97 V, 모터 단자 5.92~5.94 V, 배터리 8.03~8.08 V. 처짐 0.08 V 중 벅 자체 0.03 V, 배선·접촉 0.05 V | 벅 칩 입력 하한(8 V)에 가까워 방전된 배터리에서 재시험 필요 | [12](../portfolio/12-motor-layout-encoder-magnet-interference.md) |
| M2 | 일반 DC 모터 무부하 RPM | 부하 없는 속도와 FIT0450 사양(160 RPM) 비교 | 일반 DC 모터 약 **228 RPM**(5.9 V, 60 fps 영상 프레임 분석, `scripts/rpm_from_video.m`). FIT0450은 영상 137 RPM, UART 기준 약 145~146 RPM으로 갈려 약 5 % 불확실성 | 영상과 UART 동시 기록으로 재확인 필요(회전당 3840과 연결) | [12](../portfolio/12-motor-layout-encoder-magnet-interference.md) |
| M3 | 엔코더 자석 간섭 | 마주 보는 두 모터의 엔코더 자석이 서로 끌리는 현상 | 한쪽을 돌리면 다른 쪽이 따라 돎(간격을 몇 mm 늘리면 멈춤). 대응: 엔코더 2개를 **대각선**(FL, RR)에만 연결, 나머지 두 모터는 자석 없는 일반 DC 모터 | 간섭 시험과 최종 배치 결정은 진행 중 | [12](../portfolio/12-motor-layout-encoder-magnet-interference.md) |
| M4 | 5 V 벅(MP1584) 무부하 조정 | 엔코더·레벨시프터용 5 V | 5 V로 맞춤(2026-11-23). 정확한 측정값은 TODO | 부하 연결 후 유지 확인 미완 | [todo](todo.md) |
| M5 | 엔코더 신호 레벨 (5 V 구동) | 엔코더 출력이 몇 V 논리인지, 레벨시프터 필요 여부 | 엔코더 VCC 5 V에서 **A, B High 5 V / Low 0 V**(VCC 레벨 논리). 5 V 구동 시 BSS138 레벨시프터 사용을 유지 | 소수점 값 TODO, 소비 전류 미측정. 3.3 V 구동 시험(B3, B5)은 직결 가능했던 조건 | [todo](todo.md) |
| M6 | 전원 체인: 벅(HW-316E) 입력 단락 확인과 출력 전압 | 전원을 넣기 전에 `IN+`↔`IN−`가 단락이 아닌지, 새 전원 체인에서 벅 출력이 6 V인지 | 멀티미터 저항 모드: **41 kΩ** → 단락 아님. 전원 투입 후 벅 `OUT` **약 6 V**(2026-12-04, 소수점 값 TODO) | 입력 전압, 모듈 표시값, 부하 인가, 충전 포트는 아직. 측정 때 연결 상태(퓨즈·XT30)는 TODO | [제작 지침서 단계 1](hardware-build-guide.md) |
| M7 | 전원 체인: 5 V 벅(MP1584)을 퓨즈 뒤에서 분기 | 새 전원 체인에 연결해도 5 V가 나오는지 | 멀티미터: MP1584 `OUT` **약 5 V**(2026-12-04, 소수점 값 TODO) | **무부하.** 엔코더·BSS138·HC-05 부하, 5 V 전류 합산, 이때 XL4015 6 V 재확인은 아직(TODO) | [제작 지침서 단계 2](hardware-build-guide.md) |
| M8 | 단계 5 배선 후 전원 투입(모터 정지, `STBY` 0) | 부하(BSS138, 엔코더)를 연결한 상태의 `VM`, 5 V, 3.3 V | **일부 불합격(2026-12-07).** 두 TB6612 `VM` 정상, BSS138 `LV` 정상, **5 V 벅 출력 없음**, `HV` 0.9 V. 가변저항을 돌려도 0 V(2026-12-07). MP1584 `IN+`↔`IN−`는 약 1 V에서 서서히 0 V(입력 전원이 닿지 않는 것으로 추정). MP1584 `IN+` 선 ↔ 배터리 `−`는 8.14 V(`IN−` 쪽 연결을 의심). **해결(2026-12-07): 원인은 납땜 불량, 다시 납땜하니 벅 출력 5 V**(근호 님 확인). 단, **BSS138 `HV`는 여전히 0.2 V**(2026-12-07). **원인: `HV`를 5 V 벅에 연결하지 않음. 연결 후 B14 통과** | 개별 전압과 불량 납땜 위치 TODO. 부하 연결 상태의 5 V, `HV` 재확인과 엔코더 시험은 아직 | [첫 시험 순서](hardware-test-checklist.md) |
| M9 | 실제 CAN 버스의 CANH–CANL 저항 | 양 끝 종단(120 Ω 두 개)이 들어가 있고 선이 이어져 있는지 | **58.3 Ω**(2026-12-10, 근호 측정). 120 Ω 병렬 값 60 Ω에 가까워 정상 | 저항값만으로는 CANH/CANL이 서로 바뀌었는지, 신호 품질은 모름 | [teammate-can-interface 6장](teammate-can-interface.md) |

## 3-1. 실주행 (바닥)

| # | 시험 | 확인하려던 것 | 방법 | 결과 | 한계 | 근거 |
| --- | --- | --- | --- | --- | --- | --- |
| D1 | 첫 바닥 직진(9V 단독, 폰 조종) | 바닥에서 곧게 가는지 | 바퀴 지름 65 mm, 시작·끝은 앞바퀴 맨 앞 기준으로 거리와 옆 벗어남 측정 | **(2026-12-08)** 2.08 m에서 **왼쪽 약 6 cm**, 영상 주행 2.23 m에서 **약 7 cm**(약 3 %), 영상 없이 2번 더 비슷. 영상 시간 약 16.2 s → 평균 약 0.138 m/s ≈ **40 RPM**(목표 40 RPM) | 로그 없음(듀티·좌우 RPM 미확인). 거리는 "약", 시간 ±0.3 s. 좌편향 원인 미확인, 발열 TODO | [22](../portfolio/22-first-floor-drive.md) |
| D2 | 고속 직진(`$075D76` = 100 RPM) | 속도를 올려도 곧게 가는지 | 폰 조종, 영상 | **문제(2026-12-08):** 2.43 m에서 **왼쪽 36 cm**. 약 1.2 m 지점에서 방향이 한 번 약 15° 꺾이고 그 뒤 직진(영상 눈 판독) | 1회, 로그 없음. 원인 미확정(책 모서리 접촉, 바닥 단차, 구동 순간 끊김) | [22](../portfolio/22-first-floor-drive.md) |

## 4. 아직 하지 않은 시험

| 시험 | 왜 필요한가 | 선행 조건 | 근거 |
| --- | --- | --- | --- |
| 실제 CAN 버스의 남은 확인(수신, 인식 연결, 속도 제한은 B27~B30) | `CAN --` 전환과 상한 유지, 오류 프레임, 응답 시간 (바닥 부하 시험은 하지 않기로 함, 2026-12-10) | 경돈 님 환경 | [teammate-can-interface](teammate-can-interface.md) |
| 스톨 임계값 실물 확정 | `DUTY_MIN`, `RPM_STALL`, `T_STALL`은 가상 모터 기준 임시값 | 모터 구동 | [08](../portfolio/08-stall-detect.md) |
| `RPM_MAX`, PID 이득, `T_BT_HOLD` 실측 확정 | 무부하 160 RPM이 아니라 부하 상태 값 | 모터 구동 | [CLAUDE.md](../CLAUDE.md) |
| 회전당 카운트 재확인 | 사양 3840 대 실측 약 3883(+1.1 %) | 기준선 표시 10바퀴, 영상 + UART 동시 기록 | [todo](todo.md) |
| 실물 관성(coast-down, 램프 추종) | 감속 제한 2 s 달성 여부 | 모터 구동 | [04](../portfolio/04-decel-rate-limiter.md) |
| 전원 시험(배터리 보호회로, 전류 합산) | 모터 4개 기동 전류에서 순간 차단 여부, Nucleo 5 V 허용 전류 | 악어클립 등 | [todo](todo.md) |
| OLED(I2C), HC-05 STATE 핀 | 상한 변화 표시, 연결 상태 | 부품 | [todo](todo.md) |
| 코드 생성·MISRA | 알고리즘 모델 단일 코드화, 위반 수 전후 | `single` 통일, 데이터 사전 | [codegen-rtos-misra](codegen-rtos-misra.md) |
| 요구사항과 Simulink Test·Coverage 연결 | 수동 추적표는 있음([requirements-traceability](requirements-traceability.md), 2026-12-10). 도구 연결과 커버리지는 아직 | Simulink Test, Coverage | [requirements-traceability](requirements-traceability.md) |

## 5. 시험 스크립트 목록

| 스크립트 | 대상 | 실행 |
| --- | --- | --- |
| `scripts/check_mode_chart.m` | 초기 `mode_chart` | `matlab -batch "run('scripts/check_mode_chart.m')"` |
| `scripts/check_mode_chart_redesign.m` | 재설계 `mode_chart` | 〃 |
| `scripts/check_target_calc.m` | `TargetCalc` | 〃 |
| `scripts/check_otmc_ctrl.m` | `otmc_ctrl` 전체(스톨 포함, 입력 8·9개) | 〃 |
| `scripts/check_rpm_meas.m` | `RpmMeas` | 〃 |
| `scripts/check_rpm_loop.m` | `otmc_ctrl` + `RpmMeas` 폐루프(RR만 멈춤 시험 포함) | 〃 |
| `scripts/check_bt_parser.m` | `BtParser`(독립 기준 구현과 1200스텝 비교 + 지정 시점 단언) | 〃 |
| `scripts/check_bt_loop.m` | `BtParser` + `otmc_ctrl` 폐루프(끊김, 복구, `S` 잠금, `R`) | 〃 |
| `scripts/read_encoder_uart.m`, `read_encoder2_uart.m`, `read_can_uart.m` | 보드에서 UART로 보낸 엔코더·CAN 값을 PC에서 읽음 | MATLAB에서 함수 호출(COM 포트 지정) |
| `scripts/rpm_from_video.m` | 영상으로 RPM 측정 | MATLAB에서 실행 |

모든 `check_*.m`은 원본 모델을 건드리지 않고(임시 모델에 복사해 시험) 실패하면 `error`를 낸다.
