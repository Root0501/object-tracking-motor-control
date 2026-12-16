# 핀 배정표 (제안)

작성: 2026-11-16. **근호 님이 PWM 좌우 2채널, 같은 모듈의 A·B 입력 묶기, OLED 사용을 결정했다(2026-11-16, 6절).** 나머지 핀 배정은 제안이다. 보드와 핀 위치는 [nucleo-f446re-pinout.md](nucleo-f446re-pinout.md)(UM1724 Rev 17), 대체 기능(AF)은 STM32F446 데이터시트(DS10693 Rev 11) Table 11(58~62쪽)에서 확인했다.

**배선 지도 그림:** [nucleo-wiring-map.png](images/nucleo-wiring-map.png)(원본 [svg](images/nucleo-wiring-map.svg)). 아래 2절 표를 USB 커넥터를 위로 둔 보드 그림에 옮긴 것이다. 표가 바뀌면 그림도 다시 만들어야 한다. **2026-11-27에 PWM을 모터별 4채널로 바꿔서(6절 4번) 이 그림은 PWM 핀(PA10, PA11)과 오른쪽 방향 1(PA12)이 옛 값이다. 아직 다시 그리지 않았다([todo](todo.md)).** 최신 핀은 [hardware-build-guide](hardware-build-guide.md)의 연결표와 그림 2a, 2b를 따른다.

## 1. 전제 (이미 확정된 것)

- 엔코더는 **왼쪽 앞바퀴(FL)와 오른쪽 뒷바퀴(RR) 2개**만 연결한다(2026-11-16). 두 바퀴의 전진 방향 카운트 부호는 반대다(FL 증가, RR 감소). 엔코더 신호는 BSS138 레벨시프터로 5 V → 3.3 V, 4채널.
- TB6612FNG 2개, FIT0450 4개. 전진 전용 속도 조절, 스톨은 PWM 차단.
- CAN1 = PB8(RX), PB9(TX), SN65HVD230. 블루투스 HC-05는 USART1 또는 USART6(CLAUDE.md), USART2(PA2/PA3)는 ST-LINK 가상 COM이라 피한다.
- 이미 시험한 핀: PWM = TIM1_CH1 PA8(20 kHz), 엔코더 = TIM3 PA6/PA7, UART = USART2, LED = PA5, CAN1 = PB8/PB9.

## 2. 배정표

