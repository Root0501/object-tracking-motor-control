# 14. 두 엔코더(TIM3, TIM2)와 두 PWM 채널(TIM1 CH1, CH2) — CubeMX 추가와 한 모델 시험

- 날짜: 2026-11-16
- 모델: `models/experiments/nucleo_dual_test.slx`(`nucleo_encoder_uart_test`를 복사해 확장), 직접 제작
- CubeMX 설정: `cubemx/can_test/can_test.ioc` (TIM1 채널 2, TIM2 추가)
- PC 스크립트: `scripts/read_encoder2_uart.m`
- 관련 문서: [핀 배정표](../docs/pin-assignment.md), [rpm_meas 변환 설계](../docs/rpm-meas-design.md), [CubeMX와 Simulink 설정 정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2-8, 2-9절
- 이전 기록: [11 엔코더 입력과 UART 출력](11-encoder-tim3-uart.md), [10 PWM 출력](10-pwm-output-tim1.md)
- 상태: **완료(무부하 손 회전 시험 범위).** PWM 두 채널(75 %, 25 %, 20 kHz)과 두 엔코더(20초, FL **+11519**, RR **−11616**, 전진 부호 FL 증가·RR 감소)가 한 모델에서 확인됐다. 모터 구동 시험은 [20](20-first-motor-drive.md)에서 했다. 커밋 해시: `c5d9c5a`

## 목표

엔코더를 **왼쪽 앞바퀴(FL)와 오른쪽 뒷바퀴(RR) 2개만** 쓰기로 했고(2026-11-16), PWM은 **좌우 2채널**로 정했다. 그래서 핀 배정표([pin-assignment](../docs/pin-assignment.md))에 따라 CubeMX에 **TIM2 엔코더(PA0/PA1)와 TIM1 채널 2(PA9)** 를 추가하고, 두 엔코더와 두 PWM이 **한 모델에서 빌드·동작**하는지 확인한다. 이것이 `rpm_meas` 변환([rpm-meas-design](../docs/rpm-meas-design.md))의 입력이 된다.

## 구성

### CubeMX

![TIM1 채널 2 선택 목록](images/98-cubemx-tim1-ch2-dropdown.png)

*TIM1의 `Channel2` 목록. 처음에는 `PWM Generation CH2`가 보이지 않았다(아래 문제 1).*

![TIM2 엔코더 설정과 핀](images/99-cubemx-tim2-encoder-pinout.webp)

*TIM2: `Combined Channels` = `Encoder Mode`, `TI1 and TI2`, Prescaler 0, Counter Period 4294967295(32비트), 채널 1, 2 Rising, Direct, No division, Filter 0. 핀 PA0 = `TIM2_CH1`, PA1 = `TIM2_CH2`, PA9 = `TIM1_CH2`, PA8 = `TIM1_CH1`.*

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | TIM1 `Channel2` = `PWM Generation CH2` (PA9) | 오른쪽 모터 PWM. 왼쪽(CH1, PA8)과 같은 20 kHz |
| CubeMX | TIM2 엔코더 TI1 and TI2(x4), Counter Period 4294967295 | RR 엔코더. 32비트 타이머라 카운터가 0 ~ 4294967295 순환 |
| CubeMX | Driver `TIM2` = `LL`, `MX_TIM2_Init` static 끔 | PWM 때 겪은 빌드 오류와 같은 이유로 처음부터 반영 |

저장된 `.ioc`와 생성 코드로 확인했다: `TIM1.Channel-PWM Generation2 CH2=TIM_CHANNEL_2`, `TIM2.EncoderMode=TIM_ENCODERMODE_TI12`, 생성된 `MX_TIM2_Init`에 `LL_TIM_ENCODERMODE_X4_TI12`, PA0/PA1 `LL_GPIO_AF_1`, Autoreload 4294967295.

### 모델

![최종 모델](images/102-dual-test-model-final.png)

*`nucleo_dual_test`. `PWM Output`(TIM1)의 `CH1` ← 75, `CH2` ← 25. `Encoder_FL`(TIM3)과 `Encoder_RR`(TIM2)의 `Count`와 `Dir`(→ `uint8` 변환)을 `Byte Pack` 5입력으로 묶어 USART2로 전송. `Dir`(FL)은 LD2에도 연결.*

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| `PWM Output` | 채널 1, 2 켬, 단위 Percentage | 한 블록에서 채널을 켜면 입력이 둘 생긴다. 서로 다른 듀티(75, 25)로 두 채널을 구분 |
| `Encoder_RR` | TIM2, direction output 켬 | `Count`는 `uint32`, `Dir`은 `boolean`(컴파일로 확인) |
| `Byte Pack` | `{'uint8','uint32','uint8','uint32','uint8'}`, 정렬 1 | 헤더 170, FL 카운트, FL 방향, RR 카운트, RR 방향 = 11바이트(컴파일로 확인) |
| PC | `scripts/read_encoder2_uart.m` | 두 카운트의 순 카운트와 전진 부호 반영 RPM 출력, 16비트(FL)와 32비트(RR) 순환 처리 |

### 배선

![차체와 엔코더 배선](images/108-dual-encoder-chassis-wiring.webp)

*시험 때 차체와 배선. 모터에 매직으로 `앞왼`(FL)과 `뒷오`(RR)라고 표시한 두 개의 TT 모터에 엔코더 4선 케이블(빨강, 초록, 파랑, 검정)이 연결되어 있고, 점퍼선이 브레드보드를 거쳐 Nucleo로 간다. 핀 하나하나는 사진에서 읽히지 않는다(아래 표가 연결 기준).*

| 엔코더 | A (초록) | B (파랑) | VCC (빨강) | GND (검정) |
| --- | --- | --- | --- | --- |
| FL (앞왼, TIM3) | D12 = PA6 | D11 = PA7 | 3V3 | GND |
| RR (뒷오, TIM2) | A0 = PA0 | A1 = PA1 | 3V3 | GND |

두 엔코더가 3V3와 GND를 공유하고 모터 전원은 연결하지 않았다(USB로 Nucleo만 켬).

## 결과

### PWM 두 채널

![25 %, 0.828 V](images/103-dual-pwm-25pct-0v828.webp)

*멀티미터(ZOYI ZT102) DC 0.828 V. 듀티 25 %(예상 0.825 V).*

![75 %, 2.484 V](images/104-dual-pwm-75pct-2v484.webp)

*DC 2.484 V. 듀티 75 %(예상 2.475 V). 이전 단일 채널 시험(포트폴리오 10)과 같은 값이다.*

![주파수 20.05 kHz](images/105-dual-pwm-freq-20k05-a.webp)

![주파수 20.05 kHz (두 번째)](images/106-dual-pwm-freq-20k05-b.webp)

*Hz 모드 20.05 kHz 두 장(설정 20 kHz). 이전 시험은 20.02 kHz였다. 멀티미터 오차 범위로 보이지만 계기 사양은 확인하지 않았다.*

측정한 핀(PA8, PA9)은 사진에 적혀 있지 않다. 두 채널이 서로 다른 듀티(75 %, 25 %)를 내고 둘 다 20 kHz인 것을 근호 님이 예상대로라고 확인했다.

### 엔코더 (`read_encoder2_uart("COM4", 5)`, RR 바퀴만 손으로 돌림)

```
받은 바이트 5543, 프레임 503 (100.6개/초)
FL(TIM3): 순 카운트 0, 카운트 속도 0.0/s, 방향 0: 503개, 1: 0개
RR(TIM2): 순 카운트 -5705, 카운트 속도 -1136.5/s, 전진 RPM 17.8 (부호 반전 후), 방향 0: 0개, 1: 503개
```

- 프레임 100.6개/초로 UART 경로는 정상이다.
- **RR(TIM2)이 동작한다:** 카운트가 계속 감소하고(-5705, 약 1.49 바퀴 = 5705 ÷ 3840) 방향 비트는 503개 모두 1(감소)이다. RR의 전진 방향이 카운트 감소라는 이전 실측(포트폴리오 11)과 부호가 같다(RR을 전진 방향으로 돌렸다고 근호 님이 확인, 사진 기록은 없음).
- **32비트 순환 확인:** 처음 카운트가 0 근처에서 시작해 감소해 `cnt_rr`이 4294956721 같은 값(= 2^32 − 10575)으로 나왔고, 스크립트가 순환을 접어 순 카운트를 계산했다.
- **FL은 이 시험에서는 돌리지 않았다**(카운트 0 유지). 아래 동시 시험에서 FL을 돌려 확인했다.

### 엔코더 동시 시험 (`read_encoder2_uart("COM4", 20)`, FL과 RR을 전진 방향으로 약 3바퀴씩)

RR 배선(A → A0, B → A1, VCC → 3V3, GND)을 연결하고 FL(D12, D11)과 함께 3V3, GND를 공유했다. 보드를 리셋하지 않아 카운트는 0이 아닌 값에서 시작했다(FL 8660, RR 2^32 − 9668).

```
받은 바이트 22099, 프레임 2009 (100.5개/초)
FL(TIM3): 순 카운트 11519, 카운트 속도 573.7/s, 전진 RPM 9.0 (회전당 3840 카운트 가정), 방향 0: 954개, 1: 1055개
RR(TIM2): 순 카운트 -11616, 카운트 속도 -578.5/s, 전진 RPM 9.0 (부호 반전 후), 방향 0: 1327개, 1: 682개
```

![동시 시험 출력 화면](images/107-dual-encoder-uart-output-20s.png)

*`read_encoder2_uart("COM4", 20)` 출력(MATLAB 명령 창). FL(TIM3) 순 카운트 11519, RR(TIM2) -11616, 프레임 100.5개/초. 아래 표의 처음 6행은 모두 정지 상태의 프레임이다.*

| 항목 | 결과 | 비고 |
| --- | --- | --- |
| 부호 | FL **+11519**(증가), RR **−11616**(감소) | 이전 실측(포트폴리오 11)과 같다. 두 바퀴를 한 모델에서 동시에 확인 |
| 크기 | FL 11519 ÷ 3840 = 3.000바퀴, RR 11616 ÷ 3840 = 3.025바퀴 | 안내한 약 3바퀴와 일치. 두 값의 차이는 0.8 % |
| 전진 RPM | 두 바퀴 모두 9.0 | 20초 평균(쉬는 시간 포함)이라 낮다 |
| 프레임 | 100.5개/초 | UART 경로 정상 |

정확한 바퀴 수는 기록하지 않았다(기준선 표시 없음). 그래서 회전당 카운트 3840 대 실측 평균 약 3883은 이 시험으로 가르지 못한다(11616 ÷ 3883 = 2.99바퀴).

## 문제와 해결

### 문제 1: `PWM Generation CH2`가 목록에 없었다

- **증상:** TIM1 `Channel2` 목록에 `Disable`, `Input Capture ...`, `Output Compare ...`만 보였다(사진 98).
- **원인:** 목록이 스크롤되는 형태라 첫 화면에 `PWM Generation CH2`가 보이지 않았을 뿐이다.
- **해결:** 목록을 아래로 스크롤하면 `PWM Generation No Output`, `PWM Generation CH2`, `PWM Generation CH2 CH2N` 순서로 나온다. 가운데 항목을 고른다.

### 문제 2: 설정창에 `PWM Output`의 Sample time 항목이 없다

![PWM Output 설정창](images/100-pwm-output-block-no-sample-time.png)

- **증상:** 모델 파일에서 `SampleTime`(0.1)이 읽혔는데 설정창에는 항목이 없었다(`Main`과 `Events` 탭뿐).
- **원인 확인:** 마스크 속성으로 읽으니 `Visible = off`, `Enabled = off`인 숨은 파라미터였다. 임시 복사본에서 0.1, -1, 0.01로 바꿔도 컴파일은 모두 통과했다.
- **해결:** 건드리지 않는다. 듀티가 0.01 s마다 갱신되는지는 제어 모델에서 생성 코드로 확인한다(todo).
- **교훈:** 안내한 단계가 화면에 없을 때는 안내 쪽(AI)이 틀렸을 수 있다. 마스크 속성이나 생성 코드로 먼저 확인한다.

### 문제 3: `Byte Pack`을 하나 더 만들었다

![Byte Pack1을 따로 만든 화면](images/101-dual-test-model-bytepack1-mistake.png)

- **증상:** 두 번째 엔코더용으로 `Byte Pack1`을 새로 만들어 입력이 비고 출력이 연결되지 않았다.
- **원인:** "입력 5개로 늘린다"는 안내가 "`Byte Pack` 5입력"이라고만 적혀 있어 새 블록으로 읽기 쉬웠다.
- **해결:** `Byte Pack1`을 지우고 기존 블록의 입력 데이터형을 5개로 바꿔 한 블록에서 11바이트를 만들었다(최종 모델 사진 102).

### 문제 4: 파일을 새 이름으로 저장하지 않고 덮어썼다

- **증상:** 복사본을 만들라고 했는데 `nucleo_encoder_uart_test.slx`가 그대로 수정되어 저장됐다.
- **해결:** `nucleo_dual_test.slx`로 다른 이름 저장 후, git의 원본으로 `nucleo_encoder_uart_test.slx`를 복원했다. 새 모델은 저장본을 컴파일로 다시 확인한 뒤에 복원했다.

### 문제 5: 방향 비트가 예상과 달리 섞였다

- **증상:** 예상은 FL이 0 쪽, RR이 1 쪽으로 쏠리는 것이었는데, FL은 0이 954개와 1이 1055개, RR은 0이 1327개와 1이 682개였다. 마지막 정지 구간의 프레임에서는 FL이 1, RR이 0으로 순 방향과 반대였다.
- **해석(미검증):** 방향 비트는 정지 중에도 **마지막 카운트 방향**을 유지하는 것으로 보인다. 손으로 돌릴 때 멈출 때의 작은 되돌림이나 흔들림이 비트를 바꾸고, 정지 구간이 길수록 그 값이 오래 남는다.
- **대응:** `rpm_meas` 설계는 방향 비트를 쓰지 않고 **카운트 차이의 부호**를 쓴다([rpm-meas-design](../docs/rpm-meas-design.md)). 카운트 차이는 부호까지 이번 시험에서 맞았다. 스크립트는 **카운트가 변한 프레임만** 방향 비트를 세도록 고쳤고(파서 자체 시험 통과), 다음 시험에서 쏠림을 다시 본다.
- **교훈:** 예상한 값과 다르면 안내(예상) 쪽이 틀렸을 수 있다. 방향 비트는 보조 정보이고, 속도의 부호는 카운트 차이로 구한다.

## 판단 근거

| 선택 | 이유 |
| --- | --- |
| 엔코더 RR을 TIM2(PA0/PA1) | 두 핀이 아날로그 헤더에 나란하고, 32비트 타이머라 순환이 드물다. TIM5는 핀 없이 HAL 시간 기준이라 충돌하지 않는다 |
| PWM을 좌우 2채널(TIM1 CH1, CH2) | 엔코더가 대각선(FL, RR)이라 왼쪽은 FL이, 오른쪽은 RR이 하나씩 측정한다. 나중에 좌우를 따로 제어할 수 있다 |
| 두 PWM에 서로 다른 듀티(75, 25) | 두 채널이 따로 동작하는지 구분할 수 있다 |
| 컴파일 먼저, 그다음 빌드 | 임시 복사본에서 Byte Pack 크기, 데이터형, 채널 수를 미리 확인해 안내했다 |

## 한계와 다음 단계

- **정확한 바퀴 수 미기록:** 회전당 카운트 3840 대 약 3883은 이 시험으로 가르지 못한다. 바퀴에 기준선을 표시하고 정확히 N바퀴 돌리는 시험이 필요하다(todo).
- **RR의 전진 방향:** RR을 전진 방향으로 돌렸다고 근호 님이 확인했다(사진 기록은 없음). FL은 다음 시험에서 돌린 방향을 적는다.
- **무부하 손 회전:** 모터를 구동한 시험이 아니다. TB6612 방향 핀, STBY, PWM으로 모터를 돌려 보는 것이 다음이다.
- **PWM 두 채널을 모터 없이 측정:** 부하 시 전압 처짐은 보지 않았다.
- **생성 코드의 PWM 갱신 주기:** 제어 모델에서 확인한다(todo).

## 재현 정보

- 모델: `models/experiments/nucleo_dual_test.slx`, 스크립트: `scripts/read_encoder2_uart.m`(`read_encoder2_uart("COM4", 5)`, 파서 자체 시험 `read_encoder2_uart("selftest")`)
- 생성 코드: `work/codegen/nucleo_dual_test_ert_rtw/nucleo_dual_test.c`(git 제외), `setDutyCycleInPercentageChannel1/2`, `MX_TIM2_Init`
- 커밋: `c5d9c5a`
