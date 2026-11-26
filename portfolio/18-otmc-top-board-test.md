# 18. 최상위 모델 `otmc_top` 첫 보드 시험 — 폰 명령에서 스톨 재시도·래치까지 보드에서 확인

- 날짜: 2026-11-26
- 모델: `models/otmc_top.slx`(`models/experiments/nucleo_motor_test.slx`를 다른 이름으로 저장해 시작)
- 읽기 스크립트: `scripts/read_top_log.m`(Claude가 작성, 19바이트 로그 프레임 파서와 자체 시험 포함)
- 관련 문서: [최상위 모델 설계](../docs/top-model-design.md), [시험 정리 B8](../docs/test-summary.md), 설정 노트 [CubeMX와 Simulink 설정 정리 2-14](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)
- 이전 기록: [17 BtParser](17-bt-parser.md), [16 RpmMeas](16-rpm-meas.md), [15 HC-05 블루투스](15-hc05-bluetooth-bringup.md)
- 상태: **통과(모터 전원·엔코더 없음).** 폰 명령 → HC-05 → USART6 → `BtParser` → `otmc_ctrl`이 보드에서 동작하고, 스톨 감지와 재시도(3회) 후 래치까지 시뮬레이션 설계대로 나왔다. 모터 구동, `R`(오류 해제) 시험, 엔코더 값은 아직. 커밋 해시: TODO(이 기록과 같은 커밋)

## 목표

PC 시뮬레이션으로 시험을 마친 알고리즘 모델 세 개(`BtParser`, `RpmMeas`, `otmc_ctrl`)를 하드웨어 블록(`USART6 Read`, 엔코더, PWM, GPIO)과 이어 **한 모델로 보드에 올리고**, 폰에서 보낸 명령이 제어기 출력까지 어떻게 나타나는지 USART2 로그로 확인한다. 모터 전원은 연결하지 않는다.

## 구성

| 구분 | 내용 |
| --- | --- |
| 입력 | `USART6 Read`(USART6, `uint8`, 길이 32, 블로킹 끔, 샘플 0.01 s) → `BtParser`, `Encoder_FL`(TIM3)/`Encoder_RR`(TIM2) `Count`(`uint32`) → `RpmMeas` |
| 제어 | `ctrl`(= `otmc_ctrl` 서브시스템). `vref` = 0, `control_state` = 0, `hb_ok` = 1, `init_done` = 1(CAN은 아직 상수) |
| 출력 | `duty` → `PWM_LR`(TIM1 CH1, CH2), `pwm_enable` → `STBY`(PB0), 방향 핀 4개 상수(`IN1` = 1, `IN2` = 0) |
| 로그 | USART2(115200 baud) 19바이트 프레임, 100 Hz: 헤더 170, `bt_cmd`, `bt_fault`, `pwm_enable`, `stop_cmd`, `duty`, `rx_len`, `target_rpm` × 10, `rpm_meas` × 10, `cnt_fl`, `cnt_rr` |
| 폰 | Serial Bluetooth Terminal(안드로이드), 매크로 반복(Send, Repeat Infinite, Delay 50 ms)으로 약 19 Hz 송신 |

## 문제와 해결

### 1. 빌드가 안 됨: 참조 모델 설정 불일치 3건

`otmc_ctrl`을 `Model` 블록으로 넣었더니 코드 생성 전에 설정 불일치 오류가 하나씩 나왔다.

![툴체인 불일치: otmc_top은 GNU Tools for STM32, otmc_ctrl은 자동](images/18-otmc-top-err1-toolchain.png)

1. **툴체인:** 최상위는 `GNU Tools for STM32`, `otmc_ctrl`은 자동 탐색. `otmc_ctrl`을 맞춤.

![시스템 타깃 파일 불일치: otmc_top은 ert, otmc_ctrl은 grt](images/18-otmc-top-err2-system-target.png)

2. **시스템 타깃 파일:** 최상위 `ert`, `otmc_ctrl` `grt`. `otmc_ctrl`을 `ert.tlc`로 바꿈. 그러자 `otmc_ctrl`은 빌드에 성공했다.

![The model is not set for Coder Target 오류, otmc_ctrl만 빌드됨](images/18-otmc-top-err3-coder-target.png)