| 신호 | MCU 핀 | 위치 | 주변장치 / AF | 연결 대상 | 상태 |
| --- | --- | --- | --- | --- | --- |
| FL PWM | PA8 | D7 (CN9-8) | TIM1_CH1 (AF1) | TB6612 #1의 `PWMA` | **시험함** |
| RL PWM | PA10 | D2 (CN9-3) | TIM1_CH3 (AF1) | TB6612 #1의 `PWMB` | **확정(2026-11-27, 6절)** |
| RR PWM | PA9 | D8 (CN5-1) | TIM1_CH2 (AF1) | TB6612 #2의 `PWMA` | 제안 |
| FR PWM | PA11 | **Morpho CN10-14** | TIM1_CH4 (AF1) | TB6612 #2의 `PWMB` | **확정(2026-11-27, 6절)** |
| 왼쪽 방향 1 | PB5 | D4 (CN9-5) | GPIO 출력 | #1의 `AIN1`과 `BIN1` | 제안 |
| 왼쪽 방향 2 | PB10 | D6 (CN9-7) | GPIO 출력 | #1의 `AIN2`와 `BIN2` | 제안 |
| 오른쪽 방향 1 | PA12 | **Morpho CN10-12** | GPIO 출력 | #2의 `AIN1`과 `BIN1` | **확정(2026-11-27: PA10에서 변경)** |
| 오른쪽 방향 2 | PA4 | A2 (CN8-3) | GPIO 출력 | #2의 `AIN2`와 `BIN2` | 제안 |
| STBY (공통) | PB0 | A3 (CN8-4) | GPIO 출력 | #1과 #2의 `STBY` | 제안 |
| 엔코더 FL A | PA6 | D12 (CN5-5) | TIM3_CH1 (AF2) | 레벨시프터 → FL 엔코더 A | **시험함** |
| 엔코더 FL B | PA7 | D11 (CN5-4) | TIM3_CH2 (AF2) | 레벨시프터 → FL 엔코더 B | **시험함** |
| 엔코더 RR A | PA0 | A0 (CN8-1) | TIM2_CH1 (AF1) | 레벨시프터 → RR 엔코더 A | 제안 |
| 엔코더 RR B | PA1 | A1 (CN8-2) | TIM2_CH2 (AF1) | 레벨시프터 → RR 엔코더 B | 제안 |
| CAN RX | PB8 | D15 (CN5-10) | CAN1_RX (AF9) | SN65HVD230 `RXD` | **시험함**(내부 풀업 켬) |
| CAN TX | PB9 | D14 (CN5-9) | CAN1_TX (AF9) | SN65HVD230 `TXD` | **시험함** |
| 블루투스 TX | PC6 | **Morpho CN10-4** | USART6_TX (AF8) | HC-05 `RXD` | 제안 |
| 블루투스 RX | PC7 | D9 (CN5-2) | USART6_RX (AF8) | HC-05 `TXD` | 제안 |
| 블루투스 STATE | PB1 | **Morpho CN10-24** | GPIO 입력 | HC-05 `STATE` | 제안 |
| OLED SCL | PB6 | D10 (CN5-3) | I2C1_SCL (AF4) | SSD1306 | **결정(사용)** |
| OLED SDA | PB7 | **Morpho CN7-21** | I2C1_SDA (AF4) | SSD1306 | **결정(사용)** |
| PC 로그 | PA2, PA3 | (ST-LINK) | USART2 | 가상 COM | **시험함** |
| LD2 | PA5 | D13 | GPIO 출력 | 온보드 LED | **시험함** |
| 사용자 버튼 B1 | PC13 | 보드 버튼 | GPIO 입력 | 수동 리셋 입력 후보 | 미정 |

AF 번호는 데이터시트 Table 11에서 읽은 것이다(PA0/PA1 AF1 = TIM2, PA8/PA9 AF1 = TIM1, PC6/PC7 AF8 = USART6, PB6/PB7 AF4 = I2C1, PB8/PB9 AF9 = CAN1). TIM3 AF2는 이전 시험의 `.ioc`와 생성 코드로 확인했다.

## 3. 타이머와 주변장치 사용 현황

| 자원 | 용도 | 비고 |
| --- | --- | --- |
| TIM1 | PWM 4채널(CH1~CH4), 84 MHz, 20 kHz | 2026-11-27 모터별 PWM으로 바꿈(6절). CH1, CH2는 시험함, CH3(PA10), CH4(PA11, Morpho)는 핀 확정(2026-11-27), CubeMX 반영(핀 레벨 시험 B11). 같은 타이머라 주파수가 같다 |
| TIM2 | 엔코더 RR (PA0/PA1) | **32비트** 타이머. Counter Period 기본값 4294967295 |
| TIM3 | 엔코더 FL (PA6/PA7) | 16비트, 이미 시험함 |
| TIM5 | HAL 시간 기준 | 핀이 없고 PA0/PA1을 쓰지 않으므로 TIM2 엔코더와 **충돌하지 않는다** |
| USART2 | ST-LINK 가상 COM | |
| USART6 | HC-05 | PA9/PA10이 TIM1_CH2와 방향 핀으로 쓰이므로 USART1은 쓰지 않는다 |
| CAN1 | PB8/PB9 | |
| I2C1 | OLED | PB6/PB7, 기본 핀 PB8/PB9는 CAN이 쓰므로 대체 핀 |

피한 핀: PB3(SWO와 JTAG), PB4(JTAG의 NJTRST), PA13/PA14(SWD), PA2/PA3(ST-LINK 가상 COM), PA5(LD2).

