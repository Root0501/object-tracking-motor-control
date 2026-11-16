---
title: CubeMX와 Simulink 설정 정리
date: 2026-11-10
tags: [STM32, CubeMX, Simulink, 설정, 체크리스트]
---

# CubeMX와 Simulink 설정 정리

새 하드웨어 기능을 시험할 때마다 **어디서 무엇을 설정했고 왜 그렇게 했는지**를 이 노트에 이어서 적는다. 배경 설명은 [[ioc-파일과-Simulink-연결]], [[HAL과-LL-드라이버]], [[타이머-클록-주파수-계산]]에 있다.

## 1. 설정이 있는 네 곳

| 곳 | 언제 | 무엇을 정하나 |
| --- | --- | --- |
| `stm32setup` 마법사 | 한 번 | 도구 경로(CubeMX, CubeProgrammer), STM32F4 펌웨어 패키지, GNU Tools |
| 모델 설정 (모델마다) | 모델을 만들 때 | 하드웨어 보드, `.ioc` 파일 경로, 솔버·샘플 시간, 빌드 동작 |
| CubeMX `.ioc` (하드웨어) | 기능을 추가할 때 | 칩·클록, 어떤 핀을 어떤 기능으로 쓸지, 타이머·CAN·UART의 구성값, 드라이버 계층(LL/HAL) |
| Simulink 블록 | 모델을 만들 때 | 어느 타이머·채널을 쓸지 고르기, 값의 단위, 실제로 넣고 읽는 값 |

**기준:** "하드웨어가 어떤 모양인가(핀, 주파수, 모드)"는 `.ioc`, "그 위에서 무슨 값을 주고받는가"는 블록과 모델이다. 값은 한 곳에서만 정한다(예: PWM 주파수는 `.ioc`, 듀티는 블록 입력, 샘플 시간은 모델).

## 2. 지금까지 한 설정 (시간순)

### 2-0. 마법사 (`stm32setup`)

| 항목 | 값 | 이유 |
| --- | --- | --- |
| 디바이스 패밀리 | STM32F4 | 보드가 F446RE |
| CubeMX 경로 | `C:\Users\kimgeunho\AppData\Local\Programs\STM32CubeMX` | Simulink가 `.ioc`를 읽고 코드를 만들 때 사용 |
| CubeProgrammer 경로 | `C:\ST\STM32CubeProgrammer` | 보드 다운로드(ST-LINK) |
| F4 펌웨어 패키지 | V1.28.3 (`STM32Cube\Repository`) | 레지스터·드라이버 소스(LL/HAL) |
| GNU Tools for STM32, CMSIS | 설치됨 | 컴파일러와 CMSIS 헤더 |
| Armclang, STM32CubeCLT | 건너뜀 | 필수가 아님 |

### 2-1. 모델 설정 (LED 시험부터 모든 시험 모델 공통)

| 항목 | 값 | 이유 |
| --- | --- | --- |
| 하드웨어 보드 | `STM32F4xx Based` | 목록에 `NUCLEO-F446RE`가 없어서. 칩은 `.ioc`로 지정 |
| `STM32CubeMX project file` | `cubemx/can_test/can_test.ioc` | 칩, 클록, 핀, 페리페럴 구성을 읽어 오는 곳 |
| 솔버 | 고정 스텝, 이산, 0.01 s | `otmc_ctrl`과 같은 제어 주기(100 Hz) |
| Build action | `Build` 또는 `Build, load and run` | 컴파일만 / 컴파일 후 ST-LINK로 다운로드 |
| Connectivity | `st-link`, `SWD`, 4000 kHz | Nucleo 온보드 ST-LINK |

### 2-2. `.ioc` 기본 구성 (이전에 만든 `can_test.ioc`)

