# Simulink 모델에서 STM32용 RTOS·MISRA C 코드 만들기

작성: 2026-10-30. 대상: Nucleo-F446RE, 모델 기반 개발(MATLAB R2026b). 목표는 **Simulink/Stateflow 모델에서 코드를 생성하고, FreeRTOS 위에서 돌리며, 생성 코드와 직접 쓴 코드를 MISRA C 기준으로 점검하는 것**이다.

> **2026-12-10 결정: RTOS(FreeRTOS)는 적용하지 않는다.** 지금 `otmc_top`은 베어메탈이며 SysTick이 10 ms마다 스텝 함수를 부른다(한 스텝 최대 2.24 ms, B40). 아래의 FreeRTOS와 `otmc_io.c` 접착 코드 내용은 쓰지 않는 계획이고, MISRA 점검 내용(7장)만 유효하다.

표시: ✔ = 이 PC에서 직접 확인함, ❓ = 확인하지 못했거나 릴리스마다 다름(실제 화면으로 확인할 것).

## 1. 이 PC에서 확인한 것 (2026-10-30)

| 항목 | 결과 |
| --- | --- |
| Simulink, Simulink Coder, **Embedded Coder**, MATLAB Coder | ✔ 설치됨 (R2026b, 26.2) |
| Stateflow | ✔ 라이선스 있음 (`license('test','Stateflow')` = 1, `ver` 목록에는 따로 안 나옴) |
| **STM32 Microcontroller Blockset** | ✔ 설치됨 (26.2) |
| Simulink Check, Simulink Coverage, Simulink Test | ✔ **설치 완료** (2026-10-30, `ver`로 확인, 26.2) |
| Simulink Design Verifier | ✔ 라이선스는 있음(`license('test', …)` = 1), 아직 미설치 |
| Polyspace Bug Finder / Code Prover | ✔ 설치 안 됨. 라이선스 확인 이름 6종이 모두 0이었고, 설치 관리자에서도 설치하지 못했다 → **이 라이선스로는 쓸 수 없는 것으로 판단** |
| `NUCLEO-F446RE` 하드웨어 보드 | ✔ **목록에 없음**. `Nucleo F401RE`, `F411RE`, `F746ZG` 등은 있음 |
| `STM32F4xx Based` 일반 보드 | ✔ 목록에 있음 → F446RE는 이 항목 + STM32CubeMX 설정으로 접근 |
| `mode_chart.slx` 현재 설정 | ✔ 솔버 Variable-step, 시스템 타깃 `grt.tlc`, 하드웨어 보드 None → **코드 생성 전에 바꿔야 함** |

의미:

- **코드 생성(Embedded Coder)은 가능하다.** MISRA C 모델링 표준 점검(Simulink Check)도 설치돼서 쓸 수 있다. Polyspace는 쓸 수 없으므로 C 코드 자체의 MISRA 검사는 다른 방법이 필요하다. 자세한 것은 7장.
- F446RE 전용 보드는 없으므로 **CAN 블록, PWM 블록이 이 보드에서 도는지**는 아직 모른다. CLAUDE.md "남은 확인 1번"의 이어지는 확인이다. 안 되면 아래 구조가 그대로 대안이 된다 (HAL 코드는 CubeMX가 만들고, Simulink는 알고리즘만 생성).

## 2. 전체 구조: 파일이 어떻게 이어지는가

```
[MATLAB / Simulink]                          [STM32CubeMX → CubeIDE]
otmc_ctrl.slx (Stateflow + PID, 고정 0.01 s)   otmc.ioc
  Inport : target 입력, 엔코더 RPM, fault ...    ├ HAL 드라이버 (CAN, TIM, UART, GPIO)
  Outport: PWM 듀티, 방향, 모드 ...               ├ FreeRTOS (CMSIS-RTOS v2)
        │ Embedded Coder (ert.tlc, C, MISRA 목표)  ├ startup, 링커 스크립트
        ▼                                         └ main.c, freertos.c ...
otmc_ctrl.c / .h
otmc_ctrl_types.h, _private.h, rtwtypes.h
        │                                              │
        └────────── otmc_io.c / .h (직접 작성) ─────────┘
              HAL 읽기 → 모델 입력,  모델 출력 → PWM 쓰기
              CAN/UART 수신 → 큐 → 모델 입력
```

