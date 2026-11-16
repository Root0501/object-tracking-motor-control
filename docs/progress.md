# 진행 상황과 다음 시작 순서

마지막 갱신: 2026-11-16 (하루 작업을 마칠 때마다 갱신한다)

## 한 줄 요약

주행 방식(폰 BT 조종 + 라즈베리파이 속도 상한)을 정하고, **속도 루프(PID + 감속 제한)**, **모드 차트(`mode_chart`)**, **목표 계산 블록(`TargetCalc`)** 을 직접 만들어 시험까지 끝냈고, 2026-11-05에 셋과 PWM 차단을 합친 알고리즘 모델 `otmc_ctrl.slx`를 완성했다(시나리오 시험 통과, 포트폴리오 07). **부품은 모두 도착했다**(멀티미터와 Nucleo용 USB 케이블은 11-09 도착, 9V 배터리는 아직 안 샀다). 2026-11-09에 스톨 감지 `StallDetect`를 넣어 모델 쪽 알고리즘을 마쳤고, **2026-11-10에 Nucleo-F446RE 첫 구동(LED, PWM 20 kHz, Encoder 방향 응답, UART 100 Hz 수신)을 마쳤다**(포트폴리오 09~11). **2026-11-15~16에는 실제 FIT0450 엔코더를 시험해 회전당 카운트와 좌우 부호를 정하고(포트폴리오 11), 일반 DC 모터 RPM과 엔코더 자석 간섭을 검토하고(포트폴리오 12), ST 문서(UM1724, 데이터시트, RM0390)로 핀과 CAN 루프백 동작을 확인하고, CAN Read/Write 블록이 현재 `.ioc`로 빌드됨을 확인했다.** 다음은 CAN 루프백 송수신 시험이다.

## 지금까지 한 것

- **프로젝트 구조:** `otmc.prj` (MATLAB 프로젝트), `models/`, `scripts/`, `data/`, `docs/`, `study-notes/`(주제 폴더와 한글 파일명, `목차.md`), `portfolio/`, `work/`(산출물, git 제외)
- **참조 모델 (정답 참고용, 막혔을 때만):** `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx` (예전 설계 기준이라 지금 결정과 다른 부분이 있다)
- **속도 루프 `models/motor_pid.slx` (직접 제작):** `Step → Add → Rate Limiter → Sum(+,−) → PID(z) → 가상 모터(1차 지연, K=1.6, τ=0.2 임시) → Scope`. PID P=5, I=20, D=0, 안티와인드업 고정, 출력 0~100. **`Rate Limiter` 상승 160, 하강 −80 RPM/s**: 160 → 0 감속에서 속도 5% 이하까지 1.96 s, 1 RPM 이하까지 2.43 s (SDI 측정). 포트폴리오 01, 02, 04
- **모드 차트 `models/mode_chart.slx` (직접 제작, 재설계 완료):** 솔버 Fixed-step 0.01 s, 차트 이산 0.01 s
  - 상태 8개: `Init`, `Drive`, `Safe_Stop`, `Fault_Latched`, `BT_Lost`(`Hold`, `Decel`, `Recovering`), 전이 14개
  - 입력 `init_done`, `bt_fault`, `stall`, `reset_cmd`, `bt_cmd_zero`, 출력 `pwm_enable`(PWM 즉시 차단), `stop_cmd`(감속 정지), 상수 `T_RETRY_WAIT`=2, `N_RETRY_MAX`=3, `T_OK_RESET`=10, `T_STABLE`=0.5, `T_BT_HOLD`=1
  - `reset_cmd`는 상승 에지(`hasChangedTo`)로 읽음. 스톨 3번 복귀, 4번째 래치, 수동 리셋 확인. BT 두절은 감지 0.3 s → `Hold` 1 s → `Decel`. 포트폴리오 03, 05
  - **시험:** `scripts/check_mode_chart.m`(시나리오 A~E 단언, 원본 불변) 통과
