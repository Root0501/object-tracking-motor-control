---
title: mode_chart 재설계 단계별 안내 (Drive, BT_Lost, Safe_Stop)
date: 2026-11-03
tags: [stateflow, mode_chart, redesign, how-to]
---

# mode_chart 재설계 단계별 안내

지금 `models/mode_chart.slx`(Init, Run, Safe_Stop, Fault_Latched, Comm_Stop[Lost, Recovering])를 새 주행 방식에 맞게 고치는 순서이다. 설계 배경은 [`docs/drive-control-design.md`](../../docs/drive-control-design.md), 라벨 읽는 법은 [[전이-라벨과-약어]]에 있다.

**이 구조는 새 모델에 미리 만들어서 시험했고 통과했다** (`scripts/check_mode_chart_redesign.m`, 시나리오 4개 단언). 막히면 이 스크립트가 정답지이다. 각 단계 끝의 "확인"은 그 단계까지 했을 때 나와야 하는 결과이다.

## 목표 구조

```
Init ──[init_done]──► Drive ──[stall]──► Safe_Stop ──after(T_RETRY_WAIT)[~bt_fault && retry_cnt <= N_RETRY_MAX]──► Drive
  ▲                     │  ▲                │ [retry_cnt > N_RETRY_MAX]
  │                     │  │                ▼
  │                     │  │           Fault_Latched
  └─[hasChangedTo(reset_cmd,1) && ~stall]──┘
                        │
        [bt_fault && ~stall]
                        ▼
   BT_Lost ──[stall]──► Safe_Stop
     Hold ──after(T_BT_HOLD, sec)──► Decel ──[~bt_fault && bt_cmd_zero]──► Recovering ──after(T_STABLE, sec)──► Drive
       │ [~bt_fault]                   ▲ [bt_fault || ~bt_cmd_zero]            │
       └──────► Drive                  └────────────────────────────────────────┘
```

| 상태 | 액션 (이것만 쓴다) |
| --- | --- |
| `Init` | `entry: pwm_enable = false; stop_cmd = true; retry_cnt = 0;` |
| `Drive` | `entry: pwm_enable = true; stop_cmd = false;` 그리고 `on after(T_OK_RESET, sec): retry_cnt = 0;` |
| `Safe_Stop` | `entry: pwm_enable = false; stop_cmd = true; retry_cnt = retry_cnt + 1;` |
| `Fault_Latched` | `entry: pwm_enable = false; stop_cmd = true;` |
| `BT_Lost` | (없음) |
| `Hold` | (없음. 마지막 지령을 그대로 유지) |
| `Decel` | `entry: stop_cmd = true;` |
| `Recovering` | (없음) |

| 데이터 | 종류 | 타입 | 비고 |
| --- | --- | --- | --- |
| `init_done`, `bt_fault`, `bt_cmd_zero`, `stall`, `reset_cmd` | Input | boolean | `bt_fault` = 기존 `comm_fault`의 새 이름. `bt_cmd_zero` = "BT 속도 지령이 0이다" |
| `stop_cmd`, `pwm_enable` | Output | boolean | 기존 `target_rpm`을 대신함 |
| `retry_cnt` | Local | uint8 | 그대로 |
| `T_RETRY_WAIT`=2, `N_RETRY_MAX`=3, `T_OK_RESET`=10, `T_STABLE`=0.5 | Constant | double | 그대로 |
| **`T_BT_HOLD` = 1** | Constant | double | **새로 추가** |

`stop_cmd`는 "감속 제한이 목표를 0으로 내려라"라는 신호, `pwm_enable`은 "PWM을 즉시 차단하라(false)"는 신호이다. 목표 속도 계산은 차트 밖에서 한다 (todo "목표 계산 블록").

## 시작하기 전

1. `git status`가 깨끗한지 확인한다. 이전 상태가 커밋돼 있으니 언제든 되돌릴 수 있다.
2. 단계마다 **저장(Ctrl+S)** 하고 실행해서 확인한다. 한 번에 다 고치면 어디서 틀렸는지 찾기 어렵다.

## 1단계. 이름만 바꾸기 (동작은 그대로)

