# 08. 스톨 감지 StallDetect (듀티는 높은데 바퀴가 안 도는 상태를 0.5 s 세어 PWM 차단)

- 날짜: 2026-11-09
- 모델: `models/otmc_ctrl.slx`의 서브시스템 `StallDetect` (직접 제작)
- 시험: `scripts/check_otmc_ctrl.m` (시나리오 30 s, 바퀴 걸림 22~23 s 포함)
- 관련 노트: [스톨 감지 블록 단계별](../study-notes/제어/스톨-감지-블록-단계별.md), [모터 스톨과 복귀](../study-notes/안전/모터-스톨과-복귀.md), [래치 고정 상태](../study-notes/안전/래치-고정-상태.md)
- 관련 문서: [주행 제어 구조](../docs/drive-control-design.md), [코드 생성·RTOS·MISRA](../docs/codegen-rtos-misra.md) 스톨 복귀
- 이전 기록: [07 otmc_ctrl 통합](07-otmc-ctrl-integration.md)
- 상태: **구현 완료, 시나리오 시험 통과(`check_otmc_ctrl OK`). 임계값은 임시값이고 실물 기동 시험으로 확정해야 한다. 실물(바퀴 띄움)의 차단·재시도·래치 동작은 [21](21-closed-loop-first-drive.md), [27](27-verification-automation.md)에서 확인**

## 목표

FIT0450 모터의 정지전류는 모터당 2.8 A로 TB6612FNG 채널 평균 정격 1.2 A를 넘는다. 전류 센서가 없으므로 **듀티는 높은데 엔코더 속도가 0인 상태가 일정 시간 이어지면 PWM을 끊는다**(확정된 스톨 보호). 07에서 만든 `otmc_ctrl`은 스톨을 외부 입력(`stall`)으로 받았는데, 이 감지를 모델 안으로 옮겨 알고리즘 모델 하나가 스톨 감지부터 PWM 차단·복귀까지 맡게 한다. 루트 입력은 9개에서 8개로 줄었다.

## 구성

![StallDetect 내부](images/53-stalldetect-subsystem.png)

*`StallDetect` 서브시스템. 입력 `duty`, `rpm_meas`, 출력 `stall`. 아래쪽 비교 두 개와 AND로 조건을 만들고, 위쪽 `cnt_prev`·`cnt_add`·`cnt_sw`가 조건이 이어지는 스텝 수를 센다.*

![StallDetect를 넣은 otmc_ctrl](images/54-otmc-ctrl-with-stalldetect.png)

*`otmc_ctrl` 전체. `gate` 출력(`duty`)과 `rpm_meas`를 `StallDetect`에 넣고, 출력 `stall`을 `Chart`의 `stall` 입력에 연결했다. 입력 번호는 `reset_cmd` 7, `rpm_meas` 8로 당겨졌다.*

| 블록 | 설정 |
| --- | --- |
| `duty_hi` (`Compare To Constant`) | `>= 30`, boolean (`DUTY_MIN`, 임시값) |
| `rpm_low` (`Compare To Constant`) | `<= 5`, boolean (`RPM_STALL`, 임시값) |
| `stall_cond` (`Logical Operator`) | AND, 입력 2개 |
| `cond_z` (`Unit Delay`) | 초기 0, 샘플 시간 -1 |
| `cnt_add` (`Sum`) | `++` (`cnt_prev` + `one`), `one` = 1 |
| `cnt_prev` (`Unit Delay`) | 초기 0, 샘플 시간 -1 |
| `cnt_sw` (`Switch`) | 기준 `u2 ~= 0`, `u1` = `cnt_add`, `u2` = `cond_z`, `u3` = `zero`(0) |
| `stall_det` (`Compare To Constant`) | `>= 50`, boolean (`T_STALL` = 50 스텝 × 0.01 s, 임시값) |

동작: 조건이 참인 동안 카운터가 1씩 오르고, 거짓이 되면 0으로 돌아간다. 50에 닿으면 `stall` = 1이 되어 `Chart`가 `Safe_Stop`으로 넘어가고, `pwm_enable` = 0 → `gate`가 `duty`를 0으로 만든다. 그러면 조건이 풀려 `stall`은 짧은 펄스로 끝난다.

## 결과

