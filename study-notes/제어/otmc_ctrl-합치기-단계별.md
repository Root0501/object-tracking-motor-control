---
title: otmc_ctrl 합치기 단계별 안내 (mode_chart + TargetCalc + 속도 PID)
date: 2026-11-05
tags: [control, simulink, integration, how-to, codegen-prep]
---

# `otmc_ctrl` 합치기 단계별 안내

지금까지 따로 만든 세 블록을 알고리즘 전용 모델 `models/otmc_ctrl.slx` 하나로 합친다. 루트에는 `Inport`와 `Outport`만 두고 가상 모터는 넣지 않는다(코드 생성 때 이 모델만 쓰기 위해). 가상 모터와 시험 신호는 시험 스크립트가 만든다.

**이 구조는 미리 새 모델에 만들어 시나리오 12점으로 시험했고 통과했다** (`scripts/check_otmc_ctrl.m`, `check_otmc_ctrl OK`). 직접 만든 모델은 같은 스크립트로 확인한다.

## 구조

```
bt_cmd ──┬─► bt_cmd_zero (<= 1) ─┐
init_done, bt_fault, stall, reset_cmd ─► Chart ─► pwm_enable ─┬─► not_en ─► PID의 reset
                                              └─► stop_cmd ─► TargetCalc ─► target_rpm ─► err(+,−) ─► PID ─► gate(pwm_enable ? PID : 0) ─► duty
bt_cmd, vref, control_state, hb_ok ───────────────► TargetCalc          rpm_meas ───────────────┘
```

- `Chart`는 `mode_chart.slx`의 차트, `TargetCalc`는 `target_calc.slx`의 서브시스템을 **복사**해서 쓴다.
- 속도 PID는 `motor_pid.slx`의 `PID Controller`와 같은 설정(P=5, I=20, D=0, N=100, 출력 0~100, 안티와인드업 clamping)에 **외부 리셋**만 더한다.
- `motor_pid.slx`의 `Step`, `Add`, `Rate Limiter`는 가져오지 않는다. 같은 일을 `TargetCalc` 안의 `Rate Limiter`(+120, −60 척도/s)가 이미 한다.
- `pwm_enable`이 0이면 `gate`가 PID 출력 대신 0을 내보내 **PWM을 즉시 차단**하고, 동시에 PID의 적분기를 리셋한다(`pwm_enable`이 0인 동안 `not_en` = 1이 리셋 입력으로 간다). 다시 켜질 때 쌓인 적분이 없다.

## 포트 (번호 순서 그대로)

| 입력 | 타입 | 뜻 |
| --- | --- | --- |
| 1 `bt_cmd` | double | BT 속도 지령 (0~120 척도, 연속 값) |
| 2 `vref` | uint8 | CAN 속도 제한 |
| 3 `control_state` | uint8 | 0 = 인식한 적 없음, 1 = Vref 유효 |
| 4 `hb_ok` | boolean | CAN 하트비트 정상 |
| 5 `init_done` | boolean | 초기화 끝 |
| 6 `bt_fault` | boolean | BT 끊김(0.3 s 감지가 끝난 플래그) |
| 7 `stall` | boolean | 스톨 감지 |
| 8 `reset_cmd` | boolean | 수동 리셋 (차트 안에서 상승 에지로 읽음) |
| 9 `rpm_meas` | double | 엔코더에서 계산한 바퀴 RPM |

| 출력 | 타입 | 뜻 |
| --- | --- | --- |
| 1 `duty` | double | PWM 듀티 (0~100) |
| 2 `target_rpm` | double | 목표 RPM (시험·로그용) |
| 3 `pwm_enable` | boolean | PWM 허용 |
| 4 `stop_cmd` | boolean | 감속 정지 신호 (시험·로그용) |

## 입출력의 뜻 (누가 주고, 어떤 값이 들어오고 나가나)

시뮬레이션에서는 시험 스크립트가 입력을 대신 준다. 아래 "실제로 주는 곳"은 하드웨어를 연결했을 때의 출처이다.

