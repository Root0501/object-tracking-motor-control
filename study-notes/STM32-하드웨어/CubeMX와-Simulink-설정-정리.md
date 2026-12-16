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

#### 2-7b. 루프백 설정 (2026-11-16, 화면과 `.ioc`에서 확인한 값)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | CAN1 > Parameter Settings > Advanced Parameters > Operating Mode = `Loopback` (`.ioc`에 `CAN1.Mode=CAN_MODE_LOOPBACK`) | 보낸 프레임을 수신 쪽으로 되돌려 트랜시버·다른 노드 없이 송수신 확인. 실제 버스 시험 때는 `Normal`로 되돌린다 |
| CubeMX | Prescaler 6, BS1 11 Times, BS2 2 Times → 500000 bit/s(비트 시간 2000 ns, 시간 단위 142.857 ns), 재동기 점프 1 | 라즈베리파이와 맞출 속도. 루프백에서도 값은 그대로 두어 `Normal` 전환 때 다시 안 만진다 |
| CubeMX | Time Triggered, Automatic Bus-Off, Wake-Up, Retransmission, Receive FIFO Locked, Transmit FIFO Priority 모두 `Disable` | 기본값 그대로. 이번 시험에 필요 없음 |
| 모델 설정 | Build action `Build, load and run`, `STM32CubeMX project file` = `C:\OTMC_Project\cubemx\can_test\can_test.ioc`, 장치 `STM32F446R(C-E)Tx`, Connectivity `st-link`, SWD, 4000 kHz, 다운로드 전 플래시 전체 삭제 켜짐 | 이전 빌드 확인 때는 `Build`였다. 이번에는 보드에 올려야 동작을 볼 수 있다 |
| Simulink 블록 `CAN Read` | Module `CAN1`, Operation mode `Data`, Output type `Unpacked`, Read source `FIFO 0`, 식별자 유형·원격·수신 FIFO 채움·상태 출력 모두 끔, Timeout 0.001, Sample time -1 | FIFO 0에서 8바이트 데이터를 읽음. 출력 포트는 3개(출력1 `uint8` 8×1 데이터, 출력2 `uint8` 스칼라, 출력3 `uint32` 스칼라). 출력2·3의 의미는 UART 값을 보고 확인(TODO) |
| Simulink 블록 `CAN Write` | Module `CAN1`, 식별자 100(입력 포트), 데이터 길이 8(입력 포트), 표준 11비트, Raw data, Timeout 0.001, Sample time -1 | 모델에서 읽은 값. 입력은 `uint8[8]` 데이터, 길이(8), 식별자(100) |

#### 2-7c. 루프백 확인용 모델 구성 (2026-11-16, 화면과 생성 코드에서 확인한 값)

보낸 것이 돌아오는지를 PC에서 숫자로 보려고 만든 구성이다. 읽는 법은 [[CAN-루프백-UART-값-읽는-법]].

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| 모델 설정 | 고정 스텝, 이산, 스텝 크기 0.01 | 이전 시험과 같은 100 Hz. 송신, 수신, UART 프레임이 한 주기에 한 번씩 돈다 |
| 모델 설정 | 시작 0, 정지 시간 10.0 | 기본값. 보드에서 10초 뒤에 멈추는지는 확인하지 못했다(TODO, 우리는 3초씩만 받았다) |
| Simulink 블록 | `Counter Free-Running`: 비트 수 8, 샘플 시간 0.01 | 매 스텝 1씩 늘고 255 다음 0으로 돈다. 출력이 `uint8`이라 첫 데이터 바이트로 바로 쓰고, 값이 순서대로 오는지로 "새 메시지가 왔는지"를 구분한다. 샘플 시간은 이 블록에 직접 줘야 한다 |
| Simulink 블록 | `Constant`(`zeros(1,7,'uint8')`) + `Mux`(입력 2개) → `CAN Write` `Data` | `CAN Write`는 `uint8` 8바이트를 받는다. 카운터 1개 + 0 7개로 8바이트를 만든다(컴파일 결과 `uint8` 8개) |
| Simulink 블록 | `Constant1` = 8 → `Length`, `Constant2` = 100 → `Id` | 데이터 길이 8(CAN 한 프레임 최대), 식별자 100(임의 선택, 11비트 범위) |
| Simulink 블록 | `CAN Read`/`CAN Write`에서 **상태 출력**과 **FIFO 수준 출력**을 켬 | 1차 시험에서 수신이 없었는데도 성공처럼 보였다. `CAN Read`는 FIFO가 비면 값을 쓰지 않고 반환값만 1로 주므로, 반환값(상태)을 봐야 수신 여부를 알 수 있다. FIFO 수준은 송신 메일박스가 차는지, 수신이 쌓이는지 보려는 것이다 |
| Simulink 블록 | `Byte Pack`: 출력 `uint8`, 입력 8개 `{'uint8','uint8','uint8','uint32','uint32','uint8','uint32','uint8'}`, 정렬 1 | 헤더, 데이터 8, 길이, 식별자, 수신 FIFO, 수신 상태, 송신 FIFO, 송신 상태를 빈칸 없이 24바이트로 붙인다. 정렬 1이라 패딩이 없어 PC 파서의 바이트 위치가 고정된다 |
| Simulink 블록 | `Constant` 170 (`uint8`) → `Byte Pack` 1번 | 프레임 시작 표식. 파서는 170이 24바이트 간격으로 이어질 때만 프레임으로 인정한다 |
| Simulink 블록 | `UART/USART Write`: module `USART2`, `Specify length` 끔, blocking 끔, `Output status` 끔 | USART2가 ST-LINK 가상 COM이라 PC로 나간다. 입력 폭(24)이 고정이라 길이 지정이 필요 없다. blocking을 끄면 전송을 기다리지 않아 10 ms 주기가 멈추지 않는다 |
| PC | `scripts/read_can_uart.m` (`serialport`, 115200) | 24바이트 프레임을 분해해 상태와 값을 출력. 보드 없이 하는 파서 자체 시험 포함 |

저장본 확인(2026-11-16): `nucleo_can_test.slx`에 위 설정(`CAN Read` 상태·수신 FIFO 출력, `CAN Write` 상태·송신 FIFO 출력, `Byte Pack` 8입력)이 반영되어 있다.

#### 2-7d. 루프백이 동작하게 한 마지막 조건 (2026-11-16, 시험 결과로 확인)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| 배선(확인용, 풀업 적용 뒤 불필요) | **PB8(Arduino D15, CN5 맨 위)을 3V3에 점퍼로 연결**한 뒤 리셋 | 트랜시버가 없어 CAN1_RX(PB8)가 떠 있으면 코어가 초기화 모드(MSR `INAK` = 1)를 못 벗어났다. RX를 High(열성)로 잡으니 코어가 시작하고 송수신이 됐다. 루프백이어도 필요했다(실측, RM0390 문장만으로는 알 수 없었음) |
| CubeMX | CAN1 GPIO Settings에서 **PB8(`CAN1_RX`) `Pull-up`** (`.ioc`: `PB8.GPIO_PuPd=GPIO_PULLUP`, 생성된 `stm32f4xx_hal_msp.c`에서 PB8만 `GPIO_PULLUP`, PB9는 `NOPULL`) | 점퍼 대신 영구 해결. 트랜시버 없이도 CANRX가 High로 잡혀 코어가 시작한다(4차 시험 성공). 트랜시버를 연결하면 SN65HVD230의 RXD가 High를 잡아 주므로 해가 없을 것으로 보지만 실제 버스에서 확인 전 |
| 진단 도구 | STM32CubeProgrammer, ST-LINK Hot plug, Device memory `0x40006400`, 크기 `0x20`, 32비트 | 실행 중인 보드의 CAN1 레지스터를 읽는다. MSR `INAK`, BTR `LBKM`, TSR 메일박스 상태를 확인 ([[CAN-루프백-UART-값-읽는-법]] 7절) |