- **목표 계산 블록 `models/target_calc.slx` (직접 제작, 2026-11-04 완료):** 서브시스템 `TargetCalc`, 입력 `bt_cmd`, `vref`, `control_state`, `hb_ok`, `stop_cmd` → 출력 `target_rpm`. 구조: 유효 판정(AND 4입력) → 상한 저장(`Switch` + `Unit Delay` 초기값 120) → 지령 선택(`stop_cmd`면 0) → `min` → `Saturation`(0~120) → `Rate Limiter`(+120, −60) → `Gain`(160/120). **시험:** `scripts/check_target_calc.m` 17점 통과(`check_target_calc OK`, 허용 오차 2.5 RPM). 포트폴리오 06
- **설계 문서:** `docs/drive-control-design.md`(주행 방식 결정 10개, 신호 흐름, 차트 사양, 목표 계산 블록 5-1장, 시험 항목), `docs/codegen-rtos-misra.md`(STM32 RTOS·MISRA 코드 생성 절차), `docs/OTMC_architecture_stateflow.drawio`(스테이트플로우 페이지를 새 결정으로 갱신, 시스템 아키텍처 페이지는 그대로), `docs/todo.md`(전체 할 일 목록)
- **환경:** Simulink Check, Coverage, Test 설치. Polyspace는 쓸 수 없음. `NUCLEO-F446RE` 보드 이름은 없고 `STM32F4xx Based`는 있음
- **기록:** 포트폴리오 01~06(사진 `portfolio/images/` 49장), 학습 노트 17개와 목차

## 확정된 주행 방식 (2026-11-03, 근호 님)

1. 조종은 폰 BT, **전진 전용 속도 조절**. 2. 라즈베리파이 Vref는 **상한**: `목표 = min(사용자 지령, 상한)`. 3. **Vref를 받기 전엔 상한 없음**, 한 번 인식하면 **전원이 꺼질 때까지 마지막 Vref가 상한으로 유지**(CAN 두절, `control_state=0`이어도). 4. **BT 두절**: 0.3 s 무수신이면 끊김 → 마지막 지령 1 s 유지 → 최고 속도에서 2초 안에 정지(속도 5% 이하 기준, 80 RPM/s = 60 척도/s). 5. 스톨은 즉시 PWM 차단 + 복귀/래치. 6. 자동 모드(표지판 속도로 스스로 전진)는 이번 범위에서 제외. 7. BT 복구는 `Hold` 중이면 즉시, `Decel` 중이면 안정 후 속도 지령이 0일 때만. 8. 폰 앱은 속도 지령을 **10 Hz 이상 주기로** 계속 전송. 9. BT 속도 지령은 `RPM_MAX`와 무관한 고정 척도 0~120. 10. 로깅은 RAM에 기록 후 UART로 한 번에 전송.

## 아직 안 한 것 / 주의

- **커밋 상태:** 마지막 커밋 `ec03c4b`(포트폴리오 11, 12 해시 기록, 앞의 `8340def`이 11-15~16 실측 전체). 그 뒤 변경은 아래 "다음 시작 순서" 2번을 본다.
- **하드웨어 (2026-11-04):** 부품은 모두 도착, 멀티미터는 11-05 도착. 멀티미터로 벅 컨버터를 6V로 맞추기 전에는 **TB6612FNG의 VM이나 모터에 연결하지 않는다.** 리튬 셀 보호회로의 과전류 차단 값, 휴대폰 OS(HC-05 vs BLE)는 아직 모른다.
- **결정 (2026-11-05):** BT 속도 지령은 **연속 값(0~120)**, 휴대폰은 **안드로이드(HC-05 유지)**, 벅 컨버터는 입력 약 7.7V에서 **6V로 조정 완료**. 연속 값이라 `bt_cmd_zero`를 작은 임계값으로 판정할지는 제안 상태
- **하드웨어 막힘 (2026-11-05):** 9V 배터리가 아직 없다(Nucleo용 USB 케이블은 11-09 도착). 리튬 셀 라벨은 `ZM186501P-2200`(보호회로 포함 2200 mAh, 1ICR19/66)이고 과전류 차단 값은 라벨에 없다
- **사람과 해야 할 일:** 경돈에게 `control_state` 새 정의 전달(0 = 인식한 적 없음, 1 = Vref 유효, **1 → 0은 보내지 않음**), 폰 앱이 10 Hz 이상 주기 전송이 되는지 확인
- **F446RE 블록 확인 (CLAUDE.md 남은 확인 1번):** PWM Output, Encoder, UART Write는 빌드·동작 확인(2026-11-10). **CAN Read/Write는 현재 `.ioc`로 빌드 성공(2026-11-16, `nucleo_can_test.bin`)이고, 실제 송수신(루프백)은 아직이다.** 송수신까지 확인하면 CLAUDE.md의 남은 확인 1번을 완료로 고친다.
- **결정 대기:** 엔코더 몇 개를 쓸지(A안 권고: FIT0450 4개 중 엔코더 2개 연결, 대각선 배치), 영상 RPM의 5 % 불확실성 해소 후 일반 모터 사용 여부.
- **제안값(TBD):** `T_BT_HOLD` 1 s, 가속 한계 120 척도/s, 복귀 파라미터, `RPM_MAX` 160(임시), 가상 모터 K와 τ(임시)
- `object-tracking-motor-control/` 폴더 삭제 여부는 아직 결정하지 않았다.