| 입력 | 뜻 | 들어오는 값 | 실제로 주는 곳 |
| --- | --- | --- | --- |
| `bt_cmd` | 사용자가 폰에서 지령한 속도 | 0~120 **척도**의 연속 값. 0 = 정지, 120 = 최대(`RPM_MAX`로 환산). `RPM_MAX`와 무관한 고정 척도 | 폰 앱 → HC-05 → UART 수신 코드. 끊김 중(`Hold`)에는 수신 코드가 마지막 값을 계속 준다 |
| `vref` | 라즈베리파이가 인식한 속도 제한 | 30, 60, 90, 120 중 하나(`uint8`). 범위 밖(0이나 130 등)이면 `TargetCalc`가 무시 | 라즈베리파이 → CAN |
| `control_state` | 표지판 인식 상태 | 0 = 인식한 적 없음, 1 = `vref` 유효. 1 → 0으로는 안 보냄(와도 마지막 Vref 유지) | 라즈베리파이 → CAN |
| `hb_ok` | CAN 하트비트(라즈베리파이의 생존 신호)가 최근에 왔나 | true = 정상, false = 두절. 두절이면 새 `vref`를 무시하고 마지막 값을 상한으로 유지 | CAN 수신 코드(타임아웃으로 판정) |
| `init_done` | 초기화(PWM, 엔코더, UART, CAN)가 끝났나 | false → true로 한 번 바뀜. true가 되면 `Init` → `Drive` | 부팅 코드 |
| `bt_fault` | BT가 끊겼나 | true = 끊김. `STATE` 핀이 Low이거나 속도 지령이 0.3 s 안 올 때 true. true가 되면 `Drive` → `BT_Lost` | BT 수신 코드(감지는 차트 밖에서) |
| `stall` | 스톨(모터가 못 도는 상태) 감지 | true = 스톨. "듀티는 높은데 엔코더 속도가 0인 상태가 일정 시간(0.5 s 가정)" 이어질 때. **이 감지 블록은 아직 안 만들었다** | 스톨 감지 로직(todo) |
| `reset_cmd` | 래치(`Fault_Latched`)를 푸는 수동 리셋 | true로 **바뀌는 순간(상승 에지)**에만 읽음. 버튼 B1을 쓸지 BT 명령을 쓸지는 미정 | 버튼 또는 BT 명령 |
| `rpm_meas` | 지금 바퀴가 실제로 도는 속도 | 바퀴 RPM(출력축 기준, 양수). 목표 RPM과 같은 단위 | 엔코더 → 타이머 → RPM 계산 |

| 출력 | 뜻 | 나가는 값 | 쓰는 곳 |
| --- | --- | --- | --- |
| `duty` | 모터에 줄 전력 | 0~100(%). `pwm_enable`이 false이면 **항상 0**. 지금은 속도 루프 하나라 값이 하나이고, 4모터에 나누는 방법은 아직 정하지 않았다 | TB6612FNG의 PWM 입력(타이머 PWM 출력) |
| `target_rpm` | 속도 PID가 따라가려는 목표 | 0~160 RPM(`RPM_MAX` 160은 임시). `min(BT 지령, Vref 상한)`에 감속·가속 제한을 거친 값 | 시험과 로그용으로 밖에도 냄 |
| `pwm_enable` | PWM을 켜도 되나 | true = 허용(`Drive`, `BT_Lost`), false = **즉시 차단**(`Init`, `Safe_Stop`, `Fault_Latched`) | PWM 출력 차단. 하드웨어에서 `STBY` 핀을 쓸지 타이머 출력을 끌지는 미정 |
| `stop_cmd` | "서서히 감속해서 정지하라"는 신호 | true일 때(`Init`, `Safe_Stop`, `Fault_Latched`, `BT_Lost`의 `Decel`) `TargetCalc`가 지령을 0으로 만들어 감속 제한이 2 s에 걸쳐 정지시킴 | 안에서는 `TargetCalc`가 쓰고, 시험과 로그용으로 밖에도 냄 |

**`pwm_enable`과 `stop_cmd`의 차이:** `stop_cmd`는 서서히 줄이는 것(BT 두절), `pwm_enable`은 즉시 끊는 것(스톨). 그래서 따로 둔다.

## 블록과 설정