| 바꿀 것 | 방법 |
| --- | --- |
| `Run` → `Drive` | 상태 안의 이름 글자만 고친다 |
| `Comm_Stop` → `BT_Lost` | 상태 안의 이름 글자만 고친다 |
| `Lost` → `Hold` | 상태 안의 이름 글자만 고친다 |
| 입력 `comm_fault` → `bt_fault` | 기호 창에서 이름을 고친다 |
| 전이 라벨 3곳 | 기호 창 이름을 바꿔도 **라벨은 자동으로 안 바뀐다**: `[comm_fault && ~stall]` → `[bt_fault && ~stall]`, `Safe_Stop → Run`의 `~comm_fault` → `~bt_fault`, 안쪽 두 전이(`[~comm_fault]`, `[comm_fault]`)는 4단계에서 바꾸니 지금은 `bt_fault`로만 고쳐 둔다 |

**확인:** 기존 시험 모델(위상 지연 3, `Step2` 13 s)로 실행하면 **지난번과 똑같은 Scope**(`target_rpm` 1.0 s에 100, 3.0 s에 0, 5.0 s에 100, … 13.0 s에 100, 14.2 s에 0)가 나와야 한다. 이름만 바꿨기 때문이다.

## 2단계. 출력과 입력 추가

기호 창의 **데이터 만들기**로 추가한다 (모델 탐색기에서 타입을 지정).

| 이름 | 종류 | 타입 |
| --- | --- | --- |
| `bt_cmd_zero` | Input | boolean |
| `stop_cmd` | Output | boolean |
| `pwm_enable` | Output | boolean |
| `T_BT_HOLD` | Constant, 값 `1` | double |

**주의:** 새 입력은 포트 번호가 **맨 뒤**에 붙는다 (`reset_cmd` 다음이 5번). 모델 창에서 `bt_cmd_zero` 입력 포트에 `Constant 0` → `Data Type Conversion`(boolean)을 연결한다.

`Scope`는 입력 포트를 3개로 늘려서(Scope 창의 설정 → 입력 포트 수) `target_rpm`, `stop_cmd`, `pwm_enable`을 함께 본다.

**확인:** 새 출력은 아직 아무 곳에서도 값을 쓰지 않으므로 0(거짓)이고, 기존 `target_rpm` 그래프는 그대로이다.

## 3단계. 상태 액션 교체

위 "목표 구조"의 액션 표대로 상태 글을 고친다. **먼저 새 줄을 추가**하고(`target_rpm` 줄은 남겨 둔다), 확인한 뒤에 `target_rpm` 줄을 지운다.

- `Init`: `pwm_enable = false; stop_cmd = true;` 추가
- `Drive`: `pwm_enable = true; stop_cmd = false;` 추가
- `Safe_Stop`: `pwm_enable = false; stop_cmd = true;` 추가
- `Fault_Latched`: `pwm_enable = false; stop_cmd = true;` 추가
- (`BT_Lost`의 `Decel`은 4단계)

**확인 (위상 지연 3, `Step2` 13 s 시험):**

| 신호 | 바뀌는 시각 (s) |
| --- | --- |
| `pwm_enable` | 1.00 → 1, 3.00 → 0, 5.00 → 1, 5.80 → 0, 7.80 → 1, 8.60 → 0, 10.60 → 1, 11.40 → 0, 13.01 → 1, 14.20 → 0 |
| `stop_cmd` | 1.00 → 0, 3.00 → 1, 5.00 → 0, 5.80 → 1, 7.80 → 0, 8.60 → 1, 10.60 → 0, 11.40 → 1, 13.01 → 0, 14.20 → 1 |

(14.20은 리셋으로 `retry_cnt`가 0이 된 뒤의 첫 스톨이다.) 맞으면 `target_rpm = ...;` 문장과 `target_rpm` 데이터를 지우고 `Scope`는 2개 입력으로 줄인다.

## 4단계. BT_Lost 재구성

`BT_Lost` 상자 안에 `Hold`, `Decel`, `Recovering` 세 상태를 둔다.

1. `Lost`를 `Hold`로 이름을 바꿨으니(1단계) 그대로 둔다.
2. `BT_Lost` 안쪽에 **상태 삽입**으로 `Decel`을 만든다: 글은 `Decel` 다음 줄에 `entry: stop_cmd = true;`
3. **안쪽 옛 전이 2개를 지운다**: `Hold → Recovering [bt_fault 계열]`, `Recovering → Hold`.
4. 새 전이를 그린다 (상태 테두리에서 끌어서 놓기):