원칙: **모델에는 하드웨어를 넣지 않는다.** 모델은 숫자를 받아 숫자를 내보내는 순수 알고리즘으로 두고, 하드웨어는 HAL과 `otmc_io.c`가 맡는다. 이유는 세 가지다.

1. 같은 모델을 PC(MIL, SIL)에서 시험할 수 있다. (V모델 시험과 연결)
2. 보드 지원 블록(F446RE 미등록)에 의존하지 않는다.
3. MISRA 점검 범위가 명확해진다: 생성 코드와 `otmc_io.c`만 대상이고, HAL과 FreeRTOS는 외부 코드로 분리한다.

### 생성되는 파일 (모델 이름이 `otmc_ctrl`일 때, 예시)

| 파일 | 역할 | 비고 |
| --- | --- | --- |
| `otmc_ctrl.c` / `.h` | 모델 본체. `otmc_ctrl_initialize()`, `otmc_ctrl_step()`와 입출력 구조체 | ❓ 입출력 구조체 이름(`otmc_ctrl_U`, `otmc_ctrl_Y` 또는 `rtU`, `rtY`)은 릴리스·설정에 따라 다름. 생성된 `.h`에서 확인 |
| `otmc_ctrl_types.h` | 구조체, 열거형 타입 | |
| `otmc_ctrl_private.h` | 모델 내부용 선언 | 직접 include 하지 않는다 |
| `rtwtypes.h` | `real32_T`, `boolean_T` 같은 자료형 정의 | **반드시 같이 가져간다** |
| `ert_main.c` | 예시용 main | **프로젝트에서 제외.** main은 CubeMX가 만든다 |
| `html/` | 코드 생성 보고서 | 추적성, 코드 지표 확인용. 포트폴리오 자료 |

생성 위치는 MATLAB 프로젝트 설정의 코드 생성 폴더(`work/codegen`)다. `work/`는 git에서 제외돼 있으므로, **STM32 쪽으로 가져가는 파일은 `stm32/app/` 같은 폴더에 복사해서 커밋**한다 (5장 폴더 구성 참고).

### 2-1. 그림에 나온 파일 하나하나의 역할

