# 09. Nucleo-F446RE 첫 구동 (Simulink 모델 → 코드 생성 → 보드 다운로드, LED 깜빡임)

- 날짜: 2026-11-10
- 모델: `models/experiments/nucleo_f446_test.slx` (Pulse Generator → Digital Port Write, 직접 제작)
- CubeMX 설정: `cubemx/can_test/can_test.ioc` (이전에 만든 CAN 시험용 프로젝트를 재사용)
- 관련 문서: [코드 생성·RTOS·MISRA](../docs/codegen-rtos-misra.md)
- 이전 기록: [08 스톨 감지](08-stall-detect.md)
- 상태: **빌드, 다운로드, LD2 깜빡임 확인 완료. PWM·Encoder·CAN 블록은 이후 [10](10-pwm-output-tim1.md), [11](11-encoder-tim3-uart.md), [13](13-can-loopback.md)에서 빌드·확인**

## 목표

지금까지 만든 `otmc_ctrl`은 PC 시뮬레이션에서만 검증했다. 이 모델이 실제 STM32 보드에서 돌려면 **Simulink에서 F446RE용 C 코드를 만들어 컴파일하고 보드에 올리는 경로**가 먼저 되어야 한다. 이 항목은 가장 단순한 모델(LED 하나 깜빡이기)로 그 경로를 확인한 기록이다. 프로젝트의 남은 확인 1번("Simulink가 NUCLEO-F446RE를 지원하는가")에 대한 첫 답이다.

## 구성

### 보드 선택: 목록에 없는 F446RE를 `.ioc`로 지정

Simulink의 등록된 보드 목록에는 Nucleo F401RE와 F411RE는 있지만 **F446RE는 없었다**. 대신 `STM32F4xx Based`를 고르고, 칩은 STM32CubeMX 프로젝트 파일(`.ioc`)을 연결해 지정했다.

![.ioc 연결 후 설정](images/55-nucleo-test-ioc-linked.webp)

*Hardware Implementation > Target hardware resources > Build options. `STM32CubeMX project file`에 `cubemx/can_test/can_test.ioc`를 연결하자 `Device id`가 `STM32F446R(C-E)Tx`, `Device family`가 `STM32F4`로 채워졌다. 연결은 `st-link`, `SWD`, 4000 kHz.*

`.ioc`에서 읽혀 온 값은 편집할 수 없는 회색으로 표시된다.

![Clocking](images/56-nucleo-test-clocking-84mhz.png)

*Clocking 그룹. CPU Clock 84 MHz(`.ioc` 값). CAN 비트 레이트로 검산했다: APB1 42 MHz ÷ 프리스케일러 6 = 7 MHz, 14 TQ → 500 kbps.*

![CAN](images/57-nucleo-test-can-500k.png)

*CAN 그룹. CAN1, 500000 bit/s(`.ioc` 값). 수신·송신 인터럽트는 꺼짐, `Accept all messages (in FIFO 0)` 켜짐.*

### 사용 가능한 블록 확인

![STM32F4xx 블록 라이브러리](images/58-stm32f4xx-block-library.png)

*`STM32 Microcontroller Blockset > STM32F4xx Based Boards`. `PWM Output`, `Encoder`, `CAN Read`, `CAN Write`, `Digital Port Read/Write`, `UART/USART Read/Write`가 있다. Utilities에 `CAN Pack/Unpack`.*

### LED 시험 모델

![시험 모델과 Digital Port Write 설정](images/59-led-test-model-pin5.png)

*Pulse Generator → Digital Port Write. `Port name` GPIOA, `Pin number` [5]. Nucleo의 초록 LED(LD2)는 PA5에 연결되어 있다.*

| 블록 | 설정 |
| --- | --- |
| Pulse Generator | 샘플 기반, 기간 100 샘플, 펄스 폭 50 샘플, 샘플 시간 0.01 s (1초 주기, 0.5초 켬) |
| Digital Port Write | GPIOA, 핀 [5], `Access port pins as array` 켜짐 |

![솔버 설정](images/60-led-test-solver.png)

*Solver: 고정 스텝, 이산(연속 상태 아님), 고정 스텝 크기 0.01 s. `otmc_ctrl`의 샘플 시간과 같은 값이다.*

![빌드 옵션](images/61-led-test-build-options.webp)

*Build action `Build`(코드 생성과 컴파일만)로 먼저 확인했다. 이후 `Build, load and run`으로 바꿔 ST-Link로 다운로드했다. `Erase all flash memory before programming`은 켜진 상태.*

## 결과