### 2-8. TIM2 엔코더(RR)와 TIM1 CH2 PWM(오른쪽) 추가 (2026-11-16, CubeMX 화면과 `.ioc`로 확인)

핀 배정은 [pin-assignment](../../docs/pin-assignment.md). 아래 값은 TIM3 엔코더(2-5)와 TIM1 PWM(2-4)의 설정을 그대로 따른 것이고, 근호 님의 CubeMX 화면과 저장된 `.ioc`로 확인했다(아래 "확인").

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | TIM1 `Channel2` = `PWM Generation CH2` (핀 PA9 = `TIM1_CH2`) | 오른쪽 모터 PWM. 왼쪽(CH1, PA8)과 같은 타이머라 둘이 같은 20 kHz와 같은 주기로 동작 |
| CubeMX | TIM1 공통 값은 그대로(Prescaler 0, Counter Period 4199, auto-reload preload Enable) | 두 채널이 주기를 공유한다. 채널 2의 PWM mode 1, Pulse 0은 채널 1과 같게 |
| CubeMX | TIM2 `Combined Channels` = `Encoder Mode`, `Encoder Mode` = `TI1 and TI2` | A, B 모든 에지를 세는 x4 방식(TIM3과 같음) |
| CubeMX | TIM2 Prescaler 0, Counter Period **4294967295**(32비트 최대) | TIM2는 32비트 타이머라 카운터가 0 ~ 4294967295를 순환한다. 변환 설계의 `int32` 차이 계산과 맞춤([rpm-meas-design](../../docs/rpm-meas-design.md)) |
| CubeMX | TIM2 채널 1, 2: Polarity `Rising Edge`, IC Selection `Direct`, 분주비 `No division`, Input Filter 0 | TIM3과 같게. 신호에 지터가 있으면 필터를 올린다 |
| CubeMX | 핀 PA0 = `TIM2_CH1`, PA1 = `TIM2_CH2` | 엔코더 RR A, B. **PA5가 아닌지 확인**(PA5는 LD2, TIM2_CH1을 PA5로 배정하는 경우가 있음) |
| CubeMX | Driver Selector `TIM2` = `LL`, `MX_TIM2_Init`의 `Visibility (Static)` 끔 | 10(PWM)의 오류 2, 3과 같은 이유 |
| Simulink | `PWM Output` 블록 2개(Timer `TIM1`, 채널 1과 2), `Encoder` 블록 2개(`TIM3`, `TIM2`) | 블록 구성과 `TIM2`의 `Count` 데이터형은 만들어 컴파일한 뒤 확인(TODO) |

확인 (2026-11-16, CubeMX 화면과 `can_test.ioc`):

- **TIM1:** `TIM1.Channel-PWM Generation2 CH2=TIM_CHANNEL_2`, 핀 `PA9 = TIM1_CH2`(채널 1은 PA8). `Period` 4199와 auto-reload preload Enable은 그대로. 채널 2의 PWM mode와 Pulse는 기본값이라 `.ioc`에 따로 저장되지 않는다.
- **TIM2:** `TIM2.EncoderMode=TIM_ENCODERMODE_TI12`, Prescaler 0, Counter Mode Up, **Counter Period 4294967295**, Clock Division No Division, auto-reload preload Disable, 채널 1·2 모두 Rising Edge, Direct, No division, Input Filter 0. 핀 `PA0 = TIM2_CH1`, `PA1 = TIM2_CH2`(PA5로 잡히지 않았다).
- **Project Manager:** Driver `TIM1`, `TIM2`, `TIM3` 모두 LL, `MX_TIM2_Init`은 rank 8, `Visibility (Static)` 꺼짐.
- **남은 것:** Simulink 블록 구성(`PWM Output` 채널 2, `Encoder` TIM2)과 빌드(TODO).

### 2-9. 두 엔코더·두 PWM 시험 모델 `nucleo_dual_test` (2026-11-16, 빌드와 보드 시험 완료)

`nucleo_encoder_uart_test`를 복사해 만든다. 임시 복사본(`Save As`로 다른 이름)에서 같은 변경을 하고 **컴파일**한 결과이며 빌드와 보드 실행은 하지 않았다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| Simulink 블록 | `PWM Output`: 채널 2를 켬(`EnableChannel2`) | 한 블록에서 채널을 켜면 듀티 입력 포트가 하나 더 생긴다(컴파일로 입력 2개 확인, 둘 다 `double`). 입력 1 = 왼쪽(PA8), 입력 2 = 오른쪽(PA9) |
| Simulink 블록 | `PWM Output`의 Sample time은 **설정창에 항목이 없다** | 마스크 파라미터 `SampleTime`(기본 0.1)이 있지만 `Visible = off`, `Enabled = off`라 화면에서 바꿀 수 없는 숨은 값이다(2026-11-16 마스크 속성으로 확인). 이 값이 무엇에 쓰이는지는 확인하지 못했다. 임시 복사본에서 0.1, -1, 0.01로 바꿔도 컴파일은 모두 통과했고, 이전 PWM 시험의 생성 코드에서 PWM 호출은 기본 주기(0.01) 단일 `step` 안에 있었다. 그래서 **건드리지 않는다** |
| Simulink 블록 | `Constant` 75 → 입력 1, 새 `Constant` 25 → 입력 2 | 두 채널이 서로 다른 듀티로 나오는지 멀티미터로 구분(PA8 75 % ≈ 2.48 V, PA9 25 % ≈ 0.83 V 예상) |
| Simulink 블록 | `Encoder` 복사본: Timer module `TIM2`, direction output 켬, reset input 끔, Sample time -1 | 컴파일 결과 `Count` = `uint32`, `Dir` = `boolean`(TIM3과 같은 형) |
| Simulink 블록 | `Data Type Conversion`(`uint8`)을 하나 더 두어 TIM2 `Dir`에 연결 | `Dir`이 `boolean`이라 `Byte Pack`의 `uint8` 입력과 맞추기 위해(TIM3 때와 같은 이유) |
| Simulink 블록 | `Byte Pack` 입력 5개 `{'uint8','uint32','uint8','uint32','uint8'}`, 출력 `uint8`, 정렬 1 | 헤더 170, FL 카운트(TIM3), FL 방향, RR 카운트(TIM2), RR 방향을 빈칸 없이 11바이트로 묶음(컴파일로 출력 11개 확인) |
| 배선 | FL 엔코더 A → PA6(D12), B → PA7(D11)(기존). RR 엔코더 A → PA0(A0, CN8-1), B → PA1(A1, CN8-2). 두 엔코더 VCC → 3V3, GND → GND | 시험은 3.3 V 구동(이전 시험과 같음). RR의 A, B 색은 FL과 같게 연결해 전진 방향 부호를 비교 가능하게 |
| PC | `scripts/read_encoder2_uart.m`(`serialport`, 115200) | 11바이트 프레임을 읽어 FL, RR의 순 카운트, 속도, 전진 부호를 반영한 RPM 출력. 파서 자체 시험 포함 |

