# MISRA C:2023 점검 결과 (`otmc_top`)

2026-12-10, MATLAB R2026b, Model Advisor(Simulink Check)의 MISRA C:2023 모델링 점검. 1차 대상은 커밋 `811c0a5`의 `models/otmc_top.slx`(수정 전), 2차는 설정 16개를 바꾼 모델이다.

**이 점검은 모델과 코드 생성 설정을 본다. 생성된 C 코드를 분석한 것이 아니므로 "MISRA 만족"이라고 말할 수 없다.** C 코드 분석 항목 2개(Polyspace)는 도구가 없어 돌리지 않았다.

## 요약

| 점검 | 1차(수정 전) | 2차(설정 변경 뒤) |
| --- | --- | --- |
| 구성 파라미터 | 경고: 16개 설정이 권장값과 다름 | **통과** |
| 부호 있는 정수의 비트 연산 | 경고: 3곳 | 경고: 3곳 |
| 부동소수점 등식·부등식 비교 | 경고: 2곳 | 경고: 2곳 |
| 나머지 10개(권장하지 않는 블록, 블록 이름, Assignment 블록, switch default, AUTOSAR 수신 포트, Variant 기본 선택지, 모델 함수 const, 버스 요소 이름, 재귀 호출, 정수 워드 길이) | 통과 | 통과 |

합계: 1차 10 통과 / 3 경고 → 2차 11 통과 / 2 경고.

**2026-12-14 코드 수정 뒤: 12 통과 / 1 경고.** `scripts/fix_misra_code.m`로 코드 3곳을 고쳐 부호 있는 정수의 비트 연산 경고가 없어졌다. 남은 것은 PID 블록 안의 실수 비교 1건이며 아래 편차로 기록한다. 위 표는 12-10 시점의 결과다.

## 편차 기록

| 항목 | 내용 |
| --- | --- |
| 점검 | 부동소수점 값에 대한 등식·부등식 연산(`mathworks.misra.CompareFloatEquality`) |
| 위치 | `Ctrl/PID Controller/Anti-windup/Disc. Clamping Parallel/Relational Operator`(Simulink PID 라이브러리 블록 내부) |
| 고치지 않는 이유 | 없애려면 anti-windup을 `back-calculation`으로 바꿔야 해서 포화 때 제어 동작이 달라지고 재시험과 `Kb` 조정이 필요하다 |
| 영향 판단 | 라이브러리가 만든 비교이고, 현재 빌드로 보드 시험(속도 추종, 감속, 스톨)을 통과했다. 정식 안전성 분석은 하지 않았다 |
| 결정 | 편차로 기록하고 이 항목은 고치지 않음(나머지는 코드만 고침) |

## 구성 파라미터 (16개, 2026-12-10 권장값으로 변경)

`scripts/set_misra_config.m`이 바꾸고 저장한다. 아래 표의 "변경 전"은 바꾸기 전 값이다.

| 파라미터 | 변경 전 | 권장(괄호 수준은 Maximum, 라이브러리는 None으로 선택) |
| --- | --- | --- |
| `CastingMode` | Nominal | Standards |
| `ParenthesesLevel` | Nominal | Standards 또는 Maximum |
| `UtilityFuncGeneration` | Auto | Shared location |
| `GenerateSharedConstants` | on | off |
| `SuppressErrorStatus` | off | on |
| `SuppressUnreachableDefaultCases` | on | off |
| `EnableSignedLeftShifts` | on | off |
| `EnableSignedRightShifts` | on | off |
| `ProdShiftRightIntArith` | on | off |
| `UseDivisionForNetSlopeComputation` | off | on |
| `EnableRuntimeRecursion` | on | off |
| `CompileTimeRecursionLimit` | 50 | 0 |
| `CodeReplacementLibrary` | ARM Cortex-M | None 또는 AUTOSAR 4.x |
| `SignalInfNanChecking` | none | warning |
| `MATLABFcnDesc` | off | on |
| `AssertControl` | UseLocalSettings | DisableAll |

## 코드 위치

| 점검 | 위치 | 내용 |
| --- | --- | --- |
| 비트 연산 | `BtParser/MATLAB Function` 95행 | 체크섬 `bitxor` |
| 비트 연산 | `MATLAB Function1`(OLED 글자) 46, 47행 | `bitshift`로 글자를 세로 2배 |
| 실수 비교 | `BtParser/MATLAB Function` 73행 | `idx == FRAME_LEN` |
| 실수 비교 | `Ctrl/PID Controller`의 anti-windup 관계 연산 블록 | PID 라이브러리 블록 내부 |

## 설정 변경 뒤 확인 (2026-12-10)

| 확인 | 결과 |
| --- | --- |
| 코드 생성, 컴파일, 링크(보드에 올리지 않음) | 성공 |
| 펌웨어 크기(text) | 24236 → 24276바이트(+40) |
| PC 검사 12개, 판정 자체 시험 | 통과 (PC 검사는 시뮬레이션이라 코드 생성 설정의 영향은 보지 않음) |
| 보드 시험(B42) | 6개의 측정 항목 통과(`btLoss`의 화면 확인 질문은 입력 실수, 조작자 확인). `canCap`, `timing`은 다시 하지 않음. [포트폴리오 28](../portfolio/28-misra-model-check.md) |

## 2026-12-14 코드 수정

| 위치 | 바꾼 것 |
| --- | --- |
| `BtParser` 끝 바이트 검사 | `idx == FRAME_LEN` → `idx >= FRAME_LEN` |
| `BtParser` 체크섬 | 겹쳐 쓴 `bitxor`를 반복문으로 |
| OLED 글자 함수 | 시프트 횟수가 되는 반복 변수를 `uint8`로(`for b = uint8(0):uint8(6)`) |

대상은 `models/bt_parser_fcn.m`, `models/oled_text_fcn.m`, `bt_parser.slx`, `otmc_top.slx`다.

| 확인 | 결과 |
| --- | --- |
| 고치기 전후 함수 출력 비교(PC) | OLED 14336스텝, `BtParser` 200000스텝 모두 같음 |
| `check_oled_text`, `check_bt_parser`, `check_bt_loop`, PC 검사 12개 | 통과 |
| 코드 생성·링크(업로드 없음) | 성공, text 24244바이트(변화 없음) |
| 보드 시험(B45, 2026-12-16) | 5개 통과: 감속, 블루투스 끊김, 유지 중 복구, `S` 정지, 틀린 프레임 거부(`BT --` 표시 확인). `latch`, `canCap`, `timing`은 다시 하지 않음. OLED는 `BT --`만 확인 |

점검은 모델의 MATLAB 코드를 본다. 생성된 C의 체크섬은 고치기 전과 비슷하게 펼쳐져 있으며, C 코드 정적 분석은 하지 않았다.

원본 결과는 `work/misra/misra_result.mat`, `misra_detail.txt`(Git 제외). 도구 선택 배경은 [codegen-rtos-misra](codegen-rtos-misra.md) 7장.