| 출발 → 도착 | 라벨 | 그리는 법 |
| --- | --- | --- |
| `Hold → Decel` | `after(T_BT_HOLD, sec)` | `BT_Lost` 안 |
| `Decel → Recovering` | `[~bt_fault && bt_cmd_zero]` | `BT_Lost` 안 |
| `Recovering → Decel` | `[bt_fault \|\| ~bt_cmd_zero]` | `BT_Lost` 안, 아래쪽으로 휘게 |
| `Hold → Drive` | `[~bt_fault]` | **Hold의 테두리에서** 시작해 `Drive` 테두리에 놓는다 (BT_Lost 상자 밖으로 나감) |
| `Recovering → Drive` | `after(T_STABLE, sec)` | 이미 있다. 출발점이 `Recovering`인지 확인 |
| `BT_Lost → Safe_Stop` | `[stall]` | **`BT_Lost` 바깥 테두리에서** 시작해 `Safe_Stop`에 놓는다 |

**헷갈리기 쉬운 점:** 전이를 **하위 상태(`Hold`)에서 시작**하면 그 상태만의 전이이고, **`BT_Lost` 상자 테두리에서 시작**하면 안의 모든 상태에 적용되는 전이이다. `[stall]`은 후자, `[~bt_fault]`(Hold만)는 전자이다.

**확인:** 시험 A와 B (아래 6단계).

## 5단계. 나머지 라벨 점검

- `Drive → BT_Lost`: `[bt_fault && ~stall]`
- `Safe_Stop → Drive`: `after(T_RETRY_WAIT, sec)` 줄바꿈 `[~bt_fault && retry_cnt <= N_RETRY_MAX]`
- `Safe_Stop → Fault_Latched`: `[retry_cnt > N_RETRY_MAX]`
- `Fault_Latched → Init`: `[hasChangedTo(reset_cmd, 1) && ~stall]`
- 기호 창에 **노란 경고(사용되지 않은 기호)가 하나도 없어야** 한다. `bt_cmd_zero`, `T_BT_HOLD`가 모두 쓰인다.

## 6단계. 시험 (BT 두절)

**자동으로 돌리려면** `scripts/check_mode_chart.m`을 실행한다. 원본 `mode_chart.slx`를 건드리지 않고 임시 복사본의 입력 5개를 시험 데이터로 바꿔 시나리오 A~E를 돌리고, 출력이 바뀌는 시각을 단언한 뒤 그림을 `work/mode_chart_scenarios/`에 저장한다 (`check_mode_chart OK`가 나오면 통과). 아래는 직접 만든 시험 모델로 눈으로 확인하는 방법이다.

시험용 입력은 `From Workspace` 블록으로 만든다 (블록 이름과 변수 이름을 같게, 보간 끔, 최종값 이후 유지, 뒤에 `Data Type Conversion`(boolean)). 아래를 MATLAB 명령 창에 붙여 넣는다.

```matlab
% 시험 A: BT 두절 4.0~4.6 s(Hold 중 복구), 8~11 s(Decel까지). 속도 지령 0은 12~14 s
init_in  = [0 0; 1 0; 1 1; 25 1];
bt_in    = [0 0; 4 0; 4 1; 4.6 1; 4.6 0; 8 0; 8 1; 11 1; 11 0; 25 0];
zero_in  = [0 0; 12 0; 12 1; 14 1; 14 0; 25 0];
stall_in = [0 0; 25 0];
reset_in = [0 0; 25 0];
```

정지 시간은 25 s이다. 신호는 `bt_in` → `bt_fault`, `zero_in` → `bt_cmd_zero`, `init_in` → `init_done`이다.

**시험 A 기대 결과**

| 시각 (s) | 일어나는 일 | `stop_cmd` | `pwm_enable` |
| --- | --- | --- | --- |
| 1.00 | `Init → Drive` | 1 → 0 | 0 → 1 |
| 4.00 ~ 4.60 | 두절, **`Hold` 중 복구**: 출력이 바뀌지 않음 | 0 유지 | 1 유지 |
| 8.00 ~ 9.00 | 두절, `Hold` | 0 | 1 |
| **9.00** | `Hold → Decel` (1초 경과) | **0 → 1** | 1 |
| 11.00 | 통신 복구했지만 속도 지령이 0이 아니라 `Decel`에 머묾 | 1 | 1 |
| 12.00 ~ 12.50 | 속도 지령 0, `Recovering` | 1 | 1 |
| **12.50** | `Recovering → Drive` (0.5초 안정) | **1 → 0** | 1 |

