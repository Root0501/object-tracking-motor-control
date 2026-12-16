# 10. PWM 출력 (TIM1 CH1, 20 kHz) — CubeMX 설정 오류 3개를 거쳐 멀티미터로 검증

- 날짜: 2026-11-10
- 모델: `models/experiments/nucleo_pwm_test.slx` (Constant → PWM Output, 직접 제작)
- CubeMX 설정: `cubemx/can_test/can_test.ioc` (TIM1 추가)
- 관련 노트: [.ioc와 Simulink 연결](../study-notes/STM32-하드웨어/ioc-파일과-Simulink-연결.md), [타이머·클록·주파수 계산](../study-notes/STM32-하드웨어/타이머-클록-주파수-계산.md), [HAL과 LL](../study-notes/STM32-하드웨어/HAL과-LL-드라이버.md)
- 이전 기록: [09 Nucleo-F446RE 첫 구동](09-nucleo-f446re-bringup.md)
- 상태: **PWM Output 블록이 F446RE에서 빌드·동작함을 확인. 듀티 25/50/75 %, 주파수 20.02 kHz를 멀티미터로 측정. 모터를 붙이지 않은 무부하 시험**

## 목표

`otmc_ctrl`의 출력 `duty`(0~100 %)를 실제 PWM으로 바꾸려면 Simulink의 `PWM Output` 블록이 F446RE에서 빌드되고 원하는 주파수·듀티를 내야 한다. 남은 확인 1("PWM·Encoder·CAN 블록이 F446RE에서 빌드되는가") 중 PWM을 확인한 항목이다. 모터는 아직 연결하지 않고 핀 하나의 출력을 멀티미터로 본다.

## 구성

![PWM Output 블록 설정창](images/71-pwm-output-block-dialog.png)

*`PWM Output` 설정창. `Timer module` TIM1, `Duty cycle unit` Percentage(입력 0이 0 %, 100이 100 %), 채널 1 사용. **주파수 항목은 없다.***

| 항목 | 설정 |
| --- | --- |
| 모델 | `Constant`(값 25, 50, 75) → `PWM Output` (TIM1, Percentage, 채널 1) |
| 솔버 | 고정 스텝, 이산, 0.01 s (09와 같음) |
| 보드 | `STM32F4xx Based` + `can_test.ioc` 연결 (09와 같음) |
| 출력 핀 | PA8 (`TIM1_CH1`, Arduino 헤더 D7) |

![CubeMX TIM1 설정](images/76-cubemx-tim1-pwm-config.webp)

*CubeMX Pinout & Configuration의 TIM1. `Clock Source` Internal, `Channel1` PWM Generation CH1, Prescaler 0, Counter Mode Up, Counter Period(ARR) 4199, auto-reload preload Enable, PWM mode 1, Pulse 0. 핀맵에서 PA8이 `TIM1_CH1`로 배정됐다.*

### 주파수 계산

TIM1 타이머 클록은 84 MHz다(APB2, `.ioc`의 `APB2TimFreq_Value`).

```
f_PWM = 84,000,000 / ((0 + 1) × (4199 + 1)) = 20,000 Hz
듀티 단계 수 = ARR + 1 = 4200 (한 단계 약 0.024 %)
```

20 kHz는 **시험용 후보값**이다. 가청 범위 위이고 TB6612FNG의 한도 안으로 알고 있으며(데이터시트 확인 필요) 듀티 분해능도 충분하다. 최종 PWM 주파수는 모터를 돌려 보고 정한다.

## 결과

멀티미터 ZOYI ZT102, PA8과 GND 사이, 보드는 USB 전원만 연결, 모터·외부 전원 없음.

| Constant | DC 전압 | 듀티(`%` 모드) | 전압 ÷ 듀티 |
| --- | --- | --- | --- |
| 25 | 0.828 V | 25.0 % | 0.03312 V/% |
| 50 | 1.655 V | 50.0 % | 0.03310 V/% |
| 75 | 2.484 V | 75.0 % | 0.03312 V/% |

- 주파수(`Hz` 모드, Constant 50): **20.02 kHz** (계산 20 kHz, 차이 0.1 %).
- 세 점의 기울기가 같으므로 평균 전압 = 약 3.31 V × 듀티다. 보드의 3.3 V 전원이 실제로 약 3.31 V라는 뜻이다.
- 빌드 결과: `nucleo_pwm_test.bin` 8,288 B. 생성 코드는 `setDutyCycleInPercentageChannel1(..., 50.0)`으로 듀티를 쓴다.

![Constant 50 DC](images/64-pwm-50-multimeter-dc.webp)

*Constant 50, DC V 모드. 1.655 V (예상 1.65 V).*

![Constant 50 주파수](images/65-pwm-50-multimeter-freq.webp)

*Constant 50, `Hz` 모드. 20.02 kHz.*

![Constant 50 듀티](images/66-pwm-50-multimeter-duty.webp)

*Constant 50, `%` 모드. 50.0 %.*

![Constant 25 DC](images/67-pwm-25-multimeter-dc.webp)
![Constant 25 듀티](images/68-pwm-25-multimeter-duty.webp)

*Constant 25. 0.828 V, 25.0 %.*

![Constant 75 DC](images/69-pwm-75-multimeter-dc.webp)
![Constant 75 듀티](images/70-pwm-75-multimeter-duty.webp)