시험 결과 (2026-11-16, [포트폴리오 14](../../portfolio/14-dual-encoder-dual-pwm.md)): 빌드 성공(`nucleo_dual_test.bin` 10,936 B). 멀티미터로 25 % = 0.828 V, 75 % = 2.484 V, 20.05 kHz. `read_encoder2_uart`로 프레임 100.6개/초, RR(TIM2) 카운트 감소 -5705(5초), 방향 비트 모두 1, 32비트 순환 처리 확인. FL(TIM3)과 RR을 전진 방향으로 약 3바퀴씩 20초 동시에 돌린 시험에서 FL **+11519**, RR **-11616**(전진 부호 FL 증가, RR 감소)이 나왔다.

### 2-10. HC-05 블루투스 USART6 시험 (2026-11-23, 진행 중: CubeMX 설정은 화면으로 확인, 배선·Simulink·폰 시험은 아직)

CubeMX 화면 확인(2026-11-23, 근호 님 스크린샷): USART6 `Asynchronous`, 핀 `USART6_TX` = PC6, `USART6_RX` = PC7, Baud 9600, 8 Bits(Parity 포함), Parity None, Stop 1, Data Direction Receive and Transmit, Over Sampling 16. Project Manager에서 USART6 Driver = `LL`, `MX_USART6_UART_Init`의 `Visibility (Static)` 끔, 생성 순서 9번.

핀 배정은 [pin-assignment](../../docs/pin-assignment.md): TX = PC6(Morpho CN10-4), RX = PC7(D9, CN5-2). 앱은 아직 없고 범용 블루투스 터미널 앱으로 시험한다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | `USART6` = `Asynchronous`, 핀 PC6 = TX, PC7 = RX | USART1의 기본 핀 PA9/PA10은 PWM과 방향 핀에 쓰고, USART2(PA2/PA3)는 ST-LINK 가상 COM이라 피함 |
| CubeMX | Baud rate **9600**, 8 bit, Parity None, Stop 1 (TODO: HC-05 데이터 모드 기본값이 9600이라고 알려져 있으나 이 모듈의 값은 확인 전) | 글자가 깨지면 모듈 설정과 불일치 |
| CubeMX | Driver Selector `USART6` = `LL`, `MX_USART6_UART_Init`의 `Visibility (Static)` 끔 | 다른 주변장치와 같은 이유(3절) |
| 배선 | HC-05 `VCC` → `5V`(측정 4.78 V), `GND` → `GND`, `TXD` → PC7, `RXD` → PC6 | HC-05 전원 범위 3.6~6 V. TX와 RX는 서로 교차. 신호는 3.3 V라 레벨시프터 불필요 |
| Simulink | `UART/USART Write`와 `UART/USART Read`의 module `USART6` (TODO: 블록 파라미터와 데이터형은 모델에서 확인) | 이전 UART 시험(2-6)과 같은 블록, module만 USART6 |

Simulink 시험 모델 `nucleo_hc05_test` (2026-11-23 안내, 만들기 전, 값은 모두 계획):

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| Simulink 모델 | `nucleo_encoder_uart_test`를 `nucleo_hc05_test`로 `Save As`하고 엔코더·Byte Pack 블록은 지움 | 하드웨어 구현 설정(보드, `.ioc` 경로, 고정 스텝 0.01 s)을 그대로 물려받음 |
| Simulink 블록 | `Counter Limited`(Upper limit 25, 출력 `uint8`, Sample time 0.1) + `Constant` 65(`uint8`) → `Add`(출력 `uint8`) → `UART/USART Write` | 'A'~'Z'가 0.1 s마다 순환하며 나가서 폰 화면에서 살아 있는지와 순서를 눈으로 확인. 초당 10바이트라 9600 baud(약 960 B/s)에 여유 |
| Simulink 블록 | `UART/USART Write`: module `USART6`, blocking 끔, `Specify length` 끔 | 2-6과 같은 이유(10 ms 제어 루프가 전송을 기다리지 않게). 파라미터는 화면 확인 전(TODO) |

확인한 값(`.ioc`, 모델, 터미널 앱 화면)은 시험 후 위 표에 반영한다.

### 2-11. HC-05 AT 모드 확인용 중계 모델 `nucleo_hc05_at` (2026-11-23 안내, 만들기 전, 값은 계획)

HC-05가 폰 검색에 안 떠서 모듈 상태(역할, 보율, 이름)를 보려고 한다. USB-UART 어댑터 주문은 기록이 없어 Nucleo를 중계기로 쓴다(PC ↔ USART2(ST-LINK 가상 COM) ↔ USART6 ↔ HC-05).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | USART6 Baud **38400**(시험 뒤 HC-05 데이터 보율로 되돌림). USART2는 115200 그대로 | HC-05의 AT 모드 통신 속도가 보통 38400(확인 전) |
| Simulink 블록 | `UART/USART Read`(USART2) 데이터 → `UART/USART Write`(USART6), `Output read length`(Read)와 `Specify length of data to write`(Write)를 켜고 길이 연결 | 라이브러리 블록 파라미터를 확인함(`DataLength`, `OutputLength`, `LengthOfDataToSend`). 길이를 안 주면 Write가 배열 전체를 보내 쓰레기 값이 나감 |
| Simulink 블록 | 반대 방향으로 `Read`(USART6) → `Write`(USART2)를 하나 더 | HC-05의 응답을 PC로 돌려보냄 |
| Simulink 블록 | Read: `DataLength` 32, blocking 끔, Sample time 0.01(TODO: 길이 포트의 데이터형은 컴파일로 확인) | 응답 한 줄(수십 바이트)을 놓치지 않는 크기와 주기(추정) |
| PC | `serialport(COMx, 115200)`, 터미네이터 CR+LF로 `AT` 전송 | 기존 스크립트와 같은 방식 |

시험 기록(2026-11-23, 근호 님 MATLAB 화면): ① HC-05 연결 상태에서 `AT` 보내기 → 응답 없음(시간 초과). ② PC6과 PC7을 점퍼로 이은 루프백 → 응답 없음. ③ 모델을 `Read`(USART2) → `Write3`(USART2) 에코로 바꾸면 `AT` + CR/LF 4바이트가 4바이트로, 이어서 32바이트를 보내면 합계 36바이트로 돌아옴. 결론: USART2 `Read`/`Write`와 길이 연결은 정상이고(Data length 32여도 4바이트가 통과함), 문제는 USART6 쪽(PC6 위치 또는 연결, 또는 HC-05)에 있다. PC6 위치는 도통으로 확인했다(CN10-3이 `SCL/D15`와 울림 = PB8, 따라서 CN10-4 = PC6). ④ 점퍼를 CN10-4(PC6)와 PC7(D9)에 연결한 USART6 루프백에서 `AT` + CR/LF 4바이트가 PC까지 돌아옴(`n = 4`) → 중계 경로(PC ↔ USART2 ↔ USART6) 전체 정상. 루프백은 양쪽 보율이 같으면 성공하므로 USART6 보율 38400 설정은 이 시험으로 검증되지 않는다. ⑤ HC-05를 AT 모드(LED 2초에 한 번)로 연결해 `AT`를 보내도 응답이 없었다. CubeMX 화면은 38400이었지만 저장된 `.ioc`는 `USART6.BaudRate=9600`이었다(`Ctrl+S` 누락, 빌드는 저장된 `.ioc`를 읽음). 저장 후 다시 빌드·시험하자 **`OK`(+ CR/LF) 4바이트 응답**이 왔다(2026-11-23). 교훈: CubeMX 화면 값이 아니라 저장된 `.ioc`를 `Select-String`으로 확인한 뒤 빌드한다.