| 파일 | 누가 만드나 | 하는 일 | 직접 고치나 |
| --- | --- | --- | --- |
| `otmc_ctrl.slx` | 근호 | 알고리즘 모델 원본: 모드 Stateflow, 속도 PID, 스톨 감지. 이것이 "설계도" | 예 (여기서만 고친다) |
| `otmc_ctrl.c` | Embedded Coder | 모델을 C 함수로 옮긴 본체. `otmc_ctrl_initialize()`(시작 때 한 번), `otmc_ctrl_step()`(10 ms마다 한 번) 두 함수가 핵심 | **아니오** (다시 생성하면 덮어써짐) |
| `otmc_ctrl.h` | Embedded Coder | 위 두 함수의 선언, 입력/출력 구조체(`Inport` 값이 들어가고 `Outport` 값이 나오는 변수), 모델이 쓰는 상태 변수 | 아니오 |
| `otmc_ctrl_types.h` | Embedded Coder | 모델에서 쓰는 구조체, 열거형 타입 정의 | 아니오 |
| `otmc_ctrl_private.h` | Embedded Coder | 모델 내부 전용 선언. 외부 코드가 include 하지 않는다 | 아니오 |
| `rtwtypes.h` | Embedded Coder | `boolean_T`, `real32_T`, `uint8_T` 같은 **자료형 이름을 정의**. 생성 파일들이 모두 이것을 쓴다 | 아니오 |
| `ert_main.c` | Embedded Coder | 예시용 `main()`. 우리는 CubeMX의 `main.c`를 쓰므로 **프로젝트에 넣지 않는다** | 쓰지 않음 |
| `html/` 보고서 | Embedded Coder | 모델 블록 ↔ 생성 코드 줄 추적, 코드 지표(RAM, 스택). 포트폴리오 자료 | 읽기만 |
| `otmc.ioc` | CubeMX | 보드 설정 파일: 핀, 클럭, 타이머, CAN, UART, FreeRTOS 설정이 들어 있다. 이것을 열어서 설정을 바꾸고 "코드 생성"을 누른다 | 예 (CubeMX에서) |
| `main.c` | CubeMX | 프로그램 시작점. HAL 초기화 → 주변장치 초기화 → FreeRTOS 시작 | 지정된 `USER CODE` 구간만 |
| `freertos.c` | CubeMX | 태스크 생성 코드. 각 태스크 함수의 뼈대 | `USER CODE` 구간에 태스크 내용 작성 |
| `can.c`, `tim.c`, `usart.c`, `gpio.c` | CubeMX | CAN, 타이머(PWM, 엔코더), UART(HC-05), GPIO 초기화 | 아니오 |
| `stm32f4xx_it.c` | CubeMX | 인터럽트 처리 함수(CAN 수신, UART 수신, 타이머). 여기서 큐로 값을 넘긴다 | `USER CODE` 구간만 |
| `stm32f4xx_hal_*.c` | ST (HAL) | 주변장치를 쓰는 ST 제공 드라이버 라이브러리 | **아니오** (MISRA 점검 제외 대상) |
| FreeRTOS 소스, `FreeRTOSConfig.h` | 오픈소스, CubeMX | RTOS 커널. `FreeRTOSConfig.h`에서 틱 주기, 우선순위 개수를 정한다 | 설정만 |
| `startup_stm32f446retx.s` | ST | 전원이 켜지면 가장 먼저 실행: 스택 설정, 인터럽트 벡터, `main` 호출 | 아니오 |
| `STM32F446RETX_FLASH.ld` | ST/CubeMX | 링커 스크립트: 코드는 플래시 어디에, 변수는 RAM 어디에 둘지 지정 | 아니오 |
| `system_stm32f4xx.c` | ST | 클럭 초기 설정 | 아니오 |
| `otmc_io.c` / `.h` | 근호 | **모델과 하드웨어를 이어 주는 접착 코드.** 엔코더 값을 읽어 모델 입력으로, 모델 출력을 PWM 듀티와 방향 핀으로 쓴다. 큐에서 CAN, BT 지령을 꺼내 모델 입력에 넣는다 | 예 (MISRA 점검 대상) |

쉬운 비유: **`otmc_ctrl.*`가 두뇌(판단만 함), HAL이 손발(실제 핀을 움직임), `otmc_io.c`가 신경(둘을 연결), FreeRTOS가 시계(언제 두뇌를 호출할지)** 다.

## 3. 순서

### 단계 0. 선행 확인 (가장 먼저)

1. 새 모델에서 Hardware Implementation의 보드 목록을 본다 (`STM32F4xx Based`가 있는지는 확인함).
2. `STM32F4xx Based`를 고르고 PWM Output 블록이 빌드되는지 시험한다. ❓
3. `models/experiments/can_test.slx`와 `cubemx/can_test/`가 이미 있으므로, **CAN 시험을 Simulink 블록으로 했는지 CubeMX HAL 코드로 했는지**를 확인해 이 문서에 적어 둔다. 그 설정이 가장 빠른 답이다.

### 단계 1. 모델을 알고리즘 전용으로 분리

- `otmc_ctrl.slx`(Stateflow 모드 로직 + 속도 PID + 스톨 감지)를 만든다. 지금 만드는 `mode_chart.slx`와 `motor_pid.slx`를 합쳐 가는 방향이다.
- 입력은 **루트 Inport**, 출력은 **루트 Outport**로만 연결한다. 센서·PWM 블록은 넣지 않는다.
- 나중에 참조 모델(`Model` 블록)로 쓸 수 있게 하려면 `Inport`에 데이터형과 샘플 시간을 명시한다.

### 단계 2. 모델 설정 (코드 생성용)

모델링 탭 → **모델 설정**에서 한다. 옵션 이름은 릴리스마다 조금 다르다 ❓.