`scripts/check_otmc_ctrl.m`이 `otmc_ctrl`을 Model block으로 불러 시험했다. 가상 모터(K = 1.6, τ = 0.2, 임시)에 22~23 s 동안 바퀴가 걸린 상황(모터 입력과 측정 rpm을 0으로 만듦)을 넣었고, **`check_otmc_ctrl OK`**가 나왔다.

| 시각 (s) | 상황 | `pwm_enable` | `duty` |
| --- | --- | --- | --- |
| 20.5 | 정상 주행 (80 RPM) | 1 | 20보다 큼 |
| 22.3 | 22 s에 걸림, 감지 시간 안 | 1 | 100 (30보다 큼) |
| 22.8 | 스톨 감지 후 PWM 차단 | 0 | 0 |
| 23.5 | `Safe_Stop` 대기 중 | 0 | 0 |
| 27 | 복귀 후 다시 80 RPM | 1 | — |

- 걸린 순간(22.00 s)부터 정확히 **22.50 s**에 `pwm_enable`이 0이 됐고, **24.50 s**에 다시 1이 됐다(`T_RETRY_WAIT` 2 s). 끊기기 직전 `duty`는 100 %였다.
- **오검출이 없다:** 0.2~22.4 s 동안 `pwm_enable`이 계속 1이었다. 정상 출발, 지령 0까지의 감속, BT 끊김 Hold·Decel 구간을 모두 포함한다(스크립트가 단언).

## 문제와 해결

### 대수 루프를 만들 뻔했다 (설계 단계, 오류 화면은 없음)

- **문제:** 스톨 감지는 `gate` 출력(`duty`)을 입력으로 받는데, 그 결과(`stall`)가 `Chart` → `pwm_enable` → `gate`로 돌아가 같은 스텝 안에서 고리가 닫힌다.
- **해결:** 조건 뒤에 `Unit Delay`(`cond_z`)를 두어 한 스텝(0.01 s) 늦췄다. 감지에는 영향이 없다.
- TODO: `cond_z`를 뺐을 때 실제로 대수 루프 오류가 뜨는 화면은 찍지 않았다. 위 원인은 구조에서 추론한 것이다.

### 카운터 오차 (설계 단계)

- **문제:** 0.01씩 50번 더해 0.5와 비교하면 부동소수점 오차로 정확히 같지 않을 수 있다.
- **해결:** 1씩 세고 정수 50과 비교한다(50 스텝 × 0.01 s = 0.5 s).

## 판단 근거

- **스톨 감지를 모델 안으로:** 알고리즘 모델이 "설계도"이므로 감지, 차단, 복귀를 한곳에서 시험한다. 감지만 밖에 두면 임계값과 시간이 모델 밖에서 정해져 시험이 끊긴다.
- **조건에 듀티와 속도를 함께:** 속도만 0이면 정지 중이나 지령 0도 포함된다. 듀티가 높다는 조건이 "밀고 있는데 안 도는" 상태를 가려낸다. 전류 센서 없이 스톨을 추정하는 방식이다.
- **스톨은 래치·재시도 로직과 분리:** `StallDetect`는 펄스만 낸다. 몇 번 재시도하고 언제 래치할지는 `Chart`(`Safe_Stop`, `Fault_Latched`)가 맡는다(03, 05).

## 한계와 다음 단계

- `DUTY_MIN` 30 %, `RPM_STALL` 5 RPM, `T_STALL` 0.5 s는 **임시값**이다. 실물 모터의 데드존과 기동 시간을 측정해 확정한다. 정상 출발에서 듀티는 높고 속도가 5 이하인 구간이 `T_STALL`보다 길면 오검출한다.
- 가상 모터에는 데드존이 없어서 오검출 시험이 실물보다 쉽다.
- 엔코더 분해능으로 저속 `rpm_meas`가 흔들릴 수 있다.
- 모터 4개를 하나의 속도 루프로 보므로 바퀴 하나만 걸리는 경우는 다루지 않는다.
- `double` 기준이다. 코드 생성 전에 `single`로 바꾸고 임계값을 데이터 사전으로 옮길지 결정한다.
- 재현: `models/otmc_ctrl.slx`, `scripts/check_otmc_ctrl.m`, git 커밋 `d8931f4`.