| 항목 | 값 | 이유 |
| --- | --- | --- |
| 칩 / 보드 | `STM32F446RETx` / `NUCLEO-F446RE` | 사용 보드 |
| 클록 | HSE 8 MHz(ST-LINK) → PLL → 84 MHz | 모든 타이머 클록 84 MHz가 됨([[타이머-클록-주파수-계산]]) |
| CAN1 | PB8(RX)/PB9(TX), 500 kbps(프리스케일러 6, BS1 11, BS2 2) | 라즈베리파이와 통신 |
| USART2 | PA2/PA3, ST-LINK 가상 COM | PC 연결(디버그) |
| PA5 | GPIO 출력(LD2) | LED 시험 |
| TIM5 | HAL 시간 기준 | `HAL_Init`이 쓰는 시간 기준 |
| 드라이버 | GPIO, DMA, RCC, USART = LL, CAN = HAL | Simulink 블록이 LL 방식으로 접근 |

### 2-3. LED 깜빡임 시험 (`nucleo_f446_test.slx`)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| Simulink 블록 | `Pulse Generator`: 샘플 기반, 기간 100, 폭 50, 샘플 시간 0.01 | 0.01 s × 100 = 1 s 주기 |
| Simulink 블록 | `Digital Port Write`: `GPIOA`, 핀 `[5]` | LD2가 PA5에 연결됨 |
| CubeMX | (추가 설정 없음) | PA5는 `.ioc`에 이미 GPIO 출력 |

### 2-4. PWM 시험 (`nucleo_pwm_test.slx`)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | TIM1 Clock Source `Internal Clock` | 타이머를 내부 84 MHz 클록으로 구동 |
| CubeMX | TIM1 `Channel1` = `PWM Generation CH1` | CH1을 PWM 출력으로 사용. 핀 PA8이 자동 배정됨 |
| CubeMX | Prescaler 0, Counter Period 4199, Counter Mode Up | 84 MHz ÷ 4200 = 20 kHz, 듀티 4200단계 |
| CubeMX | auto-reload preload Enable | 주기 값을 바꿀 때 PWM 한 주기가 끝난 뒤 반영(중간에 파형이 깨지지 않음) |
| CubeMX | PWM mode 1, Pulse 0 | 카운터가 비교값보다 작은 동안 출력 High. 시작 듀티 0 |
| CubeMX | Driver Selector `TIM1` = `LL` | 모델 코드가 LL 방식으로 접근 |
| CubeMX | `MX_TIM1_Init`의 `Visibility (Static)` 끄기 | `ert_main.c`가 다른 파일에서 `MX_TIM1_Init()`을 호출 |
| Simulink 블록 | `PWM Output`: Timer module `TIM1`, Duty cycle unit `Percentage`, 채널 1 | 쓸 타이머·채널 선택. `otmc_ctrl`의 `duty`(0~100)와 같은 단위 |
| Simulink 블록 | 나머지 옵션(주기 입력, MOE 입력, CC1E 등)은 끔 | 주파수는 `.ioc`(ARR)에서 정하고 이번 시험에는 필요 없음 |
| Simulink 블록 | `Constant` 25, 50, 75 | 듀티 입력 |

