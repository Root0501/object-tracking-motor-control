# 05. mode_chart 재설계 (Drive, BT_Lost: Hold → Decel → Recovering)

- 날짜: 2026-11-03
- 모델: `models/mode_chart.slx`
- 관련 노트: [mode_chart 재설계 단계별](../study-notes/Stateflow/mode_chart-재설계-단계별.md), [전이 라벨과 약어](../study-notes/Stateflow/전이-라벨과-약어.md), [래치와 고정 상태](../study-notes/안전/래치-고정-상태.md)
- 관련 문서: [주행 제어 구조](../docs/drive-control-design.md) 3-1장, 5장
- 이전 기록: [03 Stateflow 모드 차트](03-stateflow-mode-chart.md), [04 감속 제한](04-decel-rate-limiter.md)
- 상태: **재설계 완료. 복사본에서 시나리오 5개 단언 통과. 목표 계산 블록과의 연결은 [07](07-otmc-ctrl-integration.md)에서 완료**

## 목표

폰 블루투스 조종에 라즈베리파이의 속도 상한을 얹는 새 주행 방식을 차트로 옮긴다. 03의 차트는 "통신이 끊기면 정지"와 `target_rpm` 출력 방식이었는데, 새 방식은 다음과 같다.

- BT가 끊기면(0.3 s 감지) 마지막 지령을 **1 s 유지**(`Hold`)하고, 안 돌아오면 **감속 정지**(`Decel`, 04의 감속 제한이 2초 안에 정지시킴)
- 스톨은 **즉시 PWM 차단**(감속 제한을 거치지 않음)하고 03의 복귀, 래치 로직은 유지
- 목표 속도 계산은 차트 밖으로 빼고, 차트는 모드 신호(`stop_cmd`, `pwm_enable`)만 낸다

## 구성

![재설계한 차트](images/39-mode-chart-redesigned.webp)

| 상태 | 액션 |
| --- | --- |
| `Init` | `entry: pwm_enable = false; stop_cmd = true; retry_cnt = 0;` |
| `Drive` (구 `Run`) | `entry: pwm_enable = true; stop_cmd = false;`, `on after(T_OK_RESET, sec): retry_cnt = 0;` |
| `Safe_Stop` | `entry: pwm_enable = false; stop_cmd = true; retry_cnt = retry_cnt + 1;` |
| `Fault_Latched` | `entry: pwm_enable = false; stop_cmd = true;` |
| `BT_Lost` (구 `Comm_Stop`) > `Hold`, `Decel`, `Recovering` | `Decel`만 `entry: stop_cmd = true;` |

| 전이 | 라벨 |
| --- | --- |
| `Init → Drive` | `[init_done]` |
| `Drive → Safe_Stop` | `[stall]` |
| `Drive → BT_Lost` | `[bt_fault && ~stall]` |
| `BT_Lost → Safe_Stop` (상위 상태에서 출발, 안의 모든 상태에 적용) | `[stall]` |
| `Hold → Decel` | `after(T_BT_HOLD, sec)` |
| `Hold → Drive` | `[~bt_fault]` |
| `Decel → Recovering` | `[~bt_fault && bt_cmd_zero]` |
| `Recovering → Decel` | `[bt_fault \|\| ~bt_cmd_zero]` |
| `Recovering → Drive` | `after(T_STABLE, sec)` |
| `Safe_Stop → Drive` | `after(T_RETRY_WAIT, sec)` `[~bt_fault && retry_cnt <= N_RETRY_MAX]` |
| `Safe_Stop → Fault_Latched` | `[retry_cnt > N_RETRY_MAX]` |
| `Fault_Latched → Init` | `[hasChangedTo(reset_cmd, 1) && ~stall]` |

| 데이터 | 종류, 타입 |
| --- | --- |
| `init_done`, `bt_fault`, `stall`, `reset_cmd` | Input (연결에 따라 타입 상속, 시험 모델에서 boolean) |
| `bt_cmd_zero` | Input, boolean |
| `pwm_enable`, `stop_cmd` | Output, boolean |
| `retry_cnt` | Local, uint8 |
| `T_RETRY_WAIT` = 2, `N_RETRY_MAX` = 3, `T_OK_RESET` = 10, `T_STABLE` = 0.5, `T_BT_HOLD` = 1 | Constant, double |

