# 07. 알고리즘 모델 otmc_ctrl 통합 (mode_chart + TargetCalc + 속도 PID + PWM 차단)

- 날짜: 2026-11-05
- 모델: `models/otmc_ctrl.slx` (직접 제작)
- 시험: `scripts/check_otmc_ctrl.m` (시나리오 30 s, 13개 시각 점검 + `duty` 단언)
- 관련 노트: [otmc_ctrl 합치기 단계별](../study-notes/제어/otmc_ctrl-합치기-단계별.md)
- 관련 문서: [주행 제어 구조](../docs/drive-control-design.md)
- 이전 기록: [03 Stateflow](03-stateflow-mode-chart.md), [05 mode_chart 재설계](05-mode-chart-redesign.md), [06 TargetCalc](06-target-calc.md)
- 상태: **통합 완료, 시나리오 시험 통과(`check_otmc_ctrl OK`). 가상 모터 기준. 실물·코드 생성은 `otmc_top`으로 [18](18-otmc-top-board-test.md), [21](21-closed-loop-first-drive.md)에서 확인**

## 목표

따로 만들어 시험한 세 부분(모드 차트, 목표 계산, 속도 PID)을 **하드웨어와 무관한 알고리즘 전용 모델 하나**로 합친다. 입력(센서·통신 결과)과 출력(모터 지령)만 루트 포트로 두면, 나중에 CAN·UART·엔코더·PWM 쪽 코드를 붙이거나 코드를 생성하기 쉽다. 합치면서 새로 생기는 요구는 하나다.

- `pwm_enable`이 0이면(스톨, 폴트) PWM을 **즉시** 끊고, 그동안 PID 적분기가 쌓이지 않게 리셋한다. 다시 켜질 때 튀지 않게 하려는 것이다.

## 구성

![otmc_ctrl 완성 다이어그램](images/50-otmc-ctrl-final-diagram.png)

*루트 입력 9개, 출력 4개. 위: `TargetCalc` → `err` → `PID Controller` → `gate` → `duty`. 아래: `Chart`(`pwm_enable`, `stop_cmd`). `Chart`의 `pwm_enable`은 세 곳(루트 출력, `not_en` → PID 리셋, `gate` 조건)으로 나가고, `stop_cmd`는 `TargetCalc`와 루트 출력으로 나간다.*

| 구분 | 이름 | 타입 | 뜻 |
| --- | --- | --- | --- |
| 입력 1 | `bt_cmd` | double | 폰 속도 지령 (0~120 연속) |
| 입력 2 | `vref` | uint8 | 라즈베리파이 속도 제한 (30/60/90/120) |
| 입력 3 | `control_state` | uint8 | 0 = 인식한 적 없음, 1 = `vref` 유효 |
| 입력 4 | `hb_ok` | boolean | CAN 하트비트 정상 |
| 입력 5 | `init_done` | boolean | 초기화 완료 |
| 입력 6 | `bt_fault` | boolean | BT 끊김 |
| 입력 7 | `stall` | boolean | 스톨 감지 |
| 입력 8 | `reset_cmd` | boolean | 수동 리셋 (차트가 상승 에지로 읽음) |
| 입력 9 | `rpm_meas` | double | 엔코더 바퀴 RPM |
| 출력 1 | `duty` | double | 모터 PWM 듀티 (0~100 %) |
| 출력 2 | `target_rpm` | double | 속도 목표 (시험·로그용) |
| 출력 3 | `pwm_enable` | boolean | false = PWM 즉시 차단 |
| 출력 4 | `stop_cmd` | boolean | true = 서서히 감속해 정지 |