| 위치 | 설정 | 이유 |
| --- | --- | --- |
| Solver | **Fixed-step**, **Discrete**, 스텝 `0.01` (데이터 사전의 `TS`) | 코드 생성은 고정 스텝 필수, 주기 10 ms 태스크와 일치 |
| Hardware Implementation | 보드 `STM32F4xx Based` (Cortex-M4). 장치 속성은 ARM Cortex-M, little endian, int 32비트 | 자료형 크기를 실제 MCU에 맞춤 |
| Code Generation → General | System target file `ert.tlc`, Language `C`, **Generate code only** | 빌드는 CubeIDE에서 한다 |
| Code Generation → Interface | 연속 시간, 절대 시간, **비유한수(non-finite) 지원 끔** | 불필요한 런타임 코드 제거 |
| Code Generation → Code Style | 괄호 수준 최대(Maximum), 식별자 최대 길이 31 | MISRA 연산자 우선순위·식별자 규칙 대응 |
| Code Generation → Objectives | **MISRA C:2012 guidelines**(목표 설정) 후 Code Generation Advisor 실행 | 목표에 어긋난 설정을 알려 줌 |
| Data | 기본 부동소수점은 **`single`** | 아래 참고 |

**왜 `single`인가:** F446RE의 Cortex-M4F FPU는 단정밀도(32비트)만 하드웨어로 처리한다. `double`은 소프트웨어 연산이라 느리고 코드가 커진다. `target_rpm`, 엔코더 RPM, PID, 플랜트 모두 `single`로 통일한다. 지금 `motor_pid.slx`, `ref_otmc_*`는 `double`이므로 코드 생성 전 단계에서 바꿔야 한다 (※ 이 변경은 모델을 직접 만드는 쪽이 할 일).

### 단계 3. Stateflow 차트 규칙

| 항목 | 규칙 |
| --- | --- |
| 샘플 시간 | Chart Update를 **Discrete**로 하고 `0.01`(또는 `TS`)로 명시. 지금은 상속 |
| 데이터형 | 입력은 `boolean`, 출력은 `single`/`uint8`, **`double` 금지**. 모드는 `uint8` 또는 열거형(`Simulink.defineIntEnumType`) |
| 강한 데이터 타입 | Chart 속성에서 "Use strong data typing with Simulink I/O" 켬 |
| 구조 | 모든 상태에 도달 가능해야 함. 무한 루프, 재귀, 동적 크기 금지 |
| 액션 언어 | C와 MATLAB 둘 다 코드 생성 가능. 참조 모델은 `if`, `any()`를 쓰려고 MATLAB 액션 언어를 썼다. MISRA 관점에서 어느 쪽이 생성 코드가 더 단순한지는 직접 생성해 비교한다 ❓ |
| 시간 조건 | `after(n, sec)`는 차트 샘플 시간 기준. 샘플 시간이 확정된 뒤에 사용 |
| 시험 | 시나리오 스크립트로 단언(`scripts/check_otmc_sim.m` 방식). 커버리지 도구(Simulink Coverage)는 없다 |

### 단계 4. 코드 생성

1. MATLAB 프로젝트를 연 상태에서 모델을 열고 **Ctrl+B**(또는 `slbuild('otmc_ctrl')`).
2. 끝나면 코드 생성 보고서(`html/`)가 열린다. **코드 지표, 추적성, 경고**를 확인하고 사진을 남긴다.
3. 생성 폴더(`work/codegen/otmc_ctrl_ert_rtw/`)에서 2장 표의 파일을 확인한다.

### 단계 5. SIL 시험 (코드가 모델과 같은지)

- 모델에서 **SIL(Software-in-the-loop)** 모드로 같은 시나리오를 돌린다: 일반 시뮬레이션(MIL)과 SIL 출력이 같은지 Simulation Data Inspector로 비교한다.
- 같으면 "생성 코드가 모델과 동등하다"는 증거가 된다. **면접용 포트폴리오 소재로 좋다.**
- PIL(보드 위 시험)은 F446RE가 보드로 등록돼 있지 않아 ❓ 가능한지 모른다.

### 단계 6. STM32 쪽 프로젝트 (CubeMX → CubeIDE)

