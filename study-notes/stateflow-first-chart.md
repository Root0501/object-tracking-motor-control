---
title: Stateflow 첫 차트 만들기
date: 2026-10-29
tags: [stateflow, simulink, how-to, state-machine]
---

# Stateflow 첫 차트 만들기

모드 전환 로직(Init → 주행 → 폴트 정지)을 만드는 Stateflow의 기초 순서. 작게 시작해서 늘려 간다.

## 준비

- Stateflow Onramp(MathWorks 무료 과정)를 먼저 끝내면 이해가 빠르다.
- `models/mode_chart.slx`를 새로 만들고, 빈 곳을 더블클릭해서 `Chart` 블록을 넣는다.

## 데이터 정의 (Symbols 창)

| 이름 | 종류 | 타입 |
| --- | --- | --- |
| `init_done` | Input | boolean |
| `fault` | Input | boolean |
| `target_rpm` | Output | double |

## 상태와 전이

상태 3개:

- `Init`: `entry: target_rpm = 0;`
- `Run`: `entry: target_rpm = 100;`
- `Safe_Stop`: `entry: target_rpm = 0;`

기본 전이(Default transition)를 `Init`에 연결하고 전이를 그린다.

- `Init → Run`: `[init_done]`
- `Run → Safe_Stop`: `[fault]`
- `Safe_Stop → Run`: `[~fault]`

## 시험

`init_done`은 1초, `fault`는 5초에 켜지는 `Step`으로 입력하고 Scope에서 `target_rpm`을 본다. 기대 결과는 0 → 100 → 0이다. 시뮬레이션 중 활성 상태가 파랗게 강조된다.

## 자주 막히는 곳

- 상태 이름 철자가 다르면 전이가 안 이어진다. 전이 끝이 상태 테두리에 붙었는지 본다.
- 시뮬레이션 시간은 10초 이상으로 잡아야 변화가 보인다.
- 입력 `Step` 블록 타입이 `boolean`과 다르면 `Data Type Conversion`을 넣는다.
- 액션 언어를 **C**로 쓰면 `if`문을 못 쓴다. **MATLAB 액션 언어**를 쓰거나 조건식으로 표현한다. 전이 액션 안에서도 `if`는 안 된다.
- 하위 상태의 기본 전이는 `SourceEndpoint → Destination` 순서로 만들어야 부모가 맞게 잡힌다. (API로 만들 때)

## 다음 단계

`docs/OTMC_architecture_stateflow.drawio`를 보며 상태를 하나씩 늘린다: User, Speed(Normal/Over), 복귀 조건, 하트비트 두절. 마지막에 차트의 `target_rpm`을 속도 루프([[pid-feedback-loop-simulink]])의 목표 입력에 연결한다.

## 관련

- 참조용 완성 모델: `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx` (막혔을 때만 본다)