차트와 솔버는 03과 같다(Fixed-step 0.01 s, 차트 이산 0.01 s, 동작 언어 MATLAB).

## 결과

### 1. 기존 스톨 시험의 회귀 (직접 만든 시험 모델)

![Scope: pwm_enable, stop_cmd](images/40-mode-chart-redesigned-scope.webp)

03의 3차 시험과 같은 입력(`Pulse Generator` 주기 2.8 s, 폭 10%, 위상 지연 3 s, `Step2` 13 s)에서 `pwm_enable`이 1.0 s에 켜지고, 3.0, 5.0, 5.8, 7.8, 8.6, 10.6, 11.4, 13.0, 14.2 s에 바뀐다 (Scope 눈금 판독). `stop_cmd`는 그 반대이다. 복사본 시뮬레이션 계산(`pwm_enable` 1.00:1, 3.00:0, 5.00:1, 5.80:0, 7.80:1, 8.60:0, 10.60:1, 11.40:0, 13.01:1, 14.20:0)과 같다. 새 차트가 03의 스톨 복귀와 래치 동작을 그대로 유지한다.

### 2. BT 두절을 포함한 시나리오 5개 (스크립트 시험, 단언 통과)

`scripts/check_mode_chart.m`가 `models/mode_chart.slx`의 임시 복사본에서 입력 5개를 시험 데이터로 바꿔 돌리고 출력이 바뀌는 시각을 0.02 s 안에서 단언한다. 아래 그림은 이 스크립트가 만든 그림이다(위 3개 파랑 = 입력, 아래 2개 빨강 = 출력).

| 시나리오 | 입력 | 기대와 측정 (같음) |
| --- | --- | --- |
| **A** | BT 두절 4.0\~4.6 s와 8\~11 s, 속도 지령 0은 12\~14 s | 4.0\~4.6 s는 `Hold` 중 복구라 출력 변화 없음. **9.00 s에 `stop_cmd` 0 → 1**(`Hold → Decel`). 11 s에 통신이 돌아와도 속도 지령이 0이 아니라 `Decel`에 머묾. **12.50 s에 `stop_cmd` 1 → 0**(지령 0 후 0.5 s 안정, `Recovering → Drive`) |
| **B** | BT 두절 4~9 s, 5.5 s에 스톨 | 5.00 s `stop_cmd` 1, **5.50 s `pwm_enable` 0**(`Decel` 중 스톨 → `Safe_Stop`), 통신이 돌아오는 9.00 s에 `Drive` 복귀 |
| **C** | 스톨 3.0, 5.8, 8.6, 11.4 s, 13 s 리셋 | 3번 복귀, 4번째 래치, 13.01 s에 복귀 (03과 같은 타이밍) |
| **D** | BT 두절 4~20 s, 6.0 s 스톨 | `pwm_enable` 6.00 s에 0, 통신이 돌아오는 20.00 s에 1 |
| **E** | BT 두절 4~9 s, 4.5 s 스톨(`Hold` 중) | `pwm_enable` 4.50 s에 0, 9.00 s에 1 |

![시나리오 A](images/41-mode-chart-scenario-a-bt-loss.png)

![시나리오 B](images/42-mode-chart-scenario-b-stall-in-decel.png)

![시나리오 C](images/43-mode-chart-scenario-c-stall-latch.png)

## 문제와 해결

두 건 모두 **실행 오류 메시지가 원인과 무관한 데이터 이름을 가리켰다.**

### 증상 1. 정의하지 않은 출력을 상태 액션에 씀

- **증상:** 상태 액션에 `stop_cmd = true;` 등을 쓰고 실행하자 "`Chart/reset_cmd`의 1번 출력 포트가 1개의 요소를 갖는 1차원 벡터입니다"라는 컴파일 오류가 났다.
- **원인:** `reset_cmd`가 아니라 **`stop_cmd`, `pwm_enable`을 데이터로 만들지 않은 것**이었다. 데이터 추가를 상태 액션 교체보다 먼저 해야 하는데 순서를 건너뛰었다.
- **확인 방법:** 저장본의 복사본에서 두 출력만 추가해 실행하자 오류가 사라졌다.
- **해결:** 기호 창에서 `Output`, `boolean`으로 추가했다.