1. CubeMX에서 F446RE 프로젝트를 만든다. 이미 `cubemx/can_test/`에 CAN 시험 프로젝트가 있다. 그 `.ioc`를 복사해서 시작하면 클럭, CAN 설정을 재사용한다.
2. **FreeRTOS(CMSIS-RTOS v2)** 켠다. FreeRTOS를 쓰면 HAL의 시간 기준을 SysTick이 아닌 **다른 타이머(예: TIM6)** 로 바꾼다. `can_test`에는 이미 `stm32f4xx_hal_timebase_tim.c`가 있어 그렇게 돼 있다.
3. 주변장치: TIM(PWM 2개, 엔코더 2개: 2026-11-16 결정, FL과 RR), CAN1, USART6(HC-05), GPIO(TB6612 방향, STBY). 핀은 [pin-assignment.md](pin-assignment.md)(제안).
4. 생성된 프로젝트에 **생성 코드 폴더**(`app/`)와 `otmc_io.c/.h`를 추가하고 include 경로에 넣는다. `ert_main.c`는 넣지 않는다.

### 단계 7. 태스크 구성 (RTOS 연결)

모델의 `otmc_ctrl_step()`은 **한 태스크에서만, 일정 주기로** 부른다.

| 태스크 | 주기 / 트리거 | 하는 일 | 우선순위 |
| --- | --- | --- | --- |
| `ControlTask` | 10 ms (`vTaskDelayUntil`) | 큐에서 최신 지령 읽기 → 엔코더 값 읽기 → `otmc_ctrl_step()` → PWM, 방향 쓰기 | 가장 높음 |
| `CanRxTask` | CAN 수신 인터럽트 → 큐 | 프레임 검증(체크섬) 후 `Vref` 큐로 전달, 프레임 수신 시각 갱신 | 중간 |
| `BtRxTask` | UART 수신 인터럽트 → 큐 | 블루투스 명령 프레임 검증, 큐로 전달 | 중간 |
| `LogTask` (선택) | 100 ms | OLED, 디버그 출력 | 낮음 |

원칙:

- **태스크 사이는 큐로 값을 넘긴다.** 전역 변수를 직접 공유하지 않는다.
- 인터럽트 안에서는 `...FromISR` 계열 API만 쓴다. 인터럽트 우선순위는 FreeRTOS가 허용하는 범위(`configMAX_SYSCALL_INTERRUPT_PRIORITY` 이하)에 둔다.
- 입력 시간 초과(CAN 프레임 두절, 블루투스 끊김)는 **모델 안의 Stateflow가** 판단하도록, 마지막 수신 후 경과 시간을 모델 입력으로 준다.
- 모델 안의 안전 기능(스톨, Safe_Stop)이 RTOS 태스크 지연과 무관하게 동작하는지 시험 항목에 넣는다.
- 10 ms 안에 `step()`이 끝나는지 DWT 사이클 카운터로 측정한다 (실행 시간 여유 확인).

### 단계 8. MISRA C 점검과 문서화

- 범위: **생성 코드 + `otmc_io.c` + 직접 쓴 태스크 코드.** HAL, FreeRTOS, CMSIS는 제3자 코드라 점검에서 제외하고 그 사실과 이유를 기록한다.
- 생성 코드는 MISRA 목표를 켜도 **일부 규칙 위반이 남을 수 있다** (런타임 헤더 `rtwtypes.h` 등). 위반이 나오면 "편차 기록(deviation)"으로 남긴다. ❓
- 도구는 7장 참고.

## 4. 현재 Stateflow 점검

**재점검 결과 (14:31 저장본, 읽기 전용).** 처음 읽은 14:03 저장본은 비어 있었다. 14:31 저장본에서는 아래가 확인됐다.

| 항목 | 저장본 내용 | 판단 |
| --- | --- | --- |
| 상태 | `Init` (`entry: target_rpm = 0;`), `Run` (`entry: target_rpm = 100;`), `Safe_Stop` (`entry: target_rpm = 0;`) | ✔ 설계와 일치 |
| 기본 전이 | 기본 전이 → `Init` | ✔ |
| **상태 사이 전이** | **없음** (`Init → Run`, `Run → Safe_Stop`, `Safe_Stop → Run` 모두 아직 안 그려짐) | ✘ 아직 안 됨 |
| 데이터 | `init_done` Input 포트 1, `fault` Input 포트 2, `target_rpm` Output 포트 1 | ✔ 범위·포트 맞음 |
| 데이터 타입 | 셋 다 `Inherit: Same as Simulink port` (연결되는 블록을 따라감) | 임시. 코드 생성 전에는 명시 (`boolean`, `boolean`, `single`) |
| 액션 언어 | MATLAB | `[~fault]`는 이 언어에서 논리 NOT이라 정상 |