3. **Coder Target:** `The model is not set for Coder Target`으로 최상위 빌드가 중단됨. 두 모델의 설정을 읽어 비교하니 `otmc_ctrl`은 Hardware board `None`, Production hardware `Intel x86-64 (Windows64)`, Coder Target 데이터 없음이고 `otmc_top`은 `STM32F4xx Based`, ARM Cortex-M이었다. 참조 모델마다 STM32 보드 설정과 CubeMX 연결을 맞추는 것은 번거로워서, **`ctrl`을 `Model` 블록이 아니라 서브시스템으로 바꿔서 해결**했다(`BtParser`, `RpmMeas`처럼). 대가는 원본 `otmc_ctrl.slx`와 연결이 끊긴 복사본이라는 점이다.

### 2. 폰 명령이 보드에 왔지만 `bt_cmd`가 0 그대로: 줄 끝 CR+LF

기준선(아무것도 안 보냄): 5초 503프레임(100.6개/초), 받은 바이트 9557 = 503 × 19(프레임 단위로 정확), `bt_fault` 모두 1, `bt_cmd`/`duty`/`target_rpm` 0, `pwm_enable` = 1, `stop_cmd` = 1(차트 `BT_Lost`로 추정).

![기준선: 5초 503프레임, bt_fault 모두 1, 값 모두 0](images/18-otmc-top-baseline-log.png)

폰에서 `$075D76`을 보냈더니 `rx_len` 합이 **9**였고 `bt_cmd`는 0 그대로였다. 보드에는 도착했지만 프레임이 버려졌다. 줄 끝이 `CR+LF`로 전송되어 `$075D76\r\n`(9바이트)이 되면 8번째 바이트가 `\r`이라 `BtParser`의 끝 문자 검사(`\n`)에서 불량 프레임이 된다.

![CR+LF 전송: rx_len 합 9, bt_cmd 0, bt_fault 계속 1](images/18-otmc-top-crlf-fail.png)

앱의 줄 끝을 `LF`만으로 바꾸니 `rx_len` 합 8, `bt_cmd` 75, `bt_fault`가 0인 프레임이 **정확히 30개**(0.3 s)였고 그 뒤 1로 돌아갔다(`bt_cmd`는 75 유지). 이것은 파서가 보드에서 설계대로 동작한다는 뜻이다.

![LF 전송: bt_cmd 75, bt_fault 0은 30프레임, target_rpm과 duty는 0 그대로](images/18-otmc-top-lf-single-frame.png)

### 3. 한 번 보낸 프레임으로는 `ctrl`이 안 움직임

위 LF 시험에서 `target_rpm`과 `duty`는 0 그대로였다. 원인은 설계 규칙이다. 끊긴 상태에서는 **속도 지령이 0일 때만 재개**하고, 프레임 한 번은 0.3 s 감시를 넘기지 못한다. 그래서 20 Hz로 계속 보내야 했다.

### 4. 폰 매크로 설정 실수

매크로 `D000`의 Value에 `$075D74`를 넣었다(속도 075에 속도 000의 체크섬 `74`). 이대로면 체크섬이 틀린 프레임이라 파서가 버린다. `$000D74`로 고치고 Delay를 0에서 50 ms로 바꿨다(0이면 쉬지 않고 보냄).

![매크로 편집 화면: Value가 $075D74(속도와 체크섬 불일치), Delay 0](images/18-otmc-top-macro-edit-wrong-value.jpg)

## 결과: 매크로 연속 송신 시험(30초 캡처)

폰 송신 순서(약 19 Hz, 간격 약 53 ms): `D000` → `D075` → `D030` → `D000` → `S`. 시간에 딱 맞추지 않았고 매크로 사이 공백은 0.7~3 s였다. 이 시험은 입력과 출력의 **순서와 관계**를 보는 것이라 눌러 넣는 시각이 정확하지 않아도 된다. 폰의 송신 로그와 보드 로그의 구간 길이(약 1.6, 3.3, 3.5, 3.4, 4.2 s)가 맞아서 같은 시도임을 확인했다.