HC-05 상태 읽기 결과(2026-11-23, AT 명령 응답 화면): `VERSION:3.0-20170601`, `NAME:HC-05`, **`ROLE:1`(마스터)**, `UART:9600,0,0`(데이터 보율 9600, 정지 1, 패리티 없음), `PIN:"1234"`, `STATE:INITIALIZED`, `CMODE:0`, `ADDR:98D3:41:F6ECC1`. 해석: 마스터 역할이라 폰이 검색할 수 없었고(LED는 빠르게 깜빡였지만 페어링 대기가 아님), 데이터 보율 9600은 처음 CubeMX 값과 맞았다. 조치 계획: `AT+ROLE=0`, `AT+CMODE=1`, `AT+RESET` 후 USART6를 9600으로 되돌려 다시 빌드.

### 2-12. HC-05 받기(폰 → Nucleo) 에코 시험 `nucleo_hc05_echo` (2026-11-24 안내, 만들기 전, 값은 계획)

CubeMX 변경 없음(USART6 9600 8N1, LL). `.ioc`의 `USART6.BaudRate=9600`을 `Select-String`으로 확인한 뒤 빌드한다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| Simulink 모델 | `nucleo_hc05_at`를 `nucleo_hc05_echo`로 `Save As`, USART2 `Read`·`Write3`과 `Read → Write2` 선을 지움 | 이번 시험은 폰 ↔ HC-05 ↔ Nucleo만 쓴다 |
| Simulink 블록 | `Read1`(USART6, Data length 32, blocking 끔, `Output read length` 켬, Sample time 0.01)의 `Data`·`Length`를 `Write2`(USART6, `Specify length of data to write` 켬, blocking 끔)에 연결 | 폰이 보낸 글자를 그대로 돌려보냄. 폰 화면에 보낸 글자와 돌아온 글자가 같이 보여 받기와 보내기를 한 번에 확인. 같은 블록 조합이 USART2 에코(2-11)에서 4바이트와 32바이트로 확인됨 |
| 폰 앱 | Serial Bluetooth Terminal에서 입력창에 글자를 보냄 | 앱의 줄 끝(newline) 설정에 따라 CR/LF가 붙을 수 있음 |

시험 결과(2026-11-24, 근호 님 폰 화면): 빌드 성공. `A`, `B`, `hello`, 46자 문자열, `A` 연속 전송 모두 같은 글자가 돌아옴(손실 없음). 폰 앱 시각 기준 왕복 약 29\~37 ms가 많았고 170\~356 ms도 보임. Data length 32의 `Read`가 1글자도 통과하는 것은 USART2 에코(2-11)와 같다.

### 2-13. TB6612 방향·STBY GPIO와 `nucleo_motor_test` 로직 레벨 시험 (2026-11-24 안내, 만들기 전, 값은 계획)

핀 배정은 [pin-assignment](../../docs/pin-assignment.md). 이번에는 TB6612를 연결하지 않고 Nucleo 핀의 전압만 멀티미터로 확인한다(`VM` 전원 없음).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | PB5(왼쪽 IN1), PB10(왼쪽 IN2), PA10(오른쪽 IN1), PA4(오른쪽 IN2), PB0(STBY)을 `GPIO_Output`으로 지정 | 같은 모듈의 A, B 입력을 묶어 쓰므로 방향 4개 + STBY 1개 |
| CubeMX | 다섯 핀 모두 GPIO output level **Low**, Push Pull, No pull, Speed Low. 필요하면 User Label(`L_IN1` 등) | 시작 상태가 전부 Low면 STBY도 Low(대기)라 모터가 구동되지 않는 안전한 쪽(TB6612는 STBY가 Low면 출력이 꺼짐, 데이터시트 확인함) |
| CubeMX | Driver Selector의 GPIO는 이미 `LL`. `Visibility (Static)` 설정 없음(`MX_GPIO_Init`은 항상 생성) | 별도 조치 없음. `Ctrl+S`만 |
| Simulink 모델 | `nucleo_dual_test`를 `nucleo_motor_test`로 `Save As` | PWM 2채널(PA8, PA9)과 UART가 이미 검증됨 |
| Simulink 블록 | `Digital Port Write` 5개, 각각 `Constant`로 구동. 블록 설정창은 `Port name`(GPIOA/GPIOB 선택), `Pin number`(핀 번호 배열 `[n]`), `Access port pins as array`(체크 유지)로 구성(근호 님 화면, 2026-11-24). 기본값이 GPIOA `[0]`(= PA0, 엔코더 TIM2_CH1)이라 **반드시 바꿔야** 한다 | 정적 레벨을 만들어 멀티미터로 읽는다 |
| Simulink 블록 | `Digital Port Write1`~`5` = PB5 → GPIOB `[5]`, PB10 → GPIOB `[10]`, PA10 → GPIOA `[10]`, PA4 → GPIOA `[4]`, PB0 → GPIOB `[0]`(1회차 Constant 1, 0, 1, 0, 1). `Constant`의 데이터형은 TODO(근호 님이 설정 안 했다고 한 화면은 없음, 빌드는 성공) | 핀 번호만 적고 포트는 `Port name`으로 고른다 |
| 시험 | 1회차: PB5 = 1, PB10 = 0, PA10 = 1, PA4 = 0, PB0 = 1. 2회차: PB5 = 0, PB10 = 1, PA10 = 0, PA4 = 1, PB0 = 0 | 각 핀 약 3.3 V 또는 0 V, 두 방향 조합과 STBY 전환을 확인. PWM(PA8 75 %, PA9 25 %)은 그대로 |

**1회차 결과(2026-11-24, 근호 님 멀티미터, GND는 CN6):** D4(PB5) 3.3 V, D6(PB10) 0 V, D2(PA10) 3.3 V, A2(PA4) 0 V, A3(PB0, STBY) 3.3 V. 5핀 모두 기대와 일치(전압 소수점 값은 TODO). 
**2회차 결과(Constant 전부 반대, 같은 날):** D4(PB5) 0 V, D6(PB10) 3.3 V, D2(PA10) 0 V, A2(PA4) 3.3 V, A3(PB0, STBY) 0 V. 5핀 모두 Constant를 따라 반대로 바뀜. **결론:** 방향 4핀과 STBY가 의도한 소켓(D4, D6, D2, A2, A3)에서 `Digital Port Write` 설정(GPIOB `[5]`, `[10]`, `[0]`, GPIOA `[10]`, `[4]`)대로 제어된다. 이 시험에는 TB6612와 `VM`이 없었으므로 실제 모터 방향·정지(브레이크) 동작은 아직 확인하지 않았다(모터 구동 시험은 부품·배선 후, 로직 레벨만 통과).

**시험 중 겪은 문제:** 빌드는 성공했지만 배포가 `No STM32 MCU connected`로 실패했다. 원인은 JP5 캡이 `E5V`에 있는데 `VIN` 외부 전원 없이 USB만 꽂은 것(MCU에 전원 없음). `U5V`로 되돌리자 해결([전원 노트](Nucleo-커넥터와-솔더-브리지.md)). 진단 과정: PC는 ST-LINK 정상 인식, LD1 빨강(정상), 드라이브 `FAIL.TXT` "FAILED to reset/halt the target MCU", BOOT0 점퍼로도 같음 → 전원 확인으로 해결.

### 2-14. 최상위 모델 `otmc_top`과 첫 보드 시험 (2026-11-25, 컴파일까지 확인, 보드 시험은 안내 단계)