*Constant 75. 2.484 V, 75.0 %.*

## 문제와 해결

처음 빌드부터 성공까지 **오류가 3번, 하나씩** 나왔다. 모두 STM32CubeMX 프로젝트(`.ioc`) 설정이 Simulink 코드가 기대하는 모양이 아니어서 생긴 것이다.

### 1. `Timer module ... is not configured in STM32CubeMX`

![오류 1](images/72-pwm-err1-timer-not-configured.png)

*`PWM Output` 블록을 놓고 빌드한 첫 화면(고치기 전).*

- **원인:** `.ioc`에 TIM1이 없었다. PWM Output 블록은 타이머를 스스로 설정하지 않고 `.ioc`에 설정된 타이머만 쓴다. Timers 그룹과 블록 설정창에 주파수 항목이 없던 것과 같은 이유다.
- **해결:** CubeMX에서 TIM1 Channel1을 PWM Generation CH1로 설정(위 TIM1 설정 사진)하고 저장.

### 2. `Peripherals ... are not configured to generate a global initialization function`

![오류 2](images/73-pwm-err2-global-init-static.webp)

- **원인:** `.ioc`의 `ProjectManager.functionlistsort`에서 새로 추가한 `MX_TIM1_Init`만 `Visibility (static)`이 켜져 있었다(`...-HAL-true`). Simulink가 만든 `ert_main.c`가 `void MX_TIM1_Init(void);`를 선언하고 다른 파일에서 호출하는데, `static` 함수는 그 파일 안에서만 보인다.
- **해결:** CubeMX Project Manager > Advanced Settings > Generated Function Calls에서 `MX_TIM1_Init`의 `Visibility (Static)` 체크를 끔.

### 3. `Incorrect driver layer selected for TIM1 ... as LL`

![오류 3](images/74-pwm-err3-driver-layer-ll.png)

- **원인:** Driver Selector에서 `TIM`이 `HAL`이었다. GPIO, DMA, RCC, USART는 이미 `LL`이었다. 모델 코드는 HAL 핸들(`htim1`)이 아니라 `b.PeripheralPtr = TIM1;`처럼 타이머 주소로 접근하므로 LL 방식 초기화가 필요한 것으로 추정한다(블록셋 문서로 확인한 것은 아님).
- **해결:** Driver Selector에서 `TIM1`만 `LL`로 바꾸고, 바꾼 뒤 `Visibility (Static)`이 꺼진 채로 남았는지 확인.

![수정 후 CubeMX 화면](images/75-cubemx-driver-ll-function-calls.png)

*수정 후. 위쪽 Driver Selector에서 TIM이 LL, 아래 표에서 `MX_TIM1_Init`의 Visibility (Static)이 꺼져 있다. CAN은 HAL 그대로.*

### 빌드가 CubeMX 코드를 다시 만든다 (발견)

`cubemx/can_test/Core/Src/main.c`의 수정 시각이 Simulink 빌드 시각과 같았다. Simulink가 빌드할 때 `.ioc`에서 CubeMX 코드를 직접 다시 만들고, `ert_main.c`가 `MX_*_Init()`을 호출한다. CubeMX에서 `GENERATE CODE`를 누를 필요는 없다.

## 판단 근거

- **PWM을 모터 없이 먼저 검증:** 모터와 드라이버를 붙이면 PWM이 안 나올 때 원인이 코드, 핀, 배선, 전원 중 어디인지 구별하기 어렵다. 핀 하나와 멀티미터로 "듀티 → 평균 전압"만 따로 확인했다.
- **주파수와 듀티를 멀티미터의 Hz/% 모드로 직접 확인:** 오실로스코프가 없어서 계산값을 믿는 대신 측정값으로 20 kHz를 확인했다(20.02 kHz).
- **Percentage 단위:** `otmc_ctrl`의 `duty`가 0\~100이므로 변환 없이 연결할 수 있다.
- **TIM1 선택:** 어드밴스드 타이머라서 한 타이머에서 4채널(PA8\~PA11)을 낼 수 있어 4모터용 PWM에 맞다.

## 한계와 다음 단계

- **무부하 시험이다.** 모터와 TB6612FNG를 붙였을 때의 거동(소음, 발열, 데드존)은 확인하지 않았다. 20 kHz는 그때 다시 정한다.
- 멀티미터는 평균 전압과 주파수·듀티만 본다. 파형의 상승·하강 모양과 지터는 보지 못했다.
- 채널 1개(PA8)만 시험했다. 4채널 사용 시 PA9·PA10이 USART1 기본 핀과 겹치므로 블루투스는 USART6 사용을 검토해야 한다(`docs/todo.md`).
- 이 `.ioc`는 HAL 시간 기준으로 TIM5를 쓴다. 엔코더에 TIM2~5를 모두 쓰려면 충돌을 확인해야 한다(`docs/todo.md`).
- `.ioc` 파일 이름이 `can_test`라 모터 프로젝트에 맞게 정리할지 결정해야 한다.
- 다음 순서: Encoder 블록 → CAN Read/Write 블록 → `otmc_ctrl`의 `duty`를 PWM에 연결.
- 재현: `models/experiments/nucleo_pwm_test.slx`, `cubemx/can_test/can_test.ioc`, git 커밋 `a605609`.