## 4. TB6612FNG 배선과 데이터시트 확인

데이터시트(`datasheets/TB6612FNG.pdf`, Toshiba 2007-06-30판 2~5쪽)를 이미지로 만들어 표를 직접 읽고 확인했다(2026-11-16). 쪽 번호는 데이터시트의 쪽이다.

### 배선 (결정과 제안)

- **모듈 #1 = 왼쪽(FL, RL), 모듈 #2 = 오른쪽(FR, RR).** 같은 모듈의 `A`와 `B` 채널 입력을 서로 묶어 한 쌍의 GPIO와 한 개의 PWM으로 구동한다(근호 님 결정). 입력만 묶고 **출력은 채널마다 모터 하나씩**이다.
- **STBY**는 두 모듈을 한 핀으로 묶는다(제안).
- 방향: 왼쪽 모터와 오른쪽 모터는 거울 배치라 같은 전진에도 `IN1`/`IN2` 극성이 다를 수 있다. 전진 레벨은 시험으로 정한다.
- 로직 전원(`VCC`)은 Nucleo 3V3로 구동할 수 있다(아래 표로 확인).

### 모듈 핀 (실물 뒷면 사진, 2026-11-16)

근호 님이 보낸 TB6612FNG 모듈 사진([뒷면 라벨](images/tb6612-module-bottom-labels.webp), 뒷면에 핀 이름이 인쇄되어 있고 구멍은 8개씩 두 줄)으로 확인했다. 칩에 대응하는 신호가 데이터시트의 이름과 같다.

| 왼쪽 줄 (위 → 아래) | 오른쪽 줄 (위 → 아래) |
| --- | --- |
| `PWMA` | `VM` |
| `AIN2` | `VCC` |
| `AIN1` | `GND` |
| `STBY` | `AO1` |
| `BIN1` | `AO2` |
| `BIN2` | `BO2` |
| `PWMB` | `BO1` |
| `GND` | `GND` |

연결 계획(모듈 하나당, 같은 모듈의 A·B 입력을 묶는 결정 기준):

| 모듈 핀 | 연결 |
| --- | --- |
| `PWMA`, `PWMB` | **묶지 않고** 모터마다 따로: #1 = PA8, PA10 / #2 = PA9, PA11 (2026-11-27 변경) |
| `AIN1` + `BIN1` | 방향 1 GPIO |
| `AIN2` + `BIN2` | 방향 2 GPIO |
| `STBY` | PB0(두 모듈 공통) |
| `VCC` | Nucleo 3V3 |
| `VM` | 벅 컨버터 6 V(퓨즈·스위치 뒤) |
| `GND` (3곳) | 공통 접지 |
| `AO1`, `AO2` | 그 모듈 채널 A의 모터 |
| `BO1`, `BO2` | 채널 B의 모터 |

**주의: 오른쪽 줄의 B 출력이 `BO2`, `BO1` 순서로 인쇄되어 있다**(A는 `AO1`, `AO2` 순서). 같은 방향으로 구동한 두 모터가 같은 방향으로 돌게 하려면 `AO1`/`BO1`, `AO2`/`BO2`의 **이름**을 기준으로 선을 꽂는다. 이 모듈의 칩 쪽(앞면) 사진에는 핀 이름이 없고 탄탈 커패시터 하나가 있다. 모듈에 풀업이나 레벨 변환은 없는 것으로 보이나 회로도로 확인하지 않았다.

### 데이터시트에서 확인한 값

