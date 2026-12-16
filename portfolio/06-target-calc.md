# 06. 목표 계산 블록 TargetCalc (BT 지령 + Vref 상한 → 목표 RPM)

- 날짜: 2026-11-04
- 모델: `models/target_calc.slx` (서브시스템 `TargetCalc`, 직접 제작)
- 관련 노트: [목표 계산 블록 단계별](../study-notes/제어/목표-계산-블록-단계별.md), [감속 제한과 관성 측정](../study-notes/제어/감속-제한과-관성-측정.md)
- 관련 문서: [주행 제어 구조](../docs/drive-control-design.md) 2~4장, 5-1장
- 이전 기록: [04 감속 제한](04-decel-rate-limiter.md), [05 mode_chart 재설계](05-mode-chart-redesign.md)
- 상태: **구현 완료, 시나리오 시험(시각별 17점) 통과. `mode_chart`, 속도 PID와의 연결은 [07](07-otmc-ctrl-integration.md)에서 완료**

## 목표

폰의 속도 지령(`bt_cmd`)과 라즈베리파이의 속도 제한(`vref`)으로 속도 PID의 설정값인 **목표 RPM**을 만든다. 2026-11-03에 정한 주행 방식을 블록으로 옮긴 것이다.

- 목표 = min(사용자 지령, Vref 상한). 사용자가 더 높게 지령해도 상한을 넘지 않는다.
- Vref를 받기 전에는 상한이 없고(120), **한 번 받으면 마지막 값이 상한으로 남는다**. `control_state = 0`이거나 CAN 하트비트가 끊겨도 새 값은 받지 않고 마지막 값을 유지한다.
- 차트가 내는 `stop_cmd`가 1이면 목표를 0으로 보내고, 04의 `Rate Limiter`가 2초에 걸쳐 서서히 정지시킨다.

## 구성

![TargetCalc 완성 다이어그램](images/44-target-calc-final-diagram.png)

*`TargetCalc` 서브시스템 전체. 위는 유효 판정(`valid`), 가운데는 상한 저장(`sw_cap`, `cap_prev`), 아래는 지령 선택(`sw_stop`) → `min` → `sat` → `Rate Limiter` → `to_rpm`.*

| 입력 포트 | 타입 | 뜻 |
| --- | --- | --- |
| 1 `bt_cmd` | double | 사용자 속도 지령 (0~120 척도) |
| 2 `vref` | uint8 | CAN의 속도 제한 (30/60/90/120) |
| 3 `control_state` | uint8 | 0 = 인식한 적 없음, 1 = Vref 유효 |
| 4 `hb_ok` | boolean | CAN 하트비트 정상 |
| 5 `stop_cmd` | boolean | 차트의 "감속 정지" 신호 |
| 출력 1 `target_rpm` | double | 목표 RPM |

| 블록 | 설정 |
| --- | --- |
| `vref_dbl` (`Data Type Conversion`) | 출력 `double` |
| `cs_is_1`, `vref_ge_30`, `vref_le_120` (`Compare To Constant`) | `== 1`, `>= 30`, `<= 120`, 출력 boolean |
| `valid` (`Logical Operator`) | AND, 입력 4개 (`hb_ok`, `cs_is_1`, `vref_ge_30`, `vref_le_120`) |
| `sw_cap` (`Switch`) | 기준 `u2 ~= 0`, `u1` = `vref_dbl`, `u2` = `valid`, `u3` = `cap_prev` |
| `cap_prev` (`Unit Delay`) | 초기 조건 **120**, 샘플 시간 -1 (저장본에서 확인) |
| `zero` (`Constant`), `sw_stop` (`Switch`) | 값 0, 기준 `u2 ~= 0`, `u1` = `zero`, `u2` = `stop_cmd`, `u3` = `bt_cmd` |
| `limit` (`MinMax`) | `min`, 입력 2개 (`sw_stop` 출력, `cap`) |
| `sat` (`Saturation`) | 상한 120, 하한 0 |
| `Rate Limiter` | 상승 **120**, 하강 **-60** 척도/s, 초기 조건 0 |
| `to_rpm` (`Gain`) | `160/120` (`RPM_MAX` 160은 임시값) |

![sat와 Rate Limiter 설정](images/49-target-calc-sat-ratelimiter-settings.png)

*`sat`(상한 120, 하한 0)와 `Rate Limiter`(상승 120, 하강 -60) 설정 창.*

솔버는 Fixed-step 0.01 s, 이산이다.

## 결과

### 1. 유효 판정(`valid`)의 단위 시험

임시 `Constant`로 입력을 주고 `Display`로 `valid`를 읽었다. `control_state` = 1, `vref` = 60은 고정하고 `hb_ok`만 바꿨다.

![hb_ok = 0이면 valid 0](images/47-target-calc-valid-0-test.png)

*`hb_ok` = 0 → `valid` = 0 (기대대로).*

![hb_ok = 1이면 valid 1](images/48-target-calc-valid-1-test.png)

*`hb_ok` = 1 → `valid` = 1 (기대대로).*

### 2. 상한 저장(`cap`)의 유지 시험

`vref_dbl`에 임시 `Constant 60`, `sw_cap`의 `u2`에 `Pulse Generator`(진폭 1, 주기 10 s, 폭 30%, 위상 지연 3 s → 3~6 s에만 1)를 연결하고 정지 시간 10 s로 시뮬레이션했다.

![sw_cap 출력 Scope](images/46-target-calc-cap-hold-scope.png)