### 2-5. Encoder 시험 (`nucleo_encoder_test.slx`, 진행 중)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | TIM3 `Combined Channels` = `Encoder Mode` | CH1·CH2 입력을 쿼드러처(A/B)로 해석. 방향 판별과 에지 카운트를 하드웨어가 처리(CPU 개입 없음) |
| CubeMX | `Encoder Mode` = `TI1 and TI2` | A, B 두 신호의 **모든 에지**를 센다(x4). 분해능이 TI1만 세는 방식(x2)의 2배 |
| CubeMX | Prescaler 0 | 모든 에지를 그대로 카운트 |
| CubeMX | Counter Period 65535 | 16비트 최대. 카운트가 0~65535를 순환하고 오버플로 처리는 차이 계산에서 맡음 |
| CubeMX | 채널 1·2: Polarity `Rising Edge`, IC Selection `Direct`, 분주비 `No division`, Input Filter 0 | 극성 반전 없음(회전 방향이 반대면 여기나 배선으로 바꿈), 입력 핀에 직접 연결, 필터 없음(실제 모터 신호에 지터가 있으면 올림) |
| CubeMX | 핀 PA6 = `TIM3_CH1`, PA7 = `TIM3_CH2` | TIM3의 엔코더 입력 핀(Arduino D12, D11) |
| CubeMX | Driver `TIM3` = `LL`, `MX_TIM3_Init` static 끔 | PWM 때 겪은 오류 2·3과 같은 이유를 처음부터 반영 |
| Simulink 블록 | `Encoder`: Timer module = `TIM3` | 읽을 카운터를 고른다. 기본값 `TIM1`은 PWM이 쓰고 있어 반드시 바꿔야 함 |
| Simulink 블록 | `Enable timer counter direction output` 켜기(예정) | 증가/감소 방향(0 = 증가, 1 = 감소)을 같이 받아 방향을 확인 |
| Simulink 블록 | `Enable timer counter reset input` 끔 | 속도는 카운트 **차이**로 구하므로 리셋이 필요 없음 |
| Simulink 블록 | Sample time `-1` | 모델 기본 샘플 시간(0.01 s) 상속 |
| Simulink 모델 | `Dir` → `Digital Port Write`(`GPIOA`, `[5]`) | 방향(0 증가, 1 감소)을 LD2로 눈으로 확인. LD2는 PA5 |
| Simulink 모델 | `Count` → `Terminator` | 값을 볼 방법이 아직 없어 출력 포트만 막아 둠. 연결하지 않으면 경고 |
| Simulink 모델 | `Constant 75` → `PWM Output`(TIM1) 유지 | 20 kHz 펄스가 A상 대신 쓰는 신호원 |
| 배선 | PA8(D7) → PA6(D12) 점퍼, PA7(D11) → GND 또는 3V3 | PWM을 A상에 넣고 B상 레벨을 고정. **주의: 이 배선은 한 방향으로 계속 세지 않는다.** B가 고정이면 A의 상승 에지는 한 방향, 하강 에지는 반대 방향으로 세어 카운트가 ±1로 흔들리고(순 0), 방향 비트는 마지막 에지를 따라간다. 방향 비트 값이 B 레벨에 따라 바뀌는지로 TIM3이 A와 B를 읽는지만 확인할 수 있다 |

### 시험 결과 (2026-11-10, 사진 `portfolio/images/80`)

PA8(D7) PWM → PA6(D12), 모델은 `Dir` → LD2. B상(PA7, D11) 레벨만 바꿔 LD2를 봤다.

| B상(PA7) | LD2 | 해석 |
| --- | --- | --- |
| GND (Low) | 꺼짐 | 방향 비트 0 (증가) |
| 3V3 (High) | **켜짐** | 방향 비트 1 (감소) |
| A 점퍼를 뺌(PA6 부유) | 켜짐 | 잡음 에지가 들어와 값이 불규칙. 의미 없음 |

A의 에지가 같은데 B 레벨만 바꿨더니 방향이 바뀌었다. 즉 TIM3이 A와 B를 모두 읽고 엔코더 모드가 동작한다. 확인하지 못한 것: 카운트 값의 크기, 90° 어긋난 실제 엔코더 신호에서 한 방향으로 계속 세는지, 5 V 엔코더 신호.

TIM3을 고른 이유: 16비트 일반 타이머이고 PA6/PA7을 쓴다. TIM1은 PWM, TIM5는 HAL 시간 기준이다. 모터 4개의 엔코더 배정은 핀 배치를 정할 때 다시 한다.

### 2-6. UART 전송 시험 (`nucleo_encoder_uart_test.slx`, 진행 중)