`models/experiments/nucleo_motor_test.slx`를 `models/otmc_top.slx`로 복사해 알고리즘 모델 3개(`otmc_ctrl`, `BtParser`, `RpmMeas`)를 이었다([설계](../../docs/top-model-design.md)). **`.ioc`는 새로 고치지 않았다**(TIM1, TIM2, TIM3, USART2, USART6, GPIO는 이전 시험에서 이미 설정됨). 아래 값은 근호 님이 보낸 화면(2026-11-25)으로 확인한 것이다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX(`.ioc`) | 변경 없음. 이전 시험의 TIM1(PWM 20 kHz), TIM2·TIM3(엔코더), USART6(9600 8N1, LL), USART2(가상 COM), 방향·STBY GPIO를 그대로 사용 | 새 주변장치를 추가하지 않고 알고리즘 연결만 하는 단계라서 |
| Simulink 모델 | 고정 스텝 `FixedStepDiscrete`, 스텝 0.01 s | 알고리즘 모델들과 같은 제어 주기(100 Hz) |
| Simulink 블록 | `USART6 Read`: UART module `USART6`, Data type `uint8`, Data length `32`, Enable blocking mode 끔, Output read length 켬, Output status 끔, Sample time `0.01` | `BtParser`의 `rx_data`(uint8 32칸)와 `rx_len`. 블로킹을 끄면 100 Hz 루프가 안 멈춘다. 한 스텝 0.01 s에 9600 baud로 최대 약 10바이트가 오므로 32칸이면 충분 |
| Simulink 블록 | `Encoder_FL`(TIM3), `Encoder_RR`(TIM2): `Count` 출력은 둘 다 `uint32`, `Dir`은 `boolean` | `RpmMeas`가 `uint32` 카운터를 기대하고, 16비트 TIM3의 순환도 이 형에서 처리 |
| Simulink 블록 | `PWM_LR`(`PWM Output`, TIM1): CH1 = 왼쪽(PA8), CH2 = 오른쪽(PA9)에 `ctrl`의 `duty`(0~100)를 둘 다 연결 | 지금은 좌우 같은 듀티 |
| Simulink 블록 | `Digital Port Write` 5개: `L_IN1` = GPIOB[5], `L_IN2` = GPIOB[10], `R_IN1` = GPIOA[10], `R_IN2` = GPIOA[4], `STBY` = GPIOB[0]. 방향 상수 1, 0, 1, 0, `STBY` = `pwm_enable` | 방향은 시작값(모터 시험에서 확정), `STBY` Low = 대기이므로 PWM 차단 신호로 씀(제안) |
| Simulink 블록 | `Byte Pack` 입력 11개(`uint8` × 7, `int16` × 2, `uint32` × 2)로 19바이트 로그를 USART2로 전송 | PC에서 `scripts/read_top_log.m`로 읽어 `bt_cmd`, `duty`, `pwm_enable` 등을 확인 |

**폰 터미널 설정 주의:** 줄 끝(newline)은 `LF`만 보내야 한다. `CR+LF`이면 `$075D76\r\n`이 되어 8번째 바이트가 `\r`이라 프레임이 버려진다(BtParser는 8번째 바이트가 `\n`(10)인지 검사).

### 2-15. 모터별 PWM 4채널로 확장 (2026-11-27 핀 확정, 안내 단계: CubeMX·모델 변경은 아직, 값은 계획)

배경: FIT0450과 일반 DC 모터의 RPM이 달라 모터마다 PWM을 따로 준다([pin-assignment 6절](../../docs/pin-assignment.md)). 현재 `can_test.ioc`는 TIM1에 CH1(PA8), CH2(PA9)만 있고 `PA10`은 `R_IN1`(GPIO 출력, Locked)이다(2026-11-27 `.ioc` 확인). `PA11`, `PA12`는 쓰이지 않는다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | **먼저** PA10을 `Reset_State`로 비운다(`R_IN1` 라벨과 Locked 해제) | PA10이 GPIO 출력으로 잡혀 있으면 `TIM1_CH3`를 지정할 수 없다 |
| CubeMX | TIM1 `Channel3` = `PWM Generation CH3`(핀 PA10 = `TIM1_CH3`), `Channel4` = `PWM Generation CH4`(핀 PA11 = `TIM1_CH4`) | RL = CH3, FR = CH4. 같은 TIM1이라 CH1, CH2와 같은 20 kHz, 같은 주기(Period 4199) |
| CubeMX | CH3, CH4의 PWM mode 1, Pulse 0, Output polarity High는 CH1, CH2와 같게. TIM1 공통 값(Prescaler 0, Period 4199, auto-reload preload Enable)은 그대로 | 채널마다 값이 다르면 듀티 0~100 % 변환이 어긋난다 |
| CubeMX | PA12를 `GPIO_Output`, 라벨 `R_IN1`, 시작 Low, Push Pull, No pull, Speed Low | 오른쪽 방향 1을 PA10에서 옮김. 시작이 Low면 모터가 안 도는 안전한 쪽(2-13과 같은 설정) |
| CubeMX | 저장은 `Ctrl+S`(GENERATE CODE는 누르지 않음). Driver Selector TIM1 = `LL` 그대로 | 2-8과 같은 이유 |
| Simulink 블록 | `PWM Output`(TIM1)에서 채널 3, 4를 켬 → 듀티 입력이 4개. 입력 순서는 **채널 순서**: 1 = FL(PA8), 2 = RR(PA9), 3 = RL(PA10), 4 = FR(PA11) | 좌우 순서가 아니라 채널 순서라 **연결을 헷갈리기 쉽다** |
| Simulink 블록 | 처음에는 입력 3(RL)에 왼쪽 듀티(입력 1과 같은 신호), 입력 4(FR)에 오른쪽 듀티(입력 2와 같은 신호) | 비율을 측정하기 전이라 좌우 같은 듀티로 두고 `×비율`은 나중에 추가([todo](../../docs/todo.md)) |
| Simulink 블록 | `Digital Port Write`의 `R_IN1`을 GPIOA `[10]`에서 **GPIOA `[12]`로 변경** | 안 바꾸면 PA10 핀에 방향 신호와 PWM이 둘 다 나가려 해 충돌한다 |
| 배선 | TB6612 #1 `PWMB`(RL) → D2(PA10), #2 `PWMB`(FR) → Morpho CN10-14(PA11), #2 `AIN1`+`BIN1` → Morpho CN10-12(PA12). 기존 D2에 연결한 방향 1은 빼야 함 | 그림 2a, 2b와 [hardware-build-guide](../../docs/hardware-build-guide.md) 연결표 |
| 시험 | 멀티미터로 PA10, PA11 듀티(예: 입력 3 = 50, 입력 4 = 25), PA12 방향 Low/High 확인 후 모터 연결 시험 | 모터를 붙이기 전에 핀 레벨을 먼저 확인 |

**CubeMX 확인 (2026-11-27, 근호 님 화면과 저장된 `can_test.ioc`):** `TIM1.Channel-PWM Generation3 CH3=TIM_CHANNEL_3`, `Generation4 CH4=TIM_CHANNEL_4`가 추가됐고 `Period` 4199, auto-reload preload Enable은 그대로. 핀 `PA10 = S_TIM1_CH3`, `PA11 = S_TIM1_CH4`, `PA12 = GPIO_Output`(라벨 `R_IN1`, 화면에서 Low, Output Push Pull, No pull, Speed Low). GPIO 목록에서 PA10 `R_IN1`은 사라졌고 `Mcu.PinsNb`는 28에서 30으로 늘었다. Project Manager의 TIM1 Driver는 LL 그대로(`MX_TIM1_Init` rank 6).