### 증상 2. 이름을 바꾸려고 새 데이터를 만듦

- **증상:** 다음 실행에서 이번에는 "`bt_cmd_zero`의 1차원 벡터" 오류가 났다. 기호 창에는 새로 만든 `bt_fault`(빨간 오류 아이콘, 포트 없음)와 옛 `comm_fault`(포트 2)가 같이 있었다.
- **원인:** `comm_fault`의 이름을 바꾸는 대신 `bt_fault`를 새로 만들었다. 전이 라벨은 `bt_fault`를 쓰는데 데이터가 저장되지 않은 상태였고, 새 데이터였다면 포트 번호가 6번으로 붙어 시험 모델의 2번 연결도 끊겼을 것이다.
- **해결:** 새 `bt_fault`를 지우고 `comm_fault` 줄의 이름을 직접 `bt_fault`로 고쳤다. 포트 2가 그대로 유지됐고 복사본 실행도 성공했다.
- **교훈:** 이름을 바꿀 때는 기존 행의 이름을 고친다. 기호 창에서 이름을 바꿔도 전이 라벨 안의 글자는 자동으로 안 바뀐다.
- TODO: 두 오류 화면은 고치기 전에 찍지 못했다. 위 원인은 저장본의 복사본에서 재현해 확인했다.

## 판단 근거

- **`Hold` 1 s 후 `Decel`:** 짧은 끊김(0.6 s)에는 속도가 흔들리지 않고(시나리오 A의 4.0~4.6 s), 진짜 끊긴 경우에만 정지한다. 유지 시간 `T_BT_HOLD`는 제안값이고 실제 끊김 빈도를 로그로 본 뒤 조정한다.
- **복귀 조건을 단계에 따라 다르게:** `Hold` 중 복구는 곧바로 `Drive`(아직 감속이 시작되지 않았고 가속 제한이 부드럽게 해 줌), `Decel` 중 복구는 **속도 지령이 0일 때만** + 0.5 s 안정 후 복귀(재연결 순간의 급가속 방지).
- **스톨 전이를 `BT_Lost` 상위 상태에서 출발:** 하위 상태(`Hold`, `Decel`, `Recovering`) 어디에서든 모터가 돌고 있으면 스톨 보호가 동작해야 하기 때문이다(시나리오 B, D, E).
- **출력을 둘로 분리:** `stop_cmd`는 "목표를 0으로 서서히", `pwm_enable`은 "PWM 즉시 차단"이다. 스톨과 BT 두절의 대응 속도가 다르기 때문이다.
- `Safe_Stop`에서도 `stop_cmd = true`로 둔 것은 PWM을 차단한 동안 감속 제한이 목표를 0으로 내려 두어, 재시도 때 목표가 0에서 부드럽게 오르게 하려는 설계 의도이다(목표 계산 블록 연결 후 확인 필요).

## 한계와 다음 단계

- 이 차트는 아직 **목표 계산 블록**(`min(BT 지령, Vref 상한)`, `vref_lat`, 04의 `Rate Limiter`, 척도 → RPM)과 연결되지 않았다. 다음 작업이다.
- `bt_fault`의 0.3 s 감지(`T_CMD_TIMEOUT`)는 차트 밖(`otmc_io.c` 또는 별도 블록)에서 만든다. 차트는 감지가 끝난 플래그를 받는다.
- 입력 타입은 연결에 따라 정해진다. 코드 생성 전에 `boolean`으로 명시한다.
- 시험은 이상적인 시험 신호이다. 실제 BT 끊김 패턴(빈도, 길이)은 실물에서 로그로 확인한다.
- TODO: 직접 만든 시험 모델에서 BT 두절 시험(A, B)의 Scope 사진을 찍으면 추가한다. 지금의 A~E 그림은 스크립트가 만든 것이다.
- 재현: `models/mode_chart.slx`, `scripts/check_mode_chart.m`(이 모델), `scripts/check_mode_chart_redesign.m`(같은 설계를 새 모델에 만들어 시험), git 커밋 `ab9d769`.