## 다음 시작 순서

(2026-11-16 기준)

1. **MATLAB을 켜고 `C:\OTMC_Project\otmc.prj`를 연다.**
2. **Claude Code를 같은 폴더에서 열고 "왔어요"라고 말한다.** (이 파일과 `docs/todo.md`를 읽고 안내한다) **커밋 상태:** 마지막 커밋 `ec03c4b`. 그 뒤 아직 커밋하지 않은 것: `docs/todo.md`, `docs/progress.md`, `portfolio/11`(RM0390 출처 추가), `portfolio/images/92`, `scripts/pdf_extract_text.js`(새 파일), `study-notes/STM32-하드웨어/`의 `bxCAN-루프백-모드`, `영상으로-RPM-측정하는-법`(새 노트)과 갱신된 `CubeMX와-Simulink-설정-정리`, `데이터시트-읽는-법`, `study-notes/목차.md`, 새 시험 모델 `models/experiments/nucleo_can_test.slx`. **내용을 확인하지 않은 `models/otmc_ctrl.slx`는 계속 제외해 왔다**(`scripts/check_otmc_ctrl.m`을 돌려 보고 커밋하거나 되돌릴지 정한다). 커밋은 "커밋해"라고 말할 때만 한다.
3. **다음 본 작업: CAN 루프백 시험** (CAN Read/Write가 보드 안에서 실제로 송수신되는지, 트랜시버 없이).
   - **2a (근호 님이 직접):** CubeMX에서 `cubemx/can_test/can_test.ioc`를 열고 Pinout & Configuration > Connectivity > CAN1 > Parameter Settings에서 동작 모드를 **`Loopback`**으로 바꿔 `Ctrl+S`(`GENERATE CODE`는 누르지 않음). CAN1 Parameter Settings 화면을 Claude에게 보여 준다.
   - **2b:** `models/experiments/nucleo_can_test.slx`의 `CAN Read` 블록 설정창을 보여 주면 Claude가 구성을 정한다. 제안 구성: `CAN Write`가 식별자 100으로 첫 바이트가 1씩 늘어나는 8바이트를 매 스텝 보내고, `CAN Read`가 FIFO 0에서 읽은 값을 헤더 + 데이터로 묶어 UART(USART2)로 전송, PC에서 카운터가 1씩 늘어나는지 확인(스크립트는 `read_encoder_uart.m`을 참고해 새로 만든다). 이 모델은 `Build action`이 `Build`로 되어 있어 보드에는 올라가지 않았다. 올릴 때는 `Build, load and run`.
   - 근거와 설정: [bxCAN-루프백-모드](../study-notes/STM32-하드웨어/bxCAN-루프백-모드.md)(RM0390 30.5절), [CubeMX와-Simulink-설정-정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2-7절. 루프백으로는 트랜시버 배선, 라즈베리파이와의 500 kbps 일치, 종단 저항은 확인되지 않는다.
4. 그다음 후보 (영상 없이 가능): **핀 배정표**([nucleo-f446re-pinout.md](nucleo-f446re-pinout.md)를 바탕으로 PWM 4채널, 방향 핀, 엔코더 타이머, USART6, CAN 정리), **`rpm_meas` 변환과 좌우 부호 처리 설계**(회전당 3840, 오른쪽 모터는 전진에서 카운트 감소, 왼쪽은 증가), **경돈에게 줄 한 장 요약**, **자석 간섭 시험**(UART만), MISRA와 코드 생성 준비(`double`→`single`, Simulink Check), `otmc_ctrl.slx` 수정 확인.
5. **휴대폰 거치대가 도착하면(근호 님이 알려 주기로 함):** 모터를 고정하고 영상과 `read_encoder_uart("COM4", 20, 3840)`을 **동시에** 기록해 영상 RPM의 정확도를 검증하고, 일반 모터를 다시 잰다. 절차는 [영상으로-RPM-측정하는-법](../study-notes/STM32-하드웨어/영상으로-RPM-측정하는-법.md).
6. **하드웨어:** 9V 배터리 구입, 방전된 배터리와 모터 전류(멀티미터 10 A 입력)로 전압 처짐 재측정. 모터 시험 때마다 배터리 전압, 벅 출력, 모터 단자 전압을 기록한다.

## 완료 (2026-11-05): `otmc_ctrl.slx` 합치기

[otmc_ctrl-합치기-단계별](../study-notes/제어/otmc_ctrl-합치기-단계별.md)의 0~5단계를 근호 님이 직접 만들었고, `scripts/check_otmc_ctrl.m`이 저장본 `models/otmc_ctrl.slx`를 시험해 `check_otmc_ctrl OK`를 냈다(스톨 중 `duty` 0 단언 포함). 포트폴리오 07. **합친 뒤에는 `otmc_ctrl`만 고친다**(`mode_chart.slx`, `target_calc.slx`는 단위 시험용 스냅샷). 아직 커밋 전이다.

## 완료 (2026-11-09): 스톨 감지 `StallDetect`

근호 님이 `otmc_ctrl` 안에 `StallDetect`를 만들고 루트 입력 `stall`을 없앴다(입력 9 → 8개). `scripts/check_otmc_ctrl.m`이 저장본을 직접 시험해 `check_otmc_ctrl OK`: 바퀴가 22 s에 걸리면 22.50 s에 PWM 차단, 24.50 s 복귀, 0.2~22.4 s 오검출 없음. 포트폴리오 08. 임계값(`DUTY_MIN` 30 %, `RPM_STALL` 5 RPM, `T_STALL` 0.5 s)은 임시값이고 실물 기동 시험으로 확정한다. 모델 쪽 알고리즘은 여기까지다.

## 하드웨어 상황 (2026-11-09)

멀티미터로 완충 후 벅 컨버터 6V 확인(전압 실측값은 TODO), Nucleo용 USB 케이블 도착.

## 완료 (2026-11-10): Nucleo-F446RE 첫 구동

설정이 있는 곳과 이유는 [CubeMX와-Simulink-설정-정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)에 이어서 적는다.

- **09 첫 구동:** `STM32F4xx Based` + `cubemx/can_test/can_test.ioc` 연결로 F446RE 지정(CPU 84 MHz, CAN1 500 kbps가 `.ioc`에서 읽힘). LED 모델 빌드·다운로드, LD2 1 s 깜빡임(영상으로 주기 1.0 s 측정).
- **10 PWM:** TIM1 CH1(PA8), PSC 0, ARR 4199 = 20 kHz. CubeMX 오류 3개(TIM1 없음, static 켜짐, 드라이버 HAL)를 차례로 해결. 멀티미터로 듀티 25/50/75 %에서 0.828/1.655/2.484 V, 20.02 kHz 확인(무부하).
- **11 엔코더와 UART:** TIM3 엔코더 모드 x4, PA6/PA7. 점퍼 시험(PWM을 A상, B상을 GND/3V3)으로 B 레벨에 따라 방향이 바뀌는 것과, USART2(ST-LINK 가상 COM)로 6바이트 프레임 100 Hz 수신(3초에 300프레임, 카운트 65535, 방향 1) 확인. 점퍼 시험 원리를 잘못 안내했다가 바로잡았다(B 고정이면 ±1 진동).
- **규칙:** 새 주변장치를 CubeMX에 추가할 때 Driver Selector `LL`, `Visibility (Static)` 끄기, 저장(`GENERATE CODE`는 불필요). 빌드가 CubeMX 코드를 다시 만든다.
- **아직 안 한 것:** 실제 모터 엔코더 시험, CAN 블록, 엔코더 5 V 신호 처리, 회전당 카운트 확정, B = GND 시험.

## 완료 (2026-11-15~16): 엔코더 실측, 모터 검토, ST 문서, CAN 빌드

- **엔코더 실측 (포트폴리오 11):** TIM3 엔코더 x4로 **모터축 1회전 = 32카운트**(원판 10바퀴 ±320 양방향 확인). 출력축 직접 5바퀴: 뒤오른쪽 −19431, −19402, 앞왼쪽 +19415 → 회전당 약 3883. **결정(CLAUDE.md 확정 사항): RPM 변환에 회전당 3840(32 × 120)을 쓴다.** **좌우 부호가 반대**(오른쪽 모터 전진 = 카운트 감소, 왼쪽 = 증가, 같은 엔코더 배선 기준). 처음 영상 + UART로 얻은 4106(기어비 128 가설)은 직접 시험과 충돌해 취소했다. 점퍼 시험 원리 오류(B 고정이면 ±1 진동)와 PC 스크립트의 `double` 입력 버그를 바로잡은 과정이 포트폴리오에 있다.
- **모터 검토 (포트폴리오 12):** 마주 보는 두 모터의 엔코더 자석이 서로 끌려 한쪽을 돌리면 다른 쪽이 따라 돈다(간격을 몇 mm 늘리면 멈춤). 대응안: 간격 늘리기, 엇갈림 배치, 엔코더 2개만 사용(**A안 권고:** 같은 FIT0450 4개 중 엔코더 2개 연결, **대각선 배치**). 일반 DC 모터 무부하 약 **228 RPM**(5.9 V, 영상 프레임 분석 `scripts/rpm_from_video.m`), FIT0450은 영상 137 RPM이지만 UART 기준으로는 약 145 RPM이라 **영상 RPM에 약 5 % 불확실성**이 있다(동시 기록으로 검증 예정). 전압: 벅 출력 5.96~5.97 V, 모터 단자 5.92~5.94 V, 배터리 8.03~8.08 V(벅 칩 입력 하한 8 V에 근접, 방전 시 재시험).
- **ST 문서:** `datasheets/`에 UM1724 Rev 17, STM32F446 데이터시트(DS10693 Rev 11), RM0390 Rev 9(git 제외 폴더). [nucleo-f446re-pinout.md](nucleo-f446re-pinout.md)에 Arduino·Morpho 핀 대응과 솔더 브리지를 정리. 핵심: PA6, PA7, PA8, PB8, PB9, PA2, PA3, PA9~PA11은 **5 V 허용(FT)**, PA5(LD2)는 TTa. 엔코더 5 V 신호는 데이터시트 기준 입력 범위 안이지만 확정 설계(BSS138)는 바꾸지 않았다. RM0390 Table 107로 엔코더 방향 규칙, 30.5절로 bxCAN 루프백 동작을 확인.
- **CAN:** 2026-10-27에 `can_test.slx`(`CAN Read`, `CAN Write`)가 F446RE용 빌드에 성공했던 흔적이 있고, **2026-11-16에 현재 `.ioc`(TIM1, TIM3, LL, static 변경 이후)로 `nucleo_can_test.slx`가 다시 빌드에 성공**했다(`Build`만, 보드에 올리지 않음). 송수신은 아직.
- **도구와 노트:** `scripts/read_encoder_uart.m`(카운트 속도와 RPM 출력), `rpm_from_video.m`, `pdf_extract_text.js`. 노트 `Nucleo-커넥터와-솔더-브리지`, `데이터시트-읽는-법`, `UART-프레임과-파서-시험`, `HAL과-LL-드라이버`, `영상으로-RPM-측정하는-법`, `bxCAN-루프백-모드` 등.

## 하드웨어 첫 시험 순서 (제안)

1. 부품 수량 점검, 리튬 셀 보호회로의 과전류 차단 값 확인
2. 벅 컨버터를 멀티미터로 6V에 맞춤 (모터 연결 전, 입력 7.4V 상태도 측정)
3. Nucleo 보드 빌드 확인: LED → PWM → Encoder → CAN (안 되면 CubeMX + HAL로 설계 변경). **LED, PWM, Encoder 방향, UART 완료(2026-11-10), CAN 남음**
4. 엔코더 5V → BSS138 레벨시프터 → 3.3V, 5V 핀 전류 합산 (남은 확인 3)
5. 모터 1개로 PWM 50% 계단 시험 → 플랜트 K, τ, 데드존 측정 (지금 K=1.6, τ=0.2는 임시)
6. 핀 배정표와 배선도 정리 (Nucleo ↔ TB6612FNG ×2, 엔코더, HC-05(USART1 또는 6), SN65HVD230)

## 그 뒤에 할 일

[`todo.md`](todo.md)가 전체 목록이다.

1. `TargetCalc`(완료) + `mode_chart` + 속도 PID를 합친다 (`otmc_ctrl.slx`): `pwm_enable`로 PID 출력의 PWM을 즉시 차단하고 PID 초기화
2. 코드 생성 전 변경: `double` → `single`, 데이터 타입 명시, 상수를 데이터 사전 매개변수로 ([`codegen-rtos-misra.md`](codegen-rtos-misra.md), `todo.md` 2구역)
3. 시스템 아키텍처 drawio 페이지에 BT 속도 지령과 CAN 메시지 변경 반영 여부 결정
4. 실물이 오면: 플랜트 K, τ, 데드존 측정, 감속 시험(자유 감속, 램프 추종), 스톨 시험, 로깅 펌웨어(RAM 기록 방식), 리셋 버튼 바운스 측정

## 작업 방식 메모 (새 세션용)

- **규칙 (CLAUDE.md):** 정리·설명 문서는 **묻지 않고** 알맞은 폴더에 저장한다. 하드웨어 시험을 안내할 때마다 CubeMX와 Simulink에서 설정한 것과 이유를 표로 정리하고 `CubeMX와-Simulink-설정-정리` 노트 2절에 이어 적는다. 커밋은 "커밋해"라고 할 때만 하고 푸시는 하지 않는다. 확인하지 못한 값은 지어내지 않고 `TODO`로 남긴다.
- **ST 문서 받기:** 터미널은 인터넷이 막혀 있다(샌드박스). 근호 님 사용자 설정에 `www.st.com` 허용을 추가했지만 적용되지 않았다(다음 세션에서 `curl -sI`로 다시 확인). 지금은 브라우저 도구로 PDF 주소를 열어 **저장 창을 띄우면 근호 님이 `datasheets/`에 직접 저장**한다. PDF 글자는 `node scripts/pdf_extract_text.js 입력.pdf 출력.txt`로 추출해서 읽는다(ST 문서 3개에서 동작, 그림 PDF는 불가). 저작권상 문서 문장은 옮기지 않고 요약한다.
- **영상:** 휴대폰 영상이 HEVC(H.265)면 MATLAB `VideoReader`가 열지 못한다. H.264로 받아야 한다. 영상 분석은 `scripts/rpm_from_video.m`.
- **AI 답은 가설이다:** 점퍼 시험 원리, 회전당 카운트(4106 가설)처럼 틀린 적이 있어서 항상 측정과 문서로 확인한다. 기억에 의존한 설명은 그렇게 표시한다.
- **직접 만들기:** 모델은 근호 님이 손으로 만들고 Claude는 안내와 막힌 곳 도움을 한다 (`.slx`를 Claude가 대신 만들지 않는다).
- **확인 방법:** 근호 님이 화면을 보여 주면 Claude가 저장본을 **임시 복사본**으로 읽고(`matlab -batch`) 시뮬레이션해서 점검한다. 원본은 건드리지 않는다. 단계마다 저장(Ctrl+S) 후 확인한다.
- **미리 검증:** 단계별 안내는 Claude가 새 모델에 먼저 만들어 시험한 뒤 기대값과 함께 준다.
- **커밋:** 근호 님이 "커밋해"라고 할 때만 한다 (`git add -A`). push는 하지 않는다 (원격 저장소는 통합 시점에 SSH 키부터).
- **기록 규칙:** 포트폴리오(`portfolio/`)와 학습 노트(`study-notes/`), `docs/todo.md`는 `CLAUDE.md`의 규칙대로 갱신한다. 오류 화면은 **고치기 전에** 찍어 둔다.
- **Scope 사진의 시각은 눈금 판독이라 틀리기 쉽다.** 기록하기 전에 같은 설정을 복사본 시뮬레이션으로 숫자로 맞춘다.
- Stateflow 오류 메시지는 원인과 무관한 데이터 이름을 가리키는 일이 잦다 (정의하지 않은 데이터, 새로 만든 데이터). 먼저 기호 창의 이름과 포트를 의심한다 ([[mode_chart-재설계-단계별]]).