**모델 시험 `nucleo_motor_test4` (2026-11-27, 근호 님 화면과 생성 코드로 확인):** `nucleo_motor_test`를 `Save As`해 `PWM Output`(TIM1)의 채널 3, 4를 켜 입력 4개(CH1 FL 75, CH2 RR 25, CH3 RL 50, CH4 FR 25)로 만들었다. `R_IN1`의 `Digital Port Write3`는 GPIOA `Pin number` `[10]` → `[12]`로 바꿨고, 생성 코드의 핀 마스크가 `4096`(비트 12)로 확인됐다. 멀티미터: `Constant5` = 0 빌드는 PA12 0 V(마스크 4096, 값 0이라 정상), `Constant5` = 1로 재빌드 후 CN10-12 **3.3 V**. PA8~PA11은 근호 님이 "맞다"고 확인했다(전압 수치는 TODO). 결과는 [시험 정리 B11](../../docs/test-summary.md).

확인되지 않은 것: CH3, CH4의 PWM mode·Pulse는 기본값이라 `.ioc`에 저장되지 않아 화면으로 확인하지 못했으나 PA10, PA11 출력이 맞다고 했으므로 동작은 문제없다. CH3, CH4의 20 kHz 주파수, `otmc_top` 반영, TB6612를 연결한 4모터 시험은 아직이다.

### 2-16. `otmc_top`에 4채널 PWM 반영 (2026-11-27 안내 단계, 만들기 전, 값은 계획)

2-15의 `nucleo_motor_test4` 핀 레벨 시험을 통과한 뒤 같은 변경을 최상위 모델에 한다. `.ioc`는 이미 바뀌었으므로 **CubeMX 변경은 없다**. 2026-11-27 모델 구조 확인(`matlab -batch`로 읽기만 함): `PWM_LR`(`PWM Output`, TIM1)은 채널 1, 2만 켜져 있고 입력 1, 2가 모두 `Ctrl1`의 출력 1(`duty`)에 연결되어 있다. `R_IN1`은 GPIOA `[10]`, 입력은 `Constant5`다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| Simulink 블록 | `PWM_LR`을 더블클릭해 채널 3, 4를 켬(`EnableChannel3`, `EnableChannel4`) → 입력 포트 CH3, CH4 생김 | `.ioc`의 TIM1 CH3(PA10), CH4(PA11)와 대응 |
| Simulink 연결 | `Ctrl1`의 `duty` 선을 CH3, CH4에도 분기해서 연결. 모든 채널이 같은 듀티 | RL, FR의 비율은 측정 전이라 아직 곱하지 않음. 입력 순서는 채널 순서(1 FL, 2 RR, 3 RL, 4 FR) |
| Simulink 블록 | `R_IN1`의 `Pin number`를 `[10]`에서 **`[12]`**로 변경(Port `GPIOA` 그대로) | PA10이 PWM CH3으로 바뀌었기 때문. 안 바꾸면 PA10에 방향 신호와 PWM이 충돌 |
| Simulink 블록 | `Constant5` 값은 1 그대로(시작값, 모터 시험에서 확정) | 이전 시험과 같은 방향 시작값 |
| 시험 | 빌드 후 모터 없이 PA10, PA11 듀티와 PA12 High를 멀티미터로 확인, 이전의 폰 명령 시험(B8, B10)이 그대로 되는지 재확인 | 4채널 변경이 기존 동작을 깨지 않는지 |

**결과 (2026-12-04):** 모델과 생성 코드에서 채널 1~4 연결과 `R_IN1` = GPIOA[12](마스크 4096)를 확인. 보드에서 PA12 3.3 V, PA10·PA11 0 V. 모터·엔코더 없이는 스톨 보호가 0.5 s 만에 PWM을 끊고 4번째에 래치되므로 `otmc_top`에서는 멀티미터로 PWM 전압을 볼 수 없다(위 표의 "PA10, PA11 듀티를 멀티미터로 확인"은 잘못된 안내였다). 핀 출력은 2-15(`nucleo_motor_test4`)에서 확인했고, `otmc_top`의 4채널 동작은 모터 연결 시험에서 본다([시험 정리 B12](../../docs/test-summary.md)).

### 2-17. TB6612 로직 배선 확인, 모터 전원 없음 (2026-12-04, 통과)

제작 지침서 단계 3. TB6612 두 모듈에 로직선만 연결하고 `VM`은 연결하지 않는다. Nucleo는 USB 전원(JP5 = `U5V`). 모델은 `nucleo_motor_test4`를 다시 올린다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(2-15의 `.ioc` 그대로) | 핀 구성은 이미 반영됨 |
| Simulink 블록 | PWM 상수 FL 75, RR 25, RL 50, **FR 10** | 네 PWM 선이 뒤바뀌면 전압으로 드러남(FR을 10으로 해 RR과 구분) |
| Simulink 블록 | `Constant3`(PB5) 1, `Constant4`(PB10) 0, `Constant5`(PA12) 1, `Constant6`(PA4) 0, `Constant7`(`STBY`) 1 | 단계 4에서 쓸 전진 시작값과 같게. `VM`이 없어 모터는 구동되지 않음 |
| 배선 | `Vcc` → 3V3, GND 공통, `STBY` 두 모듈 → PB0, 나머지는 제작 지침서 연결표 | 로직만 확인 |
| 시험 | 모듈 쪽 핀에서 멀티미터로 측정 | Nucleo 핀이 아니라 **모듈 핀**에서 재야 배선까지 확인됨 |
| 주의 | 단계 4에서 `VM`을 넣기 전에 `Constant7`(`STBY`)을 0으로 되돌려 빌드 | 1인 상태로 `VM`을 넣으면 모터가 바로 돈다 |

**결과 (2026-12-04):** 모듈 핀에서 모두 기대값과 일치(근호 님 확인, 개별 측정값 TODO). 생성 코드의 값(PWM 75/25/50/10, PB5 1, PB10 0, PA12 1, PA4 0, PB0 1)을 확인. **보드의 마지막 빌드는 `STBY` = 1이다.**

### 2-18. 모터 1개(FL)와 `VM` 전원 (2026-12-04 안내, 시험 전, 값은 계획)

제작 지침서 단계 4. FL 모터만 TB6612 #1 `AO1`(검정), `AO2`(빨강)에 연결하고, 엔코더는 3.3 V 구동으로 PA6(D12), PA7(D11)에 직접 연결한다. **이 모델에는 스톨 보호가 없다.**

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | TIM1 PWM, TIM3 엔코더, 방향 GPIO는 이미 반영됨 |
| Simulink 블록 | PWM 상수 FL, RR, RL, FR 모두 25 | 낮은 듀티에서 시작해 전류를 작게 |
| Simulink 블록 | `Constant3`(PB5) 1, `Constant4`(PB10) 0 | FL 전진 방향(건전지 시험 결과대로 배선) |
| Simulink 블록 | 1차 빌드 `Constant7`(`STBY`) 0 → `VM` 확인 뒤 2차 빌드 1 | 전원을 넣는 순간 모터가 도는 것을 막음 |
| 전원 순서 | 켤 때 USB → 스위치, 끌 때 스위치 → USB | 로직이 먼저 정해진 상태에서 `VM` 인가 |
| PC | `read_encoder2_uart("COM4", 3)` | FL 카운트 방향과 RPM 확인(100 Hz, 11바이트 프레임) |
| 시험 뒤 | `Constant7`을 0으로 빌드 | 보드에 남은 펌웨어가 다음 전원 투입 때 모터를 돌리지 않게 |


**변경 (2026-12-07):** 근호 님이 모터 4개를 모두 TB6612에 연결했다. 한 번에 한 바퀴씩 시험한다(그 바퀴의 PWM 상수만 25, 나머지 0). 순서 FL → RL → RR → FR, 마지막에 네 개 모두 25. 방향 상수는 그대로다. 안내 시점에 저장된 모델과 마지막 생성 코드(2026-12-04 16:08)는 PWM 75/25/50/10, `STBY` 1이었다.