| 단계 | 결과 |
| --- | --- |
| 모델 업데이트 | 오류·경고 없음 (사용자 확인) |
| 빌드 (`Build`) | 성공. `nucleo_f446_test.bin` 6,584 B, `.elf` 24,052 B, `.hex` 18,606 B 생성 |
| 생성 코드 | `LL_GPIO_SetOutputPin`, `LL_GPIO_ResetOutputPin`으로 `GPIOA`를 제어 |
| 다운로드 (`Build, load and run`) | 성공 |
| 보드 동작 | LD2(초록) 깜빡임 확인 |
| 영상으로 잰 주기 | 상태가 0.5 s마다 바뀜 → 주기 1.0 s, 켜짐 비율 51% (설정값과 일치) |

![LD2 켜짐](images/62-led-blink-on.jpg)

*영상의 0.2 s 프레임. 초록 LED(LD2)가 켜져 있다. 빨간 LED 두 개는 전원(LD3)과 ST-LINK 통신(LD1)이다. 모델은 Pulse Generator 기간 100 샘플 × 0.01 s, 펄스 폭 50 샘플.*

![LD2 꺼짐](images/63-led-blink-off.jpg)

*같은 영상의 0.65 s 프레임. LD2가 꺼져 있다.*

주기는 3.1 s, 59.84 fps 영상에서 초록 픽셀 수가 절반 아래로 떨어지거나 넘는 시각을 찾아 쟀다(0.409, 0.909, 1.409, 1.909, 2.408, 2.908 s). 프레임 간격이 약 17 ms라 정밀도는 그 정도이고, 영상이 3초로 짧아 긴 시간의 오차(드리프트)는 보지 못했다. 영상 원본(28 MB)은 저장소에 넣지 않았다.

## 문제와 해결

- 이번 시험에서 막힌 곳은 없었다. 빌드와 다운로드가 한 번에 통과했다. (오류 화면 없음)
- 설정 시작 시 `stm32setup`에서 GNU Tools for STM32가 이미 설치된 것을 확인했다. 처음에 도구체인을 못 찾았다고 잘못 판단했다가(검색 경로가 좁았음) 마법사 화면을 보고 바로잡았다. 도구 설치 여부는 파일 검색이 아니라 설치 마법사 화면으로 확인하는 것이 확실했다.

## 판단 근거

- **F446RE를 목록에서 고르지 못해도 막히지 않았다:** `STM32F4xx Based` + `.ioc` 연결이 보드 지정 방식이었다. 칩, 클록, CAN 비트 레이트가 `.ioc` 한 곳에서 정해지므로 하드웨어 설정의 단일 출처가 생긴다.
- **LED부터 시험:** PWM이나 CAN부터 시험하면 실패했을 때 원인이 코드 생성, 컴파일, 다운로드, 핀 배선 중 어디인지 구별하기 어렵다. 배선이 필요 없는 온보드 LED로 "코드 생성 → 컴파일 → 다운로드"만 따로 확인했다.
- **빌드와 다운로드를 분리:** 먼저 `Build`만 해서 컴파일 성공과 결과 파일을 확인한 뒤 다운로드했다.
- **솔버 스텝 0.01 s:** `otmc_ctrl`의 샘플 시간과 같게 해서, 나중에 모델을 합칠 때 레이트 차이가 생기지 않게 했다.

## 한계와 다음 단계

- `Digital Port Write` 하나만 확인했다. **PWM Output, Encoder, CAN Read/Write 블록이 F446RE에서 빌드되는지는 아직 모른다.** 이것이 남은 확인 1의 핵심이다.
- Timers 그룹에는 PWM 주파수·핀 항목이 없었다. PWM 설정이 블록 쪽에 있는지는 블록을 열어 봐야 한다.
- `can_test.ioc`는 HAL 시간 기준으로 TIM5를 쓴다. 엔코더에 TIM2/3/4/5를 쓰려면 겹칠 수 있어 핀 배치 때 확인해야 한다(`docs/todo.md`).
- 스케줄러는 `Baremetal` + `SysTick`이다. RTOS 적용은 별도 단계다.
- 이 모델은 `double`을 쓰지 않는 단순 모델이다. `otmc_ctrl`의 코드 생성(`double` → `single`, MISRA)은 아직 하지 않았다.
- 스케줄러의 주기 정확도는 3초 영상으로만 봤다. 긴 시간의 오차는 모른다.
- 다음 순서: PWM Output 한 채널 → 오실로스코프 또는 LED 밝기로 확인 → Encoder → CAN Read/Write.
- 재현: `models/experiments/nucleo_f446_test.slx`, `cubemx/can_test/can_test.ioc`, git 커밋 `a605609`.