엔코더 카운트를 PC에서 숫자로 보려고 ST-LINK 가상 COM(USART2)으로 보낸다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음. USART2 Asynchronous, PA2/PA3, 115200 8N1, LL, static 꺼짐 | 이미 맞게 되어 있음 |
| Simulink 블록 | `UART/USART Write`: module **USART2**, blocking 끔, `Specify length` 끔 | 기본값 USART1은 `.ioc`에 없음. blocking을 끄면 전송을 기다리지 않아 10 ms 제어 루프가 멈추지 않음 |
| Simulink 블록 | `Byte Pack`: 출력 `uint8`, 입력 `{'uint8','uint32','uint8'}`, 정렬 1 | 헤더·카운트·방향을 패딩 없이 6바이트 벡터로 묶음 |
| Simulink 블록 | `Constant` 170, 출력 데이터형 `uint8` | 프레임 시작 표식. 기본 `double`은 Byte Pack 입력과 안 맞음 |
| Simulink 블록 | `Dir` → `Data Type Conversion`(`uint8`) → Byte Pack 3번 입력 | `Dir` 출력이 `boolean`이라 `uint8` 입력과 불일치 오류가 났음(`images/81`, `82`). 원래 `Dir` → `Digital Port Write`(LD2)는 `boolean` 그대로 유지 |
| PC | `scripts/read_encoder_uart.m` (`serialport`, 115200) | 6바이트 프레임을 읽어 카운트·방향을 해석. 헤더 170이 6바이트 간격으로 이어질 때만 프레임으로 인정 |

프레임 크기: 1 + 4 + 1 = 6바이트, 100 Hz면 초당 600바이트라 115200 baud(약 11.5 kB/s)로 충분하다.

### 2-7. CAN 시험 (`nucleo_can_test.slx`, 진행 중)

이전 모델 `can_test.slx`(2026-10-27에 F446RE용 빌드에 성공했던 기록이 있음)를 복사해서, **현재 `.ioc`로도 CAN 블록이 빌드되는지** 확인했다. 결과(2026-11-16): **빌드 성공**, `nucleo_can_test.bin` 10,320 B, 생성 코드가 `MW_CAN_ReceiveMessage`, `stm_can_hal.h`를 쓰고 `stm32f4xx_hal_can.c`가 컴파일됨(사진 `portfolio/images/92`).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX (`can_test.ioc`) | CAN1, PB8(RX)/PB9(TX), 500 kbps(프리스케일러 6, BS1 11, BS2 2), 드라이버 HAL, `MX_CAN1_Init` static 꺼짐 | 라즈베리파이와의 통신 속도. LL에는 CAN 드라이버가 없는 것으로 알고 있어 HAL(확인 필요). `.ioc`에서 확인한 값 |
| Simulink 블록 `CAN Write` | CAN1, Transmit, 식별자 100(입력), 데이터 길이 8(입력), 원시 데이터 `uint8[8]`, Timeout 0.001 s | 이전 모델에 저장된 값(모델에서 읽음) |
| Simulink 블록 `CAN Read` | CAN1, Receive, FIFO 0, 표준 11비트 식별자 | 같음 |
| 모델 설정 | `STM32F4xx Based`, `can_test.ioc`, Build action `Build` | 빌드만 확인하려고(보드에 올리지 않음) |
| 보드 설정의 CAN 그룹 | `Accept all messages (in FIFO 0)` 켜짐, 인터럽트 꺼짐 | 폴링으로 FIFO 0을 읽는다 |

**다음(제안):** CubeMX에서 CAN1 동작 모드를 `Loopback`으로 바꾸고, 보드가 보낸 프레임을 스스로 받아 UART로 확인한다. 이 방법이면 SN65HVD230이나 다른 CAN 노드 없이 송수신을 시험할 수 있다. 동작은 RM0390 Rev 9 30.5절(1023~1024쪽)로 확인했다([[bxCAN-루프백-모드]]). 모드 이름과 위치는 CubeMX 화면에서 확인한다.

## 3. 새 주변장치를 추가하는 순서 (체크리스트)

1. **CubeMX**
   - Pinout & Configuration에서 핀·모드·파라미터를 설정한다(타이머 주파수는 여기서 정함).
   - Project Manager > Advanced Settings: Driver Selector에서 그 주변장치를 `LL`로, Generated Function Calls에서 `Visibility (Static)`을 끈다.
   - `Ctrl+S`로 저장(`GENERATE CODE`는 누르지 않음).
2. **Simulink**
   - 블록을 놓고 Timer module·채널·단위를 고른다.
   - 빌드한다. 오류가 나면 메시지의 조치대로 `.ioc`를 고친다.
3. **확인**
   - 멀티미터나 LED 같은 눈에 보이는 방법으로 동작을 확인한다.
   - 이 노트의 2절에 설정과 이유를 추가한다.