### 2-19. 단계 5까지 제작 후 첫 시험 순서 (2026-12-07 안내, 시험 전)

절차와 결과 칸은 [hardware-test-checklist](../../docs/hardware-test-checklist.md).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | 필요한 핀은 반영됨 |
| Simulink `nucleo_motor_test4` | `STBY` 0으로 시작 → 손 시험 뒤 1, 한 바퀴씩 듀티 25 | 5 V 벅과 `VM`이 같은 배터리라 엔코더에 전원을 주면 `VM`도 켜짐 |
| Simulink `otmc_top` | 수정 없음. 방향 상수 PB5 1, PB10 0, PA12 1, PA4 0(모델 읽기로 확인) | 전진 방향, `STBY`는 `pwm_enable`이 구동 |
| PC | `read_encoder2_uart`(시험 모델), `read_top_log`(`otmc_top`) | 모델마다 UART 프레임이 다름 |


### 2-20. 폐루프 첫 시험 `otmc_top` + 폰 (2026-12-07 안내, 시험 전)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | USART6, TIM1~3, 방향 GPIO 반영됨 |
| Simulink | `otmc_top` 수정 없이 올림 | `STBY`는 `pwm_enable`이 구동, 부팅 직후에는 명령 전까지 정지 |
| 전원 순서 | 배터리 OFF에서 올린 뒤 ON | 보드에 남은 시험 빌드(`STBY` 1)가 모터를 돌리지 않게 |
| 폰 | 줄 끝 LF, 매크로 Send + Repeat Infinite + Delay 50 ms, `$000D74` 먼저 | 설계 규칙: 지령 0을 받은 뒤 출발, 계속 보내지 않으면 두절 처리 |
| PC | `read_top_log("COM4", 10)` | `tgt_rpm`과 `rpm_meas` 비교 |

### 2-21. 엔코더 카운트 점프 대책: 타이머 입력 필터 (2026-12-07 채널 1·2 적용·확인)

배선 분리가 어려워 필터를 먼저 적용하기로 했다(2026-12-07). 적용 전 기준: 45 s 주행·정지 반복에서 FL 점프 10회, RR 0회. **채널 1 적용 후 0회, 0회.** 이어서 채널 2도 15로 바꿔 다시 0회. `.ioc`의 `TIM2`·`TIM3` `IC1Filter`, `IC2Filter`가 모두 15이고, 생성된 `main.c`는 네 곳 모두 `LL_TIM_IC_FILTER_FDIV32_N8`이다.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | TIM3, TIM2의 채널 1·2 `Input Filter` 0 → **15** | 84 MHz 타이머에서 약 3 µs(32 × 8 / 84 MHz)보다 짧은 펄스를 버린다. 실제 엔코더 신호는 160 RPM에서도 High가 약 195 µs라 영향 없음 |
| CubeMX | `Ctrl+S` 저장(`GENERATE CODE`는 누르지 않음) | 3절과 같은 이유 |
| Simulink | 블록 변경 없이 `otmc_top` 다시 빌드 | 타이머 초기화 코드만 바뀜 |
| PC | `read_top_log("COM4", 10)` | "역방향 점프" 횟수를 적용 전과 비교 |


### 2-22. 바닥 주행과 9V 단독 구동 (2026-12-08 안내, 9V 단독 구동 통과(처음 JP5가 `U5V`라 LD3 꺼짐), 바닥 주행은 아직)

순서는 [바닥 주행 준비](../../docs/floor-drive-checklist.md).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX, Simulink | 변경 없음(`otmc_top` 그대로) | 전원과 바닥 부하만 바꿔서 확인 |
| 첫 주행 | JP5 = `U5V`, USB 연결 | 로그를 보며 한 번에 하나만 바꿈 |
| 단독 구동 | JP5 = `E5V`, JP1 제거, 9V `+` → `VIN`(CN6-8) | UM1724 7.5.2절의 외부 전원 설정 |
| 단독 구동 중 USB | 9V를 먼저 넣고 USB를 나중에 꽂음 | 순서가 바뀌면 USB가 먼저 전원을 공급해 PC나 보드에 문제 가능(UM1724) |

### 2-23. `CanParser` 보드 루프백 (2026-12-08 통과, [포트폴리오 23](../../portfolio/23-can-parser-loopback.md))

송신 코드: [can_test_tx_fcn](../../models/experiments/can_test_tx_fcn.m), 판정: `scripts/read_can_parser_uart.m`, 설계: [can-parser-design](../../docs/can-parser-design.md).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(CAN1 `Loopback`, 500 kbit/s, PB8 `Pull-up`) | 트랜시버 없이 보드 안에서 확인. `.ioc`에서 확인 |
| 모델 | `nucleo_can_test.slx`를 `nucleo_can_parser_test.slx`로 다른 이름 저장 | 보드, CAN, UART 설정 재사용 |
| `MATLAB Function`(송신) | Update method `Discrete`, Sample time `0.01` | 입력이 없는 블록이라 주기를 직접 지정 |
| `Enabled Subsystem` | `CAN Write`를 넣고 `send`로 켬 | 팀원처럼 10 Hz로만 송신 |
| `CAN Write` | Length `4`, Id `256` | 팀원 프레임(`0x100`, 4바이트) |
| `CAN Read` | 데이터, 길이, ID, 상태 → `CanParser` | 상태가 0일 때만 새 프레임 |
| `Byte Pack` | `{'uint8','uint8','uint8','uint8','uint8','uint16'}`, 정렬 1 | 헤더 포함 7바이트 로그 |
| 보드 전원 | JP5가 `E5V`이면 9V를 먼저 넣고 USB를 꽂음 | 2-22와 같음 |


### 2-24. `otmc_top`에 CAN 상한 넣기 (2026-12-08 통과, [포트폴리오 24](../../portfolio/24-can-speed-cap.md))

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(CAN1 `Loopback`) | 팀원 보드 없이 상한 동작만 먼저 확인 |
| 모델 보드 설정(CAN1) | 변경 없음: 500000, Accept all messages(FIFO 0), 인터럽트 끔 | `otmc_top`과 파서 시험 모델의 값이 같음(2026-12-08 모델에서 확인) |
| `CAN Read` + `CanParser` | 상수 `vref`, `control_state`, `hb_ok`를 대체(`Ctrl1` 입력 2·3·4) | `hb_ok`는 `TargetCalc`에만 들어가서 0이 되어도 주행이 멈추지 않음 |
| 시험용 송신(임시) | 파서 시험의 송신 블록 2개, 순서만 `[120 90 60 30]` | 두절 직전 상한이 30이라 "두절 중 상한 유지"가 보임 |
| 시험 뒤 | 송신 블록 주석 처리(`Ctrl+Shift+X`) 후 다시 올림 | 가짜 제한속도로 달리지 않게. 실제 버스에서는 같은 ID를 우리가 보내면 안 됨 |


