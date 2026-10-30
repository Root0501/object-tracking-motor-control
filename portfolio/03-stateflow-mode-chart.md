# 03. Stateflow 모드 차트 (Init → Run → Safe_Stop)

- 날짜: 2026-10-30
- 모델: `models/mode_chart.slx`
- 관련 노트: [Stateflow 첫 차트](../study-notes/stateflow-first-chart.md), [entry 액션](../study-notes/stateflow-entry-action.md), [모터 스톨과 복귀](../study-notes/motor-stall-and-recovery.md)
- 관련 문서: [코드 생성·RTOS·MISRA](../docs/codegen-rtos-misra.md)
- 상태: **첫 3상태 차트 동작 확인. 스톨 복귀 로직은 설계만 하고 아직 구현 전**

## 목표

운전 모드를 상태 기계로 만든다. 초기화가 끝나면 주행하고, 폴트가 나면 정지하고, 폴트가 풀리면 돌아온다. 차트의 출력 `target_rpm`이 나중에 [01](01-motor-speed-loop.md)의 속도 PID 목표 입력이 된다. 먼저 3개 상태로 작게 시작해서 구조를 확인하고, 이후 스톨 보호와 통신 두절을 늘린다.

## 구성

![차트 구조](images/19-stateflow-mode-chart.webp)

| 항목 | 값 |
| --- | --- |
| 상태 | `Init` (`entry: target_rpm = 0;`), `Run` (`entry: target_rpm = 100;`), `Safe_Stop` (`entry: target_rpm = 0;`) |
| 전이 | 기본 전이 → `Init`, `Init → Run [init_done]`, `Run → Safe_Stop [fault]`, `Safe_Stop → Run [~fault]` |
| 데이터 | 입력 `init_done`(포트 1), `fault`(포트 2), 출력 `target_rpm`(포트 1). 타입은 모두 `Inherit: Same as Simulink port` |
| 액션 언어 | MATLAB |
| 시험 입력 | `Step` 2개 → `Data Type Conversion`(boolean) 2개 → 차트 입력. 출력은 `Scope` |
| 솔버, 차트 샘플 시간 | Variable-step, 상속 (임시. 코드 생성 전에 고정 스텝으로 바꿀 것) |
| `Step`, `Step1` 설정값 | TODO (Scope에서 전환 시각 1 s, 5 s로 읽음. 설정 화면은 확인하지 않음) |
| `Run`의 목표 100 | 임시값. 확정된 척도 `Vref/120 × RPM_MAX`로 교체 예정 |

## 결과

![시험 모델과 Scope](images/20-stateflow-mode-chart-scope.webp)

조건: `init_done`이 약 1 s에, `fault`가 약 5 s에 켜지도록 입력, 정지 시간 10 s. Scope에서 읽은 값이다(눈금 판독).

| 구간 | `target_rpm` | 활성 상태 |
| --- | --- | --- |
| 0 ~ 1 s | 0 | `Init` |
| 1 ~ 5 s | 100 | `Run` |
| 5 ~ 10 s | 0 | `Safe_Stop` |

- 기대한 0 → 100 → 0이 나왔다.
- 5 s 이후에는 `fault`가 계속 켜져 있어서 `[~fault]`가 참이 되지 않고 `Safe_Stop`에 머문다. **복귀 경로(`Safe_Stop → Run`)는 이 시험으로는 확인되지 않았다.**

## 문제와 해결

### 기본 전이에 이벤트처럼 읽히는 라벨, 빨간색 표시

- **증상:** 기본 전이(시작점 → `Init`)가 빨간색으로 표시됐다. 저장본을 읽어 보니 라벨이 `Power_On`이었다.
- **원인(추정):** Stateflow 전이 라벨에서 괄호 없는 단어는 이벤트 이름으로 읽힌다. 정의되지 않은 이벤트라 오류 표시가 났을 가능성이 높다. 확정하지는 못했다.
- **해결:** 라벨을 지웠다. 이후 저장본의 기본 전이 라벨이 비어 있는 것을 확인했다. TODO: 빨간색이 사라졌는지 확인한 화면이 없다.

### 저장 전 내용은 파일에 없다

- **증상:** 차트를 그리는 중에 파일을 읽어 점검했더니 상태 0개, 전이 0개의 빈 차트였다.
- **원인:** 화면에서 그린 내용이 저장되기 전이었다.
- **교훈:** 점검, 커밋 전에는 Ctrl+S가 먼저다.

## 판단 근거

- **첫 차트는 3상태로 작게 시작했다.** 구조를 먼저 확인한 뒤 확장하는 쪽이 오류 위치를 찾기 쉽다.
- **복귀 방식은 잠정 채택했다.** 현재의 `Safe_Stop → Run [~fault]`는 스톨 상황에서 채터링을 만든다. PWM을 끊으면 "듀티 높고 속도 0"이라는 스톨 조건이 풀려서 곧바로 복귀하고 다시 스톨이 걸리기 때문이다. 계산하면 평균 전류가 정격(1.2 A)의 약 2.3배가 된다. 그래서 다음으로 정했다 (수치는 모두 TBD).
  - 스톨: 대기 2 s → 재시도 → 3회 초과 시 `Fault_Latched`(수동 리셋)
  - 통신 두절: 0.5 s 안정 후 자동 복귀
  - 근거와 계산은 [docs/codegen-rtos-misra.md](../docs/codegen-rtos-misra.md) 4-1장

## 한계와 다음 단계

- 복귀 경로, 스톨 경로, 통신 두절 경로가 아직 없다. `fault` 하나로 두 원인을 구분하지 못한다.
- `Run`의 목표 100은 임시값이다.
- 데이터 타입이 상속이다. 코드 생성 전에 `boolean`, `boolean`, `single`로 명시한다.
- 솔버를 Fixed-step discrete 0.01 s로, 차트 샘플 시간을 이산으로 바꿔야 한다. `after(n, sec)` 같은 시간 조건에 필요하다.
- 시험이 눈으로 보는 Scope뿐이다. 시나리오와 단언(`scripts/check_otmc_sim.m` 방식)을 추가한다.
- 다음: 스톨 경로(`stall`, `reset_cmd`, `retry_cnt`, `Fault_Latched`)를 만들고 `stall` 펄스를 여러 번 넣어 3번 복귀하고 4번째에 래치되는 것을 보인다. 그 장면이 이 항목의 핵심 사진이 된다.
- 재현: `models/mode_chart.slx`, git 커밋 TODO (아직 커밋 전).