| 시각(캡처 기준) | 로그에서 본 것 | 읽는 법 |
| --- | --- | --- |
| 0 ~ 0.75 s | `bt_fault` = 1, `stop` = 1 | 아무것도 안 온 상태(`BT_Lost`) |
| 1.0 s | `bt_fault` = 0, `stop` = 1 → 1.5 s에 `stop` = 0 | `D000` 도착으로 복구, 안정 0.5 s 뒤 `Drive` |
| 2.75 ~ 3.0 s | `bt_fault` = 1 (`stop` = 0) | 매크로 교체 공백. `Hold` 중 |
| 3.25 s | `bt_cmd` = 75, `duty` = 100, `target_rpm` 36.7 | `D075`로 즉시 복구, 목표가 오르기 시작 |
| 3.25 → 3.5 s | `target_rpm` 36.7 → 76.8 | 약 160 RPM/s(가속 한계 120 척도/s와 같음) |
| 3.75 s | `pwm_en` = 0, `stop` = 1, `duty` = 0 | **스톨 감지**(듀티 100인데 속도 0, 약 0.5 s) |
| 3.75 → 4.5 s | `target_rpm` 68.8 → 48.8 → 28.7 → 8.7 | 약 80 RPM/s 감속(감속 제한 설계값) |
| 5.75 s | `pwm_en` = 1, `duty` = 100 (3.75 s + 2 s) | **재시도 1** (`T_RETRY_WAIT` = 2 s) |
| 6.25 s | `pwm_en` = 0 | 스톨 2번째 |
| 8.25 s | `pwm_en` = 1, `target_rpm` 27.1 → 40 | **재시도 2**, `D030`이라 목표 40(= 30/120 × 160) |
| 8.75 s | `pwm_en` = 0 | 스톨 3번째 |
| 10.75 s | `pwm_en` = 1, `target_rpm` 22.3 → 40 | **재시도 3** |
| 11.25 s ~ 끝(30 s) | `pwm_en` = 0 그대로, `stop` = 1 | 4번째 스톨 → **`Fault_Latched`**(래치), 이후 `D000`·`S` 프레임에도 풀리지 않음 |

요약 숫자: 3004프레임(100.1개/초), `bt_cmd` 최대 75, `duty` 최대 100, `target_rpm` 최대 84.8, `rpm_meas` 최대 0, `cnt_fl`/`cnt_rr` 0, `rx_len` 합 2288 = 286프레임 × 8바이트, `pwm_enable` = 1인 프레임 515개.

이것은 [시뮬레이션 설계](05-mode-chart-redesign.md)(스톨 3번 복귀 후 4번째 래치)와 같다. 시뮬레이션 때는 이상적인 입력으로 확인한 것이고, 이번에는 **실제 UART 입력과 보드 타이밍에서 같은 결과**가 나왔다.

## 판단 근거

- **`target_rpm` 최대가 100이 아니라 84.8인 이유:** `D075`의 목표는 100 RPM(75/120 × 160)이지만 가속 한계 160 RPM/s로 오르는 중 스톨이 0.5 s에 감지되어 `stop_cmd`로 감속에 들어갔다. 도달 전에 내려간 것으로, 이상 동작이 아니다.
- **엔코더가 안 돌아서 일부러 스톨이 나는 시험:** 모터 없이 PWM 듀티가 높게 나오는 조건이 스톨 감지를 만족한다. 이것을 보드에서 스톨 경로를 확인하는 데 썼다.
- **보드 시험은 PC 시험과 다른 것을 확인한다:** UART 바이트 도착 형태(프레임이 두 스텝에 나뉘어 도착, 예: `rx_len` 5, 6, 8), 줄 끝 문자, 실제 100 Hz 타이밍, 블루투스 모듈 경로.

## 한계와 다음 단계

- 모터 전원과 엔코더 신호가 없다. `rpm_meas`, `cnt_fl`, `cnt_rr`은 모두 0이므로 **속도 피드백 루프는 보드에서 아직 확인 못 했다.**
- **`R`(오류 해제)로 래치가 풀리는지**는 아직 시험하지 않았다(`R` 매크로는 만들었다).
- `S`(정지) 구간은 래치 상태와 겹쳐 효과를 구분하지 못했다. 래치 해제 후 다시 시험한다.
- 시험 중 차트의 상태 이름은 로그에 없다(`pwm_en`, `stop`, `bt_fault`로 추정). 상태 번호를 로그에 넣으면 확인이 쉬워진다.
- 폰 앱의 정확한 버전과 `Delay` 설정의 허용 범위는 TODO.
- 다음: `R`로 래치 해제, 전원 체인과 TB6612 모터 1개 연결(방향·듀티·엔코더 부호), 전진 방향 레벨 확정.