**시험 B** (`bt_in = [0 0; 4 0; 4 1; 9 1; 9 0; 25 0]`, `stall_in = [0 0; 5.5 0; 5.5 1; 5.8 1; 5.8 0; 25 0]`, `zero_in = [0 0; 25 0]`): 두절 5초 중 5.5 s에 스톨(이때 `Decel` 중).

| 시각 (s) | `stop_cmd` | `pwm_enable` |
| --- | --- | --- |
| 1.00 | 1 → 0 | 0 → 1 |
| 5.00 (Hold → Decel) | 0 → 1 | |
| **5.50** (스톨, `BT_Lost → Safe_Stop`) | | 1 → 0 |
| **9.00** (통신 복구 후 `Safe_Stop → Drive`) | 1 → 0 | 0 → 1 |

`Safe_Stop`은 통신이 돌아올 때까지(2초 대기가 지나도) 머문다.

**스톨 시험 (C):** 기존 3차 시험(위상 지연 3, `Step2` 13 s)을 `bt_in`, `zero_in` 없이 돌려서 3단계 표와 같은지 확인한다. **시험 D** (`bt_in = [0 0; 4 0; 4 1; 20 1; 20 0; 25 0]`, `stall_in = [0 0; 6 0; 6 1; 6.3 1; 6.3 0; 25 0]`): 두절 중 6.0 s 스톨 → `pwm_enable` 6.00 → 0, 통신이 돌아오는 20.00 s에 1.

## 막히기 쉬운 곳

- **데이터를 만들기 전에 상태 글에 `stop_cmd = true;`를 쓰면 실행 오류가 난다.** 그런데 오류 메시지는 엉뚱하게 `'Chart/reset_cmd'의 1번 출력 포트가 1개의 요소를 갖는 1차원 벡터입니다`라고 나온다 (2026-11-03 실제로 겪음). 원인은 `reset_cmd`가 아니라 **정의되지 않은 `stop_cmd`, `pwm_enable`** 이고, 기호 창에서 Output(boolean)으로 추가하면 해결된다. 그래서 2단계(데이터 추가)를 3단계(액션 교체)보다 먼저 한다.
- **이름을 바꿀 때는 새 데이터를 만들지 말고 기존 행의 이름을 고친다.** `comm_fault`를 지우고 `bt_fault`를 새로 만들면 포트 번호가 맨 뒤(6번)에 새로 붙어서 하니스의 2번 연결이 끊기고, 아직 이름을 못 바꾼 라벨은 "정의되지 않은 기호" 오류를 낸다 (2026-11-03 실제로 겪음. 그때도 오류 메시지는 엉뚱하게 `bt_cmd_zero`의 1차원 벡터라고 나왔다). 기호 창의 `comm_fault` 줄 이름 칸을 직접 `bt_fault`로 고치면 포트 2가 그대로 유지된다.
- 기호 창에서 이름을 바꿔도 **전이 라벨 안의 글자는 안 바뀐다.** 라벨을 하나씩 고친다.
- 새 입력은 포트 번호가 맨 뒤에 붙는다. 하니스 연결을 확인한다.
- `after(T_BT_HOLD, sec)`는 그 상태에 **들어온 순간부터** 센다. `Hold`에 들어올 때마다 다시 센다.
- 상태 글의 `true`, `false`는 소문자이다 (MATLAB 액션 언어).
- **"조건 없는 전이가 다른 전이를 가린다"는 경고**가 나오면, 라벨이 비어 있는 전이(기본 전이 제외)가 있는지 본다.
- 상위 상태(`BT_Lost`)의 전이와 하위 상태(`Hold`)의 전이를 헷갈리지 않는다 (4단계의 "헷갈리기 쉬운 점").

## 끝나면

1. 저장하고 "커밋해"라고 한다.
2. 결과 화면(차트, 시험 A, 시험 B)을 보여 주면 파일을 읽어 확인하고 **포트폴리오 05**로 정리한다. 이전 차트(커밋 `254f3db`)와 새 차트의 비교 사진을 남긴다.

## 관련

- [[전이-라벨과-약어]], [[래치-고정-상태]], [[레벨-입력과-에지-입력]], [[감속-제한과-관성-측정]]
- 정답 스크립트: `scripts/check_mode_chart_redesign.m`