즉 **상태와 데이터는 맞게 만들어졌고, 남은 것은 전이 3개(조건 `[init_done]`, `[fault]`, `[~fault]`)와 입력·Scope 연결이다.** 전이가 없어서 지금 실행하면 `Init`에서 멈춘다. 기호 창의 노란 경고도 같은 이유로 남아 있을 것이다.

코드 생성 관점의 점검(저장본 기준과 지금까지의 설계 기준):

| 항목 | 상태 | 조치 |
| --- | --- | --- |
| 액션 언어 | ✔ MATLAB | `[~fault]`는 이 언어에서 논리 NOT이라 정상 |
| 솔버 | ✔ Variable-step | **Fixed-step discrete로 변경** (코드 생성 불가 사유) |
| 차트 샘플 시간 | ✔ 상속(-1) | 이산 `TS`로 명시 |
| 시스템 타깃 | ✔ `grt.tlc` | `ert.tlc`로 변경 |
| `target_rpm` 타입 | ✔ 상속(미정) | 명시적으로 `single` |
| `init_done`, `fault` 타입 | ✔ 상속(미정) | 명시적으로 `boolean` |
| 설계: `Run`에서 `target_rpm = 100` 고정 | 첫 차트용 임시값 | 이후 CAN `Vref`를 척도로 변환해 연결 (확정된 수식 `Vref/120 × RPM_MAX`) |

설계상 짚어 둘 점 (제안일 뿐 결정은 근호 님):

- **`Safe_Stop → Run [~fault]`가 즉시 복귀하면 스톨 보호가 떨게 될 수 있다.** (추천안은 4-1) 스톨 감지는 "듀티는 높은데 속도 0"인데, PWM을 끊으면 듀티가 0이 되어 스톨 조건이 풀린다. 그러면 곧바로 `Run`으로 돌아가 다시 구동하고 다시 스톨 → 반복(채터링)한다. 복귀에 **일정 대기 시간, 재시도 횟수 제한, 수동 리셋** 같은 조건을 둘지 설계 단계에서 정해야 한다. (참조 모델의 Safe_Stop 처리와 `docs/OTMC_architecture_stateflow.drawio`의 복귀 조건을 같이 확인하면 좋다.)
- 현재 3상태 차트는 시작점으로 적절하다. 코드 생성 관점의 문제는 상태 구조가 아니라 **위 표의 설정과 데이터형**이다.

### 4-1. Safe_Stop 복귀 방식 (2026-10-30 잠정 채택, 수치는 모두 TBD)

근호 님이 2026-10-30에 아래 추천안으로 일단 진행하기로 했다. 수치는 실물 스톨 시험 후 확정한다.

**문제.** 스톨 감지는 "듀티는 높은데 속도 0"이다. 감지되면 PWM을 끊는데, 그러면 듀티가 0이 되어 스톨 조건이 풀린다. 복귀 조건이 `[~fault]`뿐이면 곧바로 `Run`으로 돌아가 다시 구동하고 다시 스톨이 걸린다. 모터와 드라이버가 정지 전류(모터당 2.8 A, TB6612FNG 채널 평균 정격 1.2 A)에 반복해서 노출된다.

**세 방식 비교**

| 방식 | 장점 | 단점 |
| --- | --- | --- |
| 복귀 전 대기 시간 | 구현이 가장 단순. 식을 거치면 드라이버 발열을 줄이는 근거가 된다 | 막힌 원인이 안 풀리면 같은 일을 계속 반복한다 |
| 재시도 횟수 제한 | 반복 스톨을 끝낼 수 있다 | 제한을 넘은 뒤 어떻게 풀지 별도 방법이 필요하다 |
| 수동 리셋 | 가장 안전하다 | 자동 주행 중 일시적 걸림도 영구 정지가 되어 불편하다 |

**추천: 원인별로 다르게, 스톨은 세 가지를 모두 조합.**

