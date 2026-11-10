---
title: HAL과 LL 드라이버
date: 2026-11-10
tags: [STM32, HAL, LL, 드라이버, CubeMX]
---

# HAL과 LL 드라이버

## 한 줄 요약

둘 다 ST가 주는 **STM32 주변장치(타이머, UART, GPIO 등) 제어용 C 라이브러리**다.

| | HAL (Hardware Abstraction Layer) | LL (Low Layer) |
| --- | --- | --- |
| 수준 | 높음: "PWM 시작해" 같은 기능 단위 | 낮음: 레지스터 하나를 쓰는 수준 |
| 모양 | `HAL_TIM_PWM_Start(&htim1, TIM_CHANNEL_1)` | `LL_TIM_OC_SetCompareCH1(TIM1, 2100)` |
| 상태 관리 | 핸들 구조체(`htim1`)에 상태를 저장하고 오류 코드를 돌려줌 | 핸들·상태 없음. 대상 주변장치 주소(`TIM1`)를 직접 받음 |
| 편의 | 콜백, 인터럽트 처리 틀, 여러 단계를 알아서 처리 | 사용자가 순서와 의미를 알아야 함 |
| 크기·속도 | 코드가 크고 느림 | 작고 빠름 (대부분 인라인 함수) |
| 칩이 바뀔 때 | 같은 함수를 쓸 수 있음 | 칩마다 레지스터가 달라 확인 필요 |

둘은 한 프로젝트에서 섞어 쓸 수 있고 주변장치마다 고른다.

## 같은 일을 하는 코드 비교

TIM1로 PA8에 PWM을 내고 듀티 50 %(비교값 2100)를 주는 경우다.

```c
/* HAL */
HAL_TIM_PWM_Start(&htim1, TIM_CHANNEL_1);          /* 채널, 카운터 시작 + TIM1은 출력 허용(MOE)까지 */
__HAL_TIM_SET_COMPARE(&htim1, TIM_CHANNEL_1, 2100);

/* LL */
LL_TIM_CC_EnableChannel(TIM1, LL_TIM_CHANNEL_CH1);
LL_TIM_EnableAllOutputs(TIM1);                     /* TIM1의 MOE: 이걸 안 하면 핀에 파형이 안 나옴 */
LL_TIM_EnableCounter(TIM1);
LL_TIM_OC_SetCompareCH1(TIM1, 2100);
```

HAL은 하나의 호출이 여러 단계를 대신 해 주고, LL은 사용자가 단계를 모두 불러야 한다. 이 차이가 "편하지만 무겁다 / 불편하지만 가볍고 투명하다"의 실체다. (위 함수 이름은 ST의 표준 API이고, TIM1의 MOE 처리는 알고 있는 동작이라 실제 코드로 확인이 필요하다.)

## 이 프로젝트에서 어떻게 쓰이나

`cubemx/can_test/can_test.ioc`의 Project Manager > Advanced Settings > Driver Selector 설정이다.

| 주변장치 | 드라이버 |
| --- | --- |
| GPIO, DMA, RCC, USART2 | LL |
| TIM1 (PWM) | LL (처음엔 HAL이어서 빌드 오류) |
| CAN1 | HAL |
| 시스템 시간 기준(TIM5) | HAL (`HAL_Init`이 쓰는 시간 기준) |

### 왜 TIM1을 LL로 바꿔야 했나

빌드 오류가 `Incorrect driver layer selected for TIM1 ... Select the driver layer for TIM1 as LL`이었다. 생성된 코드를 보면 이유를 짐작할 수 있다.

- CubeMX가 만든 `MX_TIM1_Init`은 `LL_TIM_Init(TIM1, ...)`, `LL_TIM_OC_Init(...)` 같은 LL 함수로 레지스터를 설정한다(프리스케일러 0, Autoreload 4199, PWM1, PA8 대체 기능).
- 모델이 만든 코드는 `b.PeripheralPtr = TIM1;`처럼 **타이머의 주소를 직접 쓰고**, 듀티는 `setDutyCycleInPercentageChannel1(..., 50.0)`으로 쓴다. HAL의 `htim1` 핸들을 쓰지 않는다.

그래서 블록 쪽 코드가 핸들이 아니라 주소로 주변장치에 접근하는 구조이고 그에 맞춰 초기화도 LL로 해야 하는 것으로 추정한다. 이 해석은 오류 메시지와 코드 모양에서 나온 것이고 블록셋 내부 문서로 확인한 것은 아니다.

### CAN은 왜 HAL인가

STM32 LL 라이브러리에는 CAN 드라이버가 없는 것으로 알고 있다(확인 필요). CAN 블록 시험에서 CAN1을 HAL로 둔 상태가 문제없는지 확인한다.

## 판단 기준

| 상황 | 선택 |
| --- | --- |
| 주변장치를 빠르게 쓰고 싶고 속도·크기가 중요하지 않다 | HAL |
| 레지스터를 직접 제어하고 코드를 가볍게 하고 싶다, 모델 코드가 요구한다 | LL |
| 한 프로젝트에서 | 필요한 주변장치별로 섞어 쓴다 |

모터 PWM 같은 고정 주기 작업은 LL이 단순하고 예측하기 쉽다. 이 프로젝트에서는 모델 블록이 LL 방식을 요구하므로 선택 여지가 크지 않다.

관련: [[ioc-파일과-Simulink-연결]], [[타이머-클록-주파수-계산]]