*0~3 s에 120(초기값), 3 s에 60으로 바뀌고, 6 s에 `valid`가 0이 된 뒤에도 10 s까지 **60 유지**. "마지막 Vref가 상한으로 남는다"는 결정의 근거 화면이다. (왼쪽 `Step`은 이전 시험의 잔여 블록이고 연결돼 있지 않다.)*

### 3. 시나리오 시험 (`scripts/check_target_calc.m`, 17점)

`RPM_MAX` 160, 가속 120 척도/s, 감속 60 척도/s 조건에서 직접 만든 `TargetCalc`를 시험해 **`check_target_calc OK`**를 확인했다 (허용 오차 2.5 RPM). 일부만 발췌한다.

| 시각 (s) | 일어나는 일 | 기대 RPM | 실제 RPM |
| --- | --- | --- | --- |
| 2.5 | Vref 받기 전, 지령 120 → 상한 없음 | 160 | 160 |
| 6.5 | `vref` = 60 확정, 120 → 60 감속 | 120 | 119.2 |
| 11 | `hb_ok` = 0, 새 `vref` = 120 무시 | 80 | 80 |
| 13 | `control_state` = 0 무시 | 80 | 80 |
| 15 | `vref` = 0 (범위 밖) 무시 | 80 | 80 |
| 16.25 | `vref` = 120 유효, 가속 | 120 | 121.6 |
| 21.5 | `stop_cmd` = 1, 서서히 감속 | 40 | 39.2 |
| 22.5 | 정지 | 0 | 0 |
| 26 | `stop_cmd` = 0, 다시 가속 | 160 | 160 |

가속·감속 도중 1~2 RPM 차이는 고정 스텝 0.01 s의 이산화 때문이다.

## 문제와 해결

### 증상. 2단계 시험에서 `Display`가 계속 0

![고치기 전 시험 화면](images/45-target-calc-cap-test-before-fix.png)

*`sw_cap`에 `Step`(초기값 1 → 5 s에 0)을 `u2`로 연결한 첫 시험. `Display`는 0이다. 이 화면은 **의미 있는 시험이 아니었다**.*

- **원인(두 가지):** (1) 서브시스템 안의 `vref` 입력 포트가 바깥에 연결돼 있지 않아 `vref_dbl`이 항상 0이었다. (2) `Step`의 초기값이 1이라 처음부터 `u1`(= `vref_dbl` = 0) 쪽이 나가서, 시작값 120이 보이지 않았다.
- **해결:** `vref_dbl` 입력에 임시 `Constant 60`을 연결하고, `Step`을 `Pulse Generator`(0 → 1 → 0)로 바꿨다. 그러자 위 결과 2의 120 → 60 → 60 유지 그래프가 나왔다.
- **교훈:** `Display`가 0일 때 로직을 의심하기 전에, 입력이 실제로 값을 주고 있는지부터 확인한다. 시험 입력은 "처음 상태"와 "바뀐 뒤 상태"를 둘 다 볼 수 있게 설계한다.
- TODO: 위 원인은 화면 구성(연결이 없는 `vref` 포트, `Step` 초기값)에서 추론한 것이다. 같은 화면을 직접 재현하지는 않았다.

## 판단 근거

- **상한을 `Switch` + `Unit Delay`로 저장:** 새 값이 유효할 때만 갱신하고 아니면 이전 값을 되돌려 보내는 구조라, "한 번 인식하면 항상 상한이 있다"와 "CAN이 끊기면 마지막 값 유지"가 별도 분기 없이 한 곳에서 해결된다. 초기값 120(= `SPEED_MAX`)은 "Vref를 받기 전엔 상한 없음"을 뜻한다.
- **유효 조건을 3개(하트비트, `control_state` = 1, 30\~120)로:** CAN에서 온 값은 믿을 수 없어 새 상한은 확실할 때만 받는다. 범위 밖 값(0이나 130)을 받아 상한이 0이 되어 차가 못 가는 사고를 막는다.
- **`stop_cmd`를 상한 계산보다 먼저 적용:** 정지는 항상 우선이다. 목표를 0으로 보내고, 감속은 04의 `Rate Limiter`가 맡는다.
- **`Rate Limiter`를 `sat` 뒤, 단위 변환 앞에:** 척도 0\~120에서 한 번에 처리하고, 마지막에 `Gain`으로 RPM으로 바꾼다. `RPM_MAX`를 바꿔도 가감속 제한(척도/s)이 그대로다. 하강 -60 척도/s는 04에서 정한 최고 속도 2초 정지(80 RPM/s)와 같다.

## 한계와 다음 단계

- `RPM_MAX` 160은 임시값이다. 부하 상태 실측으로 정한 뒤 `Gain`을 고친다.
- 숫자(120, 160, 120/-60, 30~120)가 블록에 직접 들어 있다. 데이터 사전 매개변수로 옮길지 결정이 남았다 (`docs/todo.md`).
- `double` 기준이다. 코드 생성 전에 `single`로 통일한다.
- 아직 `mode_chart`(`stop_cmd`), 속도 PID와 합쳐서 시험하지 않았다. 다음은 `otmc_ctrl.slx`로 합치는 일이다.
- `hb_ok`(CAN 하트비트 판정)와 BT 속도 지령의 0.3 s 감지는 이 블록 밖에서 만든다.
- TODO: 이 시험의 입력 시퀀스와 허용 오차는 스크립트의 것이다. 실제 CAN, BT 입력 패턴으로는 실물에서 확인해야 한다.
- 재현: `models/target_calc.slx`, `scripts/check_target_calc.m`, git 커밋 `9d35043`.