| 원인 | 복귀 방식 | 근거 |
| --- | --- | --- |
| 통신 두절(CAN 프레임, BT 끊김). **2026-11-03: CAN 두절은 상한 유지, BT 두절은 서서히 감속 정지로 변경, 아래 참고** | **재연결 후 `T_STABLE` 동안 정상이면 자동 복귀** | 정지가 이미 안전한 상태이고, 하드웨어 부담이 없다. 자동 복귀가 사용성에 낫다 |
| 스톨 | **`T_RETRY_WAIT` 대기 → 재시도 → `N_RETRY_MAX`회 초과 시 `Fault_Latched`(수동 리셋 필요)** | 하드웨어(모터, 드라이버)가 위험해지는 고장이라 자동 반복을 허용하면 안 된다 |

**상태 흐름(추가되는 것은 상태 1개).**

```
Run --[stall]--> Safe_Stop (PWM 0, 대기)
Safe_Stop --after(T_RETRY_WAIT, sec) & retry_cnt < N_RETRY_MAX--> Run   (retry_cnt 증가)
Safe_Stop --after(T_RETRY_WAIT, sec) & retry_cnt >= N_RETRY_MAX--> Fault_Latched
Run에서 T_OK_RESET 동안 스톨 없이 유지 --> retry_cnt = 0
Fault_Latched --[hasChangedTo(reset_cmd, 1) & ~stall]--> Init   (상승 에지, 2026-11-03 모델에 적용)
Run --[comm_fault]--> Comm_Stop (하위 상태 Lost, Recovering)
  Lost --[~comm_fault]--> Recovering
  Recovering --[comm_fault]--> Lost
  Recovering --after(T_STABLE, sec)--> Run
```

두 폴트가 동시에 오면 스톨을 먼저 처리한다(참조 모델도 스톨 우선).

**대기 시간의 계산 근거.** 스톨 중 전류를 2.8 A, 드라이버의 연속 정격을 1.2 A로 보면, 스톨 시간 비율이 `1.2 / 2.8 ≈ 0.43` 이하여야 평균 전류가 정격 이내다. 스톨 판정 시간 `T_STALL`, 대기 시간 `T_RETRY_WAIT`일 때 `T_STALL / (T_STALL + T_RETRY_WAIT) ≤ 0.43`이므로 **`T_RETRY_WAIT ≥ 1.33 × T_STALL`** 이다. (평균 전류만 본 거친 계산이며 열 용량은 반영하지 않았다.)

**파라미터 제안값(모두 `TBD`, 실물 측정 후 확정).**

| 이름 | 제안 | 설명 |
| --- | --- | --- |
| `T_STALL` | 0.5 s 가정 | 스톨 판정 시간. 기존 설계 항목 |
| `T_RETRY_WAIT` | 2 s | 위 식에 따라 `T_STALL = 0.5 s`면 0.67 s 이상. 여유를 두고 2 s |
| `N_RETRY_MAX` | 3 회 | 일시적 걸림은 풀리고 반복 스톨은 끝낸다 |
| `T_OK_RESET` | 10 s | 이 시간 정상 주행하면 재시도 횟수를 0으로 |
| `T_STABLE` | 0.5 s | 통신 복구 후 안정 확인 시간 |

**2026-11-03 갱신: 주행 방식이 정해져 통신 두절 처리가 바뀌었다 (근호 님 결정).** 폰 블루투스 조종에 라즈베리파이의 속도 상한을 얹는 방식이다. **CAN 두절은 마지막 Vref를 상한으로 유지**하고(모터가 스스로 달리는 것이 아님), **BT 두절은 서서히 감속해 정지**한다. 이 장의 `Comm_Stop`(통신 두절) 표는 BT 두절용 `BT_Lost`로 읽는다. 구조는 [drive-control-design.md](drive-control-design.md)에 있다.

**수동 리셋 입력.** Nucleo-F446RE의 사용자 버튼(B1)이 가장 단순하다. 블루투스 리셋 명령은 명령 형식이 확정된 뒤에 추가한다.

**추가되는 것:** 상태 1개(`Fault_Latched`), 입력 `reset_cmd`, 국소 변수 `retry_cnt`(uint8), 파라미터 4개(데이터 사전). 한계: 전류, 온도 센서가 없으므로 시간 기반 추정이고, 실제 안전 여유는 스톨 시험에서 확인해야 한다.