| 항목 | 값 (쪽) | 이 프로젝트에서의 뜻 |
| --- | --- | --- |
| 로직 전원 `Vcc` | 2.7~5.5 V (3쪽) | Nucleo 3V3로 구동 가능 |
| 입력 High/Low | VIH ≥ Vcc×0.7, VIL ≤ Vcc×0.3 (5쪽) | Vcc 3.3 V면 High ≥ 2.31 V, Low ≤ 0.99 V. 3.3 V GPIO를 그대로 연결 |
| 입력 전압 절대 최대 | −0.2~6 V (3쪽, IN1, IN2, STBY, PWM) | 5 V 신호도 넘지 않지만 3.3 V를 쓴다 |
| 입력 핀 | IN1, IN2, PWM, STBY 모두 **내부 200 kΩ 풀다운** (2쪽) | 핀이 떠 있으면 Low, **STBY가 떠 있으면 대기(출력 꺼짐)**라 안전한 쪽이다 |
| PWM 주파수 | 최대 100 kHz (3쪽) | 20 kHz 사용 가능 |
| 모터 전원 `VM` | 4.5~13.5 V, 절대 최대 15 V (3쪽) | 벅 출력 6 V 사용 가능 |
| 출력 전류(채널당) | 연속 1.0 A(`VM` ≥ 5 V, `VM` 4.5~5 V이면 0.4 A), 절대 최대 1.2 A, 피크 2 A(20 ms, 듀티 ≤ 20 %), 3.2 A(10 ms 한 번) (3쪽) | **FIT0450 정지전류 2.8 A는 정격을 넘는다.** 스톨은 즉시 차단해야 한다(남은 확인 5) |
| 저전압 차단 | 1.9 V 동작, 2.2 V 복귀 (5쪽, 설계값) | `Vcc`가 1.9 V 아래로 떨어지면 꺼진다 |
| 열 차단 | 175 °C, 히스테리시스 20 °C (5쪽, 설계값) | |
| 데드타임 | H→L 50 ns, L→H 230 ns (5쪽, 설계값) | |

### 진리표 (4쪽)

| IN1 | IN2 | PWM | STBY | OUT1 / OUT2 | 동작 |
| --- | --- | --- | --- | --- | --- |
| H | H | H/L | H | L / L | **Short brake** |
| L | H | H | H | L / H | CCW |
| L | H | L | H | L / L | **Short brake** |
| H | L | H | H | H / L | CW |
| H | L | L | H | L / L | **Short brake** |
| L | L | H | H | OFF (고임피던스) | **Stop** (자유 회전) |
| H/L | H/L | H/L | L | OFF (고임피던스) | **Standby** |

이 표에서 알 수 있는 것:

- **한 방향으로 고정하고 PWM으로 속도를 조절하면, PWM이 High인 구간은 구동, Low인 구간은 Short brake**다. 코스팅이 아니라 제동이라 듀티가 낮을수록 제동 시간이 길다. 감속 시험의 "PWM 듀티 0 %가 제동으로 동작한다"는 가정이 데이터시트로 맞는다([감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)).
- **완전 차단(출력 꺼짐)은 두 가지**다: `IN1` = `IN2` = L(Stop, PWM H, STBY H) 또는 `STBY` = L(Standby, 나머지 입력과 무관). 듀티 0 %는 차단이 아니라 제동이다.
- 스톨 시 "PWM 차단"을 어느 쪽으로 할지는 아직 미정이다. 후보와 특성: **`STBY` = L**은 한 핀으로 두 모듈을 한 번에 꺼서 단순하고 핀이 떠도 대기(안전)로 간다. 데이터시트에는 대기에서 복귀하는 시간이 적혀 있지 않아 시험으로 재야 한다.
- `IN1`과 `IN2`가 같이 H이면 PWM과 무관하게 Short brake다. 전진 구동 시 둘을 같이 올리면 안 된다.

## 5. 선택의 이유