### 2-25. OLED(SSD1306) 첫 점등 (2026-12-09 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| 배선 | VCC 3V3, GND, SCL PB6(D10), SDA PB7(CN7-21) | [pin-assignment](../../docs/pin-assignment.md)의 결정 핀 |
| CubeMX I2C1 | `I2C`, Fast Mode 400000, PB6/PB7 | 화면 데이터가 많아 빠른 속도. PB8/PB9는 CAN이 사용 |
| CubeMX Advanced Settings | I2C1 드라이버 `LL`, `Visibility (Static)` 끔 | Simulink I2C 블록이 LL 드라이버 코드를 씀. 다른 주변장치와 같은 방식 |
| 모델 | `nucleo_oled_test.slx`, 고정 스텝 0.1 s | 점등만 확인 |
| `Constant` | `uint8([0 141 20 175 165])` | 명령 알림(0x00), 승압 켜기(0x8D 0x14), 화면 켜기(0xAF), 전체 점등(0xA5) |
| `I2C Controller Write` | I2C1, 주소 `60`(0x3C), register access 끔, 상태 출력 켬, Sample time 0.1 | 블록이 주소를 1비트 밀어 보내므로 7비트 값을 넣음 |
| `Compare To Zero`(==) → `Digital Port Write` GPIOA 5 | 상태 0이면 LD2 켜짐 | PC 없이 응답(ACK) 확인 |


### 2-26. OLED 글자 표시 (2026-12-09 통과)

코드: [oled_text_fcn](../../models/oled_text_fcn.m). CubeMX는 2-25 그대로.

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| 모델 | `nucleo_oled_test`의 고정 스텝 0.1 → 0.01 s | `otmc_top`과 같은 주기로 확인 |
| `MATLAB Function` | `oled_text_fcn`, 입력은 시험용 상수 | 한 스텝에 13바이트만 만들어 제어 주기를 지킴 |
| `I2C Controller Write` | Sample time 0.01, 나머지 2-25 그대로 | 1.28 s마다 화면 전체 갱신 |


### 2-27. `otmc_top`에 OLED 넣기 (2026-12-09 통과, [포트폴리오 25](../../portfolio/25-oled-status-display.md))

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(`otmc_top`도 같은 `.ioc`) | I2C1이 이미 추가됨 |
| `otmc_top` | `MATLAB Function`(`oled_text_fcn`) + `I2C Controller Write` 복사, 상태 출력은 `Terminator` | 시험 모델 설정(0.01 s) 그대로 |
| 입력 | `CanParser`의 `vref`, `control_state`, `hb_ok`와 `BtParser`의 `bt_fault`에서 가지 | 제어기에 들어가는 값과 같은 값을 보여 줌 |
| 시험 | 모터 전원 끔, 폰은 `$000D74`만, 송신 블록을 잠깐 켬 | 표시만 확인. 시험 뒤 송신 블록을 다시 주석 처리 |


### 2-28. 실제 CAN 버스: CAN1 `Normal` 모드 (2026-12-10, 수신 확인)

증상: 라즈베리파이를 연결했는데 OLED가 `CAN --`. 확인: `.ioc`와 `main.c`가 `CAN_MODE_LOOPBACK`이었다(루프백은 `CANRX`를 무시하고 ACK도 보내지 않는다).

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX CAN1 Operating Mode | `Loopback` → `Normal` | 밖에서 온 프레임을 받고 ACK를 보내야 함 |
| Prescaler, BS1, BS2 | 변경 없음(6, 11, 2) | 500 kbit/s |
| `otmc_top` | 변경 없음, 시험용 송신 블록은 주석 처리 상태 유지 | 팀원과 같은 ID를 우리가 보내면 안 됨 |
| 라즈베리파이 | HAT의 `CAN1` 단자에 연결, 리눅스 `can0`(`spi0.1`)를 500 kbit/s로 올려 송신 | 경돈 답변과 같은 대응. 리눅스 `can1`은 선이 없는 채널 |

### 2-29. 검증 자동화 보드 시험: 설정 변경 없음 (2026-12-10, 이후 보드에서 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(USART2 115200 로그, USART6 9600 HC-05, CAN1 `Normal` 500 kbit/s) | 지금 올린 설정 그대로 시험해야 결과가 현재 빌드의 것이 됨 |
| Simulink `otmc_top` | 변경 없음 | 19바이트 로그(100 Hz)를 PC가 그대로 읽음 |
| PC MATLAB | `serialport("COM4", 115200)` | ST-LINK 가상 COM |
| 라즈베리파이 | `can0` 500 kbit/s, `cansend can0 100#<속도>010101`을 10 Hz | 사람이 표지판을 보여 주지 않고 같은 값을 반복하기 위함. 두절 판정은 0.5 s |

실행 방법: `docs/verification-automation.md`

### 2-30. 제어 주기 실행 시간 측정: `otmc_timing` (2026-12-10, 보드 측정 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음(SYSCLK 84 MHz) | 같은 클록에서 재야 `otmc_top`의 값이 됨 |
| 모델 | `otmc_top` 복사본(`scripts/make_timing_model.m`) | 제어 모델을 바꾸지 않고 측정 |
| Simulink Coder `System Outputs` 블록(최상위) | 실행 코드에서 `DWT->CYCCNT`를 읽어 간격 계산, 종료 코드에서 실행 시간 계산 | 모델 스텝 함수의 맨 앞과 맨 뒤에 코드가 들어가 블록 실행 순서와 무관하게 전체를 잼 |
| `Data Store Memory` 2개 | `t_exec`, `t_period`, `uint32`, `ExportedGlobal` | 사용자 코드가 쓰는 전역 변수를 신호로 읽기 위해 |
| `Byte Pack` 10·11번 입력 | 엔코더 카운트 대신 두 값 | 19바이트 로그 형식을 그대로 써서 PC 파서를 바꾸지 않음(속도 계산용 엔코더 연결은 유지) |
| Custom Code `Source file` | `#include "stm32f4xx.h"` | `DWT`, `CoreDebug` 정의 |

### 2-31. `RPM_MAX` 160 → 100 (2026-12-10, PC 검사와 보드 재시험 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | 목표 환산만 바뀜 |
| Simulink `otmc_top` > `Ctrl` > `TargetCalc` > `to_rpm` | Gain `160/120` → `100/120` (`otmc_ctrl`, `target_calc`도 같게) | 바퀴를 띄워도 듀티 100 %의 최고가 약 120~125 RPM이라 160은 도달할 수 없음 |
| Rate Limiter | 변경 없음(120, −60 척도/s) | 척도 단위라 최고에서 2 s 정지가 그대로 유지됨 |

### 2-32. MISRA 권장 설정 적용 (2026-12-10, 보드 시험 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | 핀·클럭·주변장치는 그대로 |
| 모델 구성 파라미터 16개(`scripts/set_misra_config.m`) | 형변환 `Standards`, 괄호 `Maximum`, 부호 있는 시프트 끔, 코드 대체 라이브러리 `None` 등([misra-check](../../docs/misra-check.md) 표) | MISRA C:2023 구성 파라미터 점검 통과 |
| 확인 | 코드 생성·컴파일·링크, text 24236 → 24276바이트 | 업로드 없이 빌드가 되는지 확인 |

### 2-33. 독립 워치독(IWDG) 추가 (2026-12-10, 보드 시험 통과)

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | 변경 없음 | IWDG는 레지스터를 직접 써서 켠다. LSI 클록은 IWDG를 시작하면 자동으로 켜짐 |
| `otmc_top` `Watchdog`(코드 삽입 블록 `System Outputs`, 최상위) | 첫 스텝에서 시작(`PR` = 3(/32), `RLR` = 99), 매 스텝 끝에서 갱신 | 스텝이 약 100 ms 안 돌면 리셋. 블록셋에 워치독 블록이 없음 |
| Custom Code 헤더 | `#include "stm32f4xx.h"` | `IWDG` 레지스터 정의 |
| 시험용 `otmc_wdtest` | 모터가 3 s 돌면 `for(;;)`로 멈춤, 워치독 리셋 뒤에는 멈추지 않음 | 리셋과 모터 정지를 확인(`scripts/make_watchdog_test.m`) |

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