| 이름 | 블록 | 설정 |
| --- | --- | --- |
| 입력 9개, 출력 4개 | `In1`, `Out1` | 위 표의 포트 번호, 이름, 데이터 타입 (Signal Attributes 탭) |
| `bt_cmd_zero` | `Compare To Constant` | `<= 1`, 출력 boolean. **1은 확정(2026-11-05)**. 연속 값 지령에서 "0"을 정확히 0이 아니라 작은 값으로 본다. 실제 슬라이더 값을 본 뒤 바꾸려면 여기만 고치면 된다 |
| `Chart` | `mode_chart.slx`에서 복사 | 입력 순서 `init_done`, `bt_fault`, `stall`, `reset_cmd`, `bt_cmd_zero`, 출력 순서 `pwm_enable`, `stop_cmd` |
| `TargetCalc` | `target_calc.slx`에서 복사 | 입력 순서 `bt_cmd`, `vref`, `control_state`, `hb_ok`, `stop_cmd` |
| `err` | `Sum` | `+-` (목표 − 측정) |
| `PID` | `PID Controller` (`motor_pid.slx`에서 복사해도 된다) | Discrete-time, P=5, I=20, D=0, N=100, 출력 제한 0~100, 안티와인드업 `clamping`, **외부 리셋 `level`** (리셋 포트가 생긴다) |
| `not_en` | `Logical Operator` | `NOT` |
| `zero` | `Constant` | 값 `0` |
| `gate` | `Switch` | 기준 `u2 ~= 0`, `u1` = PID 출력, `u2` = `pwm_enable`, `u3` = `zero` |

솔버는 Fixed-step, discrete, 스텝 `0.01`. `Chart`는 복사하면 이산 0.01 s 설정이 같이 따라온다.

## 단계

### 0단계. 새 모델과 솔버

`models/otmc_ctrl.slx`를 새로 만들어 프로젝트에 추가하고 솔버를 Fixed-step, discrete, 스텝 `0.01`로 설정한다.

### 1단계. 입출력 포트

`In1` 9개와 `Out1` 4개를 위 표의 번호, 이름, 데이터 타입으로 만든다. 번호는 `In1`을 더블클릭해서 Main 탭의 Port number, 타입은 Signal Attributes 탭의 Data type이다.

**확인:** 모델을 저장하고 `Ctrl+D`(모델 업데이트)로 오류 없이 지나간다. 연결이 없는 포트 경고는 나와도 된다.

### 2단계. 차트와 `bt_cmd_zero`

1. `mode_chart.slx`를 열어 `Chart` 블록을 복사(Ctrl+C)해서 `otmc_ctrl.slx`에 붙인다(Ctrl+V).
2. `bt_cmd_zero`(`Compare To Constant`, `<= 1`)를 만들어 `bt_cmd`를 연결하고, 출력을 `Chart`의 5번 입력에 넣는다.
3. `init_done`, `bt_fault`, `stall`, `reset_cmd`를 `Chart`의 1~4번 입력에 연결한다.

**확인:** `Chart`의 입력 포트 이름이 `init_done`, `bt_fault`, `stall`, `reset_cmd`, `bt_cmd_zero` 순이고 출력이 `pwm_enable`, `stop_cmd` 순인지 본다. 순서가 다르면 연결이 어긋난다.

### 3단계. `TargetCalc`

1. `target_calc.slx`의 `TargetCalc` 서브시스템을 복사해서 붙인다.
2. `bt_cmd`, `vref`, `control_state`, `hb_ok`를 1~4번 입력에 연결하고, `Chart`의 `stop_cmd`(출력 2번)를 5번 입력에 연결한다.

**확인:** `TargetCalc`의 출력(`target_rpm`)이 아직 연결되지 않아도 된다.

### 4단계. 속도 PID

1. `err`(`Sum`, `+-`)의 `+`에 `TargetCalc` 출력, `-`에 `rpm_meas`를 연결한다.
2. `PID Controller`를 넣는다(`motor_pid.slx`에서 복사하면 설정이 같다). 외부 리셋을 `level`로 바꾸면 리셋 입력 포트가 생긴다.
3. `err` → PID 입력.

**확인:** PID 설정 창에서 P=5, I=20, D=0, 제한 0~100, 안티와인드업 clamping, 외부 리셋 level.

### 5단계. PWM 차단과 PID 리셋

1. `not_en`(`NOT`)에 `Chart`의 `pwm_enable`을 넣고, 출력을 PID의 리셋 포트에 연결한다.
2. `gate`(`Switch`, 기준 `u2 ~= 0`)의 `u1`에 PID 출력, `u2`에 `pwm_enable`, `u3`에 `zero`(0)를 연결한다.

**확인:** `pwm_enable`이 1이면 `gate`가 PID 출력, 0이면 0을 내보낸다.