## 5. 이 구조에서 쓰는 폴더 (제안)

```
C:\OTMC_Project\
├─ models\otmc_ctrl.slx          알고리즘 모델 (MATLAB 프로젝트에 등록)
├─ work\codegen\...              생성 직후 산출물 (git 제외)
├─ stm32\app\                    생성 코드 복사본 (git 포함, 보드로 가져가는 것)
├─ stm32\glue\otmc_io.c/.h       직접 쓴 하드웨어 연결 코드
└─ cubemx\otmc\                  CubeMX/CubeIDE 프로젝트
```

## 6. 시험(V모델)과의 연결

| 단계 | 시험 | 도구 |
| --- | --- | --- |
| 모델 | MIL: 시나리오 시뮬레이션 + 단언 | Simulink, `check_otmc_sim.m` 방식 |
| 코드 | SIL: MIL과 출력 비교 | SDI 비교 |
| 코드 품질 | MISRA 점검, 코드 지표 | 7장 |
| 통합 | 태스크 주기·지연 측정 | GPIO + 오실로스코프, DWT |
| 실물 | 모터·엔코더·CAN·BT 시험, 스톨 시험 | 보드 (근호 님 직접) |

## 7. MISRA 점검 도구 (이 PC 기준)

| 방법 | 가능 여부 | 비고 |
| --- | --- | --- |
| Embedded Coder의 MISRA C 목표 + Code Generation Advisor | ✔ 가능 (Embedded Coder 설치됨) | 설정을 점검해 줄 뿐 코드를 증명하지는 않는다 |
| Model Advisor의 MISRA 모델링 표준 점검 | ✔ **설치됨** (Simulink Check) | 모델 설정, 모델링 규칙 위주. C 코드 전체를 분석하지는 않는다 |
| Polyspace Bug Finder (MISRA 점검) | ✘ 쓸 수 없음 (설치 불가) | 대체: 아래 외부 정적 분석 |
| 외부 정적 분석(예: cppcheck의 MISRA 애드온) | 가능성 있음 ❓ | 규칙 문구 파일을 직접 준비해야 하고 규칙 일부만 검사한다 |

**C 코드를 직접 분석하는 도구(Polyspace 등) 없이는 "MISRA 만족"이라고 말하면 안 된다.** Simulink Check는 모델과 코드 생성 설정을 점검한다. 포트폴리오에는 "MISRA C 목표 설정으로 생성, 검사는 ○○로 수행, 남은 위반은 편차 기록" 식으로 사실대로 쓴다.

## 8. 자주 막히는 곳

- 타깃 또는 라이선스 오류: Embedded Coder 라이선스(확인함)와 System target file 설정 확인.
- 생성 코드가 빌드되지 않음(`rtwtypes.h` 없음): 생성 폴더의 `rtwtypes.h`를 같이 가져가지 않은 것.
- `ert_main.c`를 넣어서 `main` 중복: 제외한다.
- 코드는 만들어졌는데 보드에서 느리거나 커짐: `double`이 남아 있는지 보고서에서 확인.
- 데이터 사전 값(`RPM_MAX` 등)이 코드에 어떻게 들어가는지: 생성 보고서의 `*_data.c`와 매개변수 설정(파라미터 저장 클래스)을 확인. 값을 보드에서 바꿀 필요가 없으면 상수로 굳히는 것이 단순하다.

## 9. 확인하지 못한 것 (실제 화면·시험으로 정할 것)

1. F446RE에서 STM32 Microcontroller Blockset의 PWM, Encoder, CAN 블록이 빌드되는지 (보드 목록에는 없음).
2. 이 릴리스의 정확한 옵션 이름과 위치 (한글 UI).
3. 생성 코드가 MISRA 목표에서 어떤 규칙 위반을 남기는지 (도구 필요).
4. STM32 Microcontroller Blockset 자체에 FreeRTOS 지원 기능이 이 보드(일반 `F4xx Based`)에서 쓸 수 있는지. 위 구조는 이것과 무관하게 동작한다.
5. SIL/PIL 사용 가능 범위.

관련: [진행 상황](progress.md), [설계서](plan.md), [`study-notes/Stateflow/첫-차트-만들기.md`](../study-notes/Stateflow/첫-차트-만들기.md)