- **엔코더 2를 TIM2(PA0/PA1)로:** 두 핀이 Arduino 아날로그 헤더(CN8) 위쪽 두 칸에 나란히 있어 배선하기 쉽다. TIM4(PB6/PB7)도 되지만 PB7이 Morpho에만 있고 OLED가 같은 핀을 쓴다. TIM3은 이미 FL이 쓰고 있다.
- **PWM 2채널(좌우):** 엔코더가 FL, RR 대각선이라 **왼쪽은 FL이, 오른쪽은 RR이 하나씩 측정한다.** 좌우를 따로 구동해야 나중에 좌우 속도 차이를 줄이는 제어를 넣을 수 있다. 4채널(모터마다)은 핀이 늘고, 엔코더 없는 바퀴는 피드백이 없어 이득이 작다.
- **블루투스 USART6:** USART1의 기본 핀 PA9/PA10을 PWM과 방향 핀에 쓰기 때문이다. PC7은 D9(Arduino 소켓), PC6은 Morpho에만 있다.
- **방향 핀 PB5, PB10, PA10, PA4와 STBY PB0:** 같은 SWD/JTAG, 타이머 채널, 통신 핀과 겹치지 않고 Arduino 소켓에서 바로 꽂을 수 있는 핀을 골랐다. PB0, PA4는 아날로그 입력 핀이지만 ADC를 쓰지 않는다.
- **STATE 핀(PB1)과 OLED SDA(PB7):** Arduino 소켓에 남은 핀이 없어 Morpho 핀을 쓴다.

## 6. 결정 (2026-11-16, 근호 님)

1. ~~PWM은 좌우 2채널~~ → **2026-11-27에 바뀜**(아래 4번).
2. **같은 모듈의 A, B 방향 입력(IN1, IN2)을 묶어 쓴다.** GPIO는 방향 4개 + STBY 1개. (PWM 입력을 묶는 부분은 4번으로 대체)
3. **OLED(SSD1306)를 쓴다.** PB6(SCL), PB7(SDA)을 I2C1로 사용한다.
4. **PWM은 모터마다 4채널(2026-11-27, 근호 님).** 이유: FIT0450과 일반 DC 모터는 같은 듀티에서 RPM이 달라서 같은 PWM을 줄 수 없다. 핀(확정, 근호 님이 제안대로 진행하라고 함, 2026-11-27): FL = PA8(CH1), RR = PA9(CH2), RL = PA10(CH3), FR = PA11(CH4, Morpho CN10-14). PA10이 `PWMB`로 쓰이므로 오른쪽 방향 1은 PA10에서 PA12(Morpho CN10-12)로 옮긴다. PWM이 모터마다 갈라진 뒤에도 방향 입력은 모듈별로 묶여 있어, 모터 선 극성은 배선으로 맞춘다(건전지 시험: FL, FR 후진, RL, RR 전진 → [hardware-build-guide](hardware-build-guide.md) 모터 연결표). 엔코더가 없는 RL, FR의 듀티는 같은 쪽 엔코더 바퀴(FL, RR)의 듀티에 비율을 곱하는 방식을 제안하며 비율은 측정으로 정한다. CubeMX와 모델(`nucleo_motor_test4`, `otmc_top`)에 반영했다.

## 7. 확인하지 못한 것

- PA0/PA1과 PA4/PB0/PB1의 5 V 허용 여부. 엔코더는 BSS138을 거치는 확정 설계라 상관없지만, 레벨시프터를 생략하는 안을 검토하려면 데이터시트 Table 10으로 확인해야 한다(TODO).
- 위 핀의 Arduino 소켓/Morpho 위치는 [nucleo-f446re-pinout.md](nucleo-f446re-pinout.md)(UM1724 표)로 대조했다. 근호 님이 보낸 실물 사진(2026-11-16, USB를 위로 둔 방향)에서 Arduino 소켓 라벨 순서(오른쪽 `D15`\~`D0`, 왼쪽 `IOREF`\~`VIN`과 `A0`\~`A5`)가 표와 같은 것을 확인했다. Morpho 바깥 핀은 사진에 라벨이 없어 표로만 대조했다.
- 솔더 브리지 SB46/SB52가 켜져 있으면 PB8/PB9가 A4/A5와 연결된다. 이번 배정은 A4/A5를 쓰지 않는다.
- `.ioc`에는 아직 TIM2, TIM1_CH2, USART6, 방향 GPIO가 없다(추가할 때 Driver `LL`, `Visibility (Static)` 끄기 규칙을 지킨다).