| 블록 | 설정 |
| --- | --- |
| 솔버 | Fixed-step 0.01 s, 이산 |
| `Chart` | `mode_chart.slx`에서 복사 (상태 8개, 전이 14개) |
| `bt_cmd_zero` (`Compare To Constant`) | `<= 1`, 출력 boolean (확정, 2026-11-05) |
| `TargetCalc` | `target_calc.slx`에서 복사 |
| `err` (`Sum`) | `+-` (목표 − 측정) |
| `PID Controller` | Discrete, 병렬, P=5, I=20, D=0, N=100, 샘플 시간 -1, 출력 0~100, 안티와인드업 `clamping`, **외부 재설정 `level`** |
| `not_en` (`Logical Operator`) | NOT, `pwm_enable` → PID 리셋 |
| `gate` (`Switch`) | 기준 `u2 ~= 0`, `u1` = PID 출력, `u2` = `pwm_enable`, `u3` = `zero` (0) |

![PID 기본 설정](images/52-otmc-ctrl-pid-basic-settings.webp)

*`PID Controller` 기본 탭: P=5, I=20, D=0, N=100, 이산시간, 샘플 시간 -1. (같은 화면에 `TargetCalc`, `err` 연결도 보인다.)*

![PID 외부 재설정 설정](images/51-otmc-ctrl-pid-reset-settings.png)

*`PID Controller` 초기화 탭: 외부 재설정 `수준`(= `level`). `pwm_enable` = 0인 동안 계속 리셋을 걸기 위해 에지 방식이 아니라 레벨 방식을 골랐다.*

## 결과

`scripts/check_otmc_ctrl.m`이 `otmc_ctrl.slx`를 Model block으로 불러, 입력 시나리오(T = 30 s)를 주고 시각별 값을 단언한다. 가상 모터는 `Discrete Transfer Fcn`(K = 1.6, τ = 0.2, 임시값)이다. 결과는 **`check_otmc_ctrl OK`**(목표 허용 오차 2.5 RPM, 측정 4 RPM).

| 시각 (s) | 일어나는 일 | 목표 RPM (기대 → 실제) | 측정 RPM | `pwm_enable` |
| --- | --- | --- | --- | --- |
| 0.05 | `Init` | 0 → 0 | 0 | 0 |
| 0.5 | `init_done` 이후 `Drive`, 지령 없음 | 0 → 0 | 0 | 1 |
| 4.5 | `bt_cmd` = 90, Vref 아직 없음 | 120 → 120 | 120 | 1 |
| 7 | `vref` = 60 확정, 상한 60 | 80 → 80 | 80.001 | 1 |
| 12.5 | `bt_fault`(12 s) 직후 `Hold` | 80 → 80 | 80 | 1 |
| 13.5 | `Decel` 진행 | 40 → 39.2 | 41.6 | 1 |
| 14.5 | 정지 | 0 → 0 | 0.72 | 1 |
| 20.5 | 지령 복귀(19 s), 상한 60 유지 | 80 → 80 | 79.98 | 1 |
| 22.05 | 스톨(22 s) → PWM 차단 | (기대 없음) 75.2 | 62.3 | **0** |
| 23.5 | 스톨 후 `Safe_Stop` 대기 중 | (기대 없음) 0 | 0.04 | **0** |
| 27 | 복귀 후 다시 주행 | 80 → 80 | 80 | 1 |

스크립트는 추가로 **스톨 중(22.05, 23.5 s) `duty` = 0**, 정상 주행(20.5 s) `duty` > 20을 단언한다. `pwm_enable` = 0과 PID 리셋이 함께 동작한다는 뜻이다.

- 목표 40 → 39.2 같은 1 RPM 안팎의 차이는 고정 스텝 0.01 s의 이산화와 `Rate Limiter`의 경사 때문이다.
- 22.05 s의 목표 75.2는 스톨 0.05 s 뒤 `stop_cmd`가 켜져 `Rate Limiter`가 80에서 60 척도/s(80 RPM/s)로 내려가기 시작한 값이다(80 − 80 × 0.05 = 76과 거의 같음). 스톨이어도 PWM은 `pwm_enable` = 0으로 이미 차단돼 있어 `duty`는 0이다. 즉 목표 계산은 감속 경사를 계속 내고, 차단은 그것과 별개로 `gate`가 한다.
- TODO: Scope 그래프 캡처는 아직 없다. 위 값은 스크립트의 출력이다.