### 6단계. 출력과 시험

`gate` 출력을 `duty`, `TargetCalc` 출력을 `target_rpm`, `Chart`의 `pwm_enable`, `stop_cmd`를 `pwm_enable`, `stop_cmd` 출력에 연결하고 저장한다. 그다음 명령 창에서 실행한다.

```matlab
run('scripts/check_otmc_ctrl.m')
```

`check_otmc_ctrl OK`가 나오면 통과이다. 스크립트는 `otmc_ctrl.slx`를 `Model` 블록으로 불러와 가상 모터(K=1.6, τ=0.2, 임시)와 시험 신호를 붙여 시험한다. 출력의 첫 줄 "시험 대상"이 `models/otmc_ctrl.slx`인지 확인한다.

**시나리오와 기대값** (`RPM_MAX` 160, 상한 전: 지령 90 → 120 RPM)

| 시각 (s) | 입력 변화 | 일어나는 일 | 기대 `target_rpm` | 기대 `pwm_enable` |
| --- | --- | --- | --- | --- |
| 0.05 | `init_done` 전 | `Init`, PWM 차단 | 0 | 0 |
| 0.5 | 0.1 s에 `init_done` = 1 | `Drive`, 지령은 아직 0 | 0 | 1 |
| 4.5 | 1 s에 `bt_cmd` = 90 | Vref 받기 전이라 상한 없음 | 120 | 1 |
| 7 | 5 s에 `vref` = 60, `control_state` = 1 | 상한 60 | 80 | 1 |
| 9.5 | 8~8.6 s `bt_fault` | `Hold` 안에 복구, 속도 그대로 | 80 | 1 |
| 12.5 | 12 s `bt_fault` 시작 | `Hold` (지령 유지) | 80 | 1 |
| 13.5 | | 13 s `Decel`, 감속 중 | 40 | 1 |
| 14.5 | | 정지 | 0 | 1 |
| 18 | 16 s 복구, 17 s `bt_cmd` = 0 | `Recovering` → `Drive` | 0 | 1 |
| 20.5 | 19 s `bt_cmd` = 90 | 상한 60 | 80 | 1 |
| 22.05, 23.5 | 22 s `stall` 펄스 | `Safe_Stop`, **`duty` = 0** | (감속 중) | 0 |
| 27 | | 24.2 s 복귀 후 다시 80 | 80 | 1 |

`target_rpm`은 2.5 RPM, 모터 `rpm`은 4 RPM 안이면 통과로 본다. 그리고 `duty`가 스톨 중(22.05 s, 23.5 s)에 0이고 정상 주행(20.5 s)에 20보다 큰지도 확인한다.

## 막히기 쉬운 곳

- `Chart`나 `TargetCalc`의 입력 순서가 다르면 신호가 엉뚱한 포트로 들어간다. 위 표대로 번호를 확인한다.
- PID의 외부 리셋을 켜지 않으면 리셋 포트가 없다. `level`을 고른다.
- `Switch` 기준은 `u2 ~= 0`으로 둔다. `u1`은 참일 때 나가는 값이라 PID 출력이다.
- `Chart`를 복사하면 원본(`mode_chart.slx`)과 별개의 사본이 된다. 이후 차트를 고치면 `otmc_ctrl.slx`의 사본도 따로 고쳐야 한다(통합 뒤에는 `otmc_ctrl.slx`의 차트를 기준으로 삼는다).
- 모델 업데이트에서 "대수 루프" 오류가 나면 `rpm_meas` 경로(시험 모델의 가상 모터가 한 스텝 지연을 만든다)를 확인한다. `otmc_ctrl.slx` 안에서는 루프가 생기지 않는다.

## 끝나면

1. 저장하고 "커밋해"라고 한다. 포트폴리오 07에 기록한다.
2. 다음은 코드 생성 전 변경이다: `double` → `single`, 데이터 타입 명시, 상수를 데이터 사전 매개변수로 ([[목표-계산-블록-단계별]], `docs/codegen-rtos-misra.md`).

## 관련

- [[목표-계산-블록-단계별]], [[mode_chart-재설계-단계별]], [[PID-피드백-루프-만들기]], [[감속-제한과-관성-측정]]
- 정답 스크립트: `scripts/check_otmc_ctrl.m` (모델이 없으면 기준 구현을 만들어 시험)
