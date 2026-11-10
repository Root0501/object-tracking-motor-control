---
title: .ioc 파일과 Simulink의 연결
date: 2026-11-10
tags: [STM32, CubeMX, ioc, Simulink, 하드웨어-설정]
---

# .ioc 파일과 Simulink의 연결

## .ioc가 무엇인가

STM32CubeMX가 만드는 **프로젝트 설정 파일**(텍스트)이다. 어떤 칩인지, 클록을 어떻게 만드는지, 어떤 핀을 어떤 기능(PWM, CAN, UART 등)으로 쓰는지가 `이름=값` 줄로 적혀 있다.

```
Mcu.UserName=STM32F446RETx
RCC.SYSCLKFreq_VALUE=84000000
CAN1.CalculateBaudRate=500000
SH.S_TIM1_CH1.0=TIM1_CH1,PWM Generation1 CH1
```

## 왜 `cubemx/can_test/can_test.ioc`를 고치는가

Simulink의 STM32 블록은 **값을 넣고 읽는 쪽**이고, **하드웨어를 어떻게 초기화할지는 `.ioc`가 정한다.** 코드를 생성할 때 Simulink가 `.ioc`를 읽어서 타이머·핀·클록 초기화 코드를 만든다. 그래서 PWM 블록을 쓰려면 `.ioc`에 해당 타이머가 먼저 설정되어 있어야 한다.

이 구조는 이번에 직접 확인한 것들로 알 수 있다.

| 확인한 것 | 의미 |
| --- | --- |
| `.ioc`를 연결하자 `Device id`가 `STM32F446R(C-E)Tx`로 채워짐 | 칩은 `.ioc`가 정한다 |
| Clocking 그룹의 CPU Clock 84 MHz가 회색(편집 불가) | 클록은 `.ioc`가 정한다 |
| CAN 그룹의 500000 bit/s가 회색 | CAN 비트 레이트도 `.ioc`가 정한다 |
| Timers 그룹에 PWM 주파수·핀 항목이 없음 | Simulink 설정 화면에서 정하는 값이 아니다 |
| PWM Output 블록에도 주파수 입력창이 없음 (ARR 입력을 켜는 선택 항목만 있음) | 기본 주기는 `.ioc`의 타이머 설정을 따른다 |
| PWM Output 빌드 오류: `Timer module ... is not configured in STM32CubeMX` | `.ioc`에 TIM1이 없으면 블록이 빌드되지 않는다 |

### 역할 분담

| 정하는 곳 | 내용 |
| --- | --- |
| `.ioc` (CubeMX) | 칩, 클록, 타이머의 프리스케일러·주기(ARR), 어떤 채널을 PWM으로 쓰는지, 핀 배정, CAN 비트 타이밍, UART 설정 |
| Simulink 블록 | 듀티 값, CAN 메시지 내용, 어느 타이머·채널을 쓸지 선택, 데이터 흐름 |
| 모델 설정 | 샘플 시간(제어 주기), 솔버, 빌드·다운로드 방식 |

### 하드웨어 설정의 단일 출처

칩, 클록, 페리페럴 설정이 `.ioc` 한 곳에 모이므로 핀 배치 변경은 `.ioc`만 고치면 된다. 텍스트 파일이라 git diff로 이력도 볼 수 있다.

## 왜 `can_test.ioc`인가

- 이전에 CAN 시험용으로 만든 프로젝트라서 F446RE, CAN1(PB8/PB9), USART2(ST-LINK)가 이미 설정되어 있다.
- 새로 만드는 것보다 그 위에 TIM1(PWM)을 **추가**하는 것이 빠르다.
- 한계: 이름이 `can_test`라서 모터 프로젝트 전체의 설정 파일로는 어색하다. 핀 배치를 정한 뒤 이름과 위치를 정리할지 결정한다(`docs/todo.md`).

## 새 기능을 추가하는 절차

1. 쓰고 싶은 블록(PWM Output, Encoder 등)을 Simulink에 놓는다.
2. CubeMX에서 `.ioc`를 열어 해당 타이머·페리페럴을 설정하고 저장한다.
3. Simulink에서 빌드한다. 설정이 빠졌으면 `... is not configured in STM32CubeMX` 같은 오류와 해결 안내가 나온다.

### 주변장치를 추가할 때 같이 할 것: Visibility (static) 끄기

TIM1을 추가하고 다시 빌드했더니 두 번째 오류가 났다: `Peripherals in STM32CubeMX project are not configured to generate a global initialization function.` 조치는 CubeMX의 **Project Manager > Advanced Settings > Generated Function Calls**에서 **Visibility (static)**을 끄는 것이다.

- `.ioc`의 `ProjectManager.functionlistsort` 줄은 `순번-함수명-주변장치-생성안함-드라이버-static` 순서다. 새로 추가한 `MX_TIM1_Init`만 `true`였고 기존 항목은 `false`였다.
- 새 주변장치를 추가하면 CubeMX가 초기화 함수를 `static`(그 파일 안에서만 호출 가능)으로 만든다. Simulink가 만든 `ert_main.c`가 `void MX_TIM1_Init(void);`를 선언하고 호출하므로(다른 파일에서 호출) 전역이어야 한다. 생성 코드로 확인했다.
- 그래서 **새 주변장치(엔코더 타이머, UART 등)를 추가할 때마다 이 옵션을 같이 꺼야** 한다.

### 세 번째: 드라이버 계층을 LL로

static을 끄고 다시 빌드하자 세 번째 오류가 났다: `Incorrect driver layer selected for TIM1 in STM32CubeMX. Select the driver layer for TIM1 as LL under Project Manager -> Advanced Settings -> Driver Selector`.

- Project Manager > Advanced Settings의 위쪽 **Driver Selector** 표에서 GPIO, DMA, RCC, USART는 이미 `LL`이었고 TIM과 CAN이 `HAL`이었다.
- Simulink 블록이 `LL_` 함수(예: `LL_GPIO_SetOutputPin`)로 코드를 만들기 때문에 타이머도 LL이어야 하는 것으로 추정한다.
- CAN은 `HAL`로 두었다(LL에 CAN 드라이버가 없는 것으로 알고 있으며 확인 필요).
- 오류는 앞에서부터 하나씩 나온다. 이번에는 TIM1 없음 → static 켜짐 → 드라이버 HAL 순서였고, 세 가지를 고치자 빌드가 통과했다(`nucleo_pwm_test.bin` 8,288 B). 다음에 주변장치를 추가할 때는 처음부터 세 가지를 한꺼번에 하면 된다.
- HAL과 LL의 차이는 [[HAL과-LL-드라이버]]에 정리했다.

## 알아 둘 점

- CubeMX가 저장할 때 항목 순서를 바꾸므로 git diff가 실제 변경보다 크게 보일 수 있다.
- CubeMX의 `GENERATE CODE`는 누르지 않아도 된다. Simulink가 빌드할 때 `.ioc`에서 CubeMX 코드(`cubemx/can_test/Core/Src/main.c` 등)를 다시 만들고(수정 시각이 빌드 시각과 같음), 생성된 `ert_main.c`가 `MX_*_Init()`을 호출한다. 그래서 `cubemx/` 폴더의 생성 코드가 빌드할 때마다 바뀌어 git 변경으로 잡힌다.
- `.ioc`에서 HAL 시간 기준(`VP_SYS_VS_tim5`)으로 TIM5를 쓰고 있어 CubeMX에서 TIM5가 회색으로 표시된다. 엔코더에 TIM5를 쓰려면 이 설정을 바꿔야 한다.

관련: [[타이머-클록-주파수-계산]]