## 문제와 해결

### 기준 구현 시험의 기대값 오류 (스크립트 작성 단계)

- **증상:** 첫 실행에서 0.5 s의 `pwm_enable` 기대가 0이었는데 실제는 1이어서 단언이 실패했다.
- **원인:** `init_done`이 0.1 s에 이미 1이 되어, 0.5 s에는 차트가 `Drive`에 있다. 기대값을 잘못 적었던 것이다 (모델 오류가 아님).
- **해결:** 0.5 s의 기대를 1로 고치고, `Init` 상태를 보는 0.05 s 행을 추가했다.
- **교훈:** 기대값은 모델이 아니라 요구(시퀀스)에서 도출해야 한다. 시험이 실패하면 모델과 기대값 중 어느 쪽이 틀렸는지부터 따진다.
- TODO: 이 실패는 근호 님이 직접 만든 모델이 아니라 기준 구현으로 낸 것이다. 직접 만든 모델의 실패 화면은 없다.

## 판단 근거

- **복사 붙여넣기로 합치고, 합친 뒤에는 `otmc_ctrl`을 원본으로 삼기 (2026-11-05):** `mode_chart.slx`와 `target_calc.slx`는 단위 시험용 스냅샷으로 두고 더 고치지 않는다. 비교한 선택지는 라이브러리 링크(링크된 안을 못 고침), 모델 참조(부품별 코드 생성에 유리하나 포트가 있는 별도 모델이 필요)이다. 둘 다 이미 시험이 끝난 부품을 합치는 지금은 과하고, 코드 생성·팀 통합 단계에서 필요해지면 `Chart`를 모델 참조로 분리한다.
- **PWM 차단을 `Switch`로:** `pwm_enable`이 0이면 PID 출력 대신 0을 낸다. 감속(`stop_cmd`)과 달리 PID를 거치지 않으므로 **한 스텝 안에** 끊긴다. 스톨은 서서히 줄일 이유가 없다.
- **PID 외부 리셋을 `level`로:** `pwm_enable` = 0인 동안 적분이 쌓이지 않게 계속 리셋한다. 에지 방식은 리셋 순간에만 동작해서, 차단 중에 오차가 남으면 다시 쌓인다.
- **`bt_cmd_zero`를 `bt_cmd <= 1`로:** BT 지령이 연속 값이라 "정확히 0"은 슬라이더 잡음에서 안 맞는다. 1 척도 이하를 0으로 본다. 실제 슬라이더 값을 본 뒤 조정한다.
- **입출력을 루트 포트로 정리:** 하드웨어 쪽(엔코더 → RPM, CAN, UART, 스톨 감지)은 이 모델 밖에서 만들어 붙인다.

## 한계와 다음 단계

- 가상 모터(K = 1.6, τ = 0.2)와 `RPM_MAX` 160은 임시값이다. 실물 측정으로 바꾼다.
- 스톨 감지(`stall` 입력을 만드는 로직)는 아직 설계도 시작하지 않았다.
- `hb_ok`, `bt_fault`의 타임아웃 판정, 엔코더 → RPM 계산도 모델 밖에서 아직 없다.
- 듀티를 모터 4개에 어떻게 나눌지 미정이다 (지금은 속도 루프 하나).
- `double` 기준이다. 코드 생성 전에 `single`로 통일하고 상수를 데이터 사전 매개변수로 옮긴다.
- 합친 `otmc_ctrl`을 Embedded Coder로 빌드하고 MISRA 점검하는 일, F446RE에서 PWM·Encoder·CAN 블록 빌드 확인은 USB 케이블 도착 후다.
- 재현: `models/otmc_ctrl.slx`, `scripts/check_otmc_ctrl.m`, git 커밋 `0f3f4cd`.
