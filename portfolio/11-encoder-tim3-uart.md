# 11. 엔코더 입력(TIM3)과 UART 출력 — 점퍼 시험으로 방향 응답, 100 Hz 프레임 수신 확인

- 날짜: 2026-11-10
- 모델: `models/experiments/nucleo_encoder_test.slx`(방향을 LD2로 확인), `nucleo_encoder_uart_test.slx`(카운트·방향을 UART로 전송), 직접 제작
- CubeMX 설정: `cubemx/can_test/can_test.ioc` (TIM3 추가)
- PC 스크립트: `scripts/read_encoder_uart.m`
- 관련 노트: [CubeMX와 Simulink 설정 정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md), [UART 프레임과 파서 시험](../study-notes/STM32-하드웨어/UART-프레임과-파서-시험.md), [타이머·클록·주파수 계산](../study-notes/STM32-하드웨어/타이머-클록-주파수-계산.md)
- 이전 기록: [10 PWM 출력](10-pwm-output-tim1.md)
- 상태: **Encoder 블록이 F446RE에서 빌드되고, B상 레벨에 따라 방향이 바뀌는 것과 UART 프레임 100 Hz 수신을 확인했다. 실제 모터 엔코더(A/B 90° 어긋남) 시험은 아직 하지 않았다**

## 목표

속도 PID의 피드백인 `rpm_meas`는 모터 엔코더 카운트에서 나온다. 남은 확인 1의 두 번째 항목(Encoder 블록이 F446RE에서 빌드·동작하는가)이다. 모터 없이 할 수 있는 만큼 먼저 확인하고, 값을 눈으로 보려고 PC로 보내는 UART 경로도 함께 만들었다. 이 UART 경로는 나중에 PID 튜닝 로그에도 쓸 수 있다.

## 구성

![CubeMX TIM3 설정](images/83-encoder-cubemx-tim3-config.webp)

*CubeMX의 TIM3. `Combined Channels` = `Encoder Mode`, `Encoder Mode TI1 and TI2`, Prescaler 0, Counter Period 65535, 극성 Rising, Input Filter 0. PA6가 `TIM3_CH1`, PA7이 `TIM3_CH2`.*

![드라이버와 함수 호출 설정](images/84-encoder-cubemx-driver-ll-function-calls.webp)

*Project Manager > Advanced Settings. TIM3도 LL, `MX_TIM3_Init`의 `Visibility (Static)`은 꺼짐. PWM 때 오류로 알게 된 조건 두 가지를 처음부터 맞췄다.*

![Encoder 블록 설정창](images/85-encoder-block-dialog-tim3.png)

*`Encoder` 블록. `Timer module` TIM3, `direction output` 켬(`Dir` 포트 생김), `reset input` 끔, Sample time -1.*

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | `Encoder Mode TI1 and TI2` (x4) | A, B 모든 에지를 세어 TI1만 세는 방식(x2)의 2배 분해능 |
| CubeMX | Counter Period 65535 | 16비트 최대. 오버플로는 카운트 차이 계산에서 처리 |
| CubeMX | Driver `TIM3` = LL, static 끔 | 10(PWM)의 오류 2·3과 같은 조건 |
| Simulink | `Encoder`: TIM3, direction output 켬 | 방향을 확인하려고 |
| Simulink | `UART/USART Write`: USART2, blocking 끔 | ST-LINK 가상 COM(PC), 제어 루프가 전송을 기다리지 않게 |
| Simulink | `Byte Pack` `{'uint8','uint32','uint8'}` | 헤더 170, 카운트, 방향을 6바이트 프레임으로 |

생성 코드에서 설정 반영을 확인했다: `LL_TIM_ENCODERMODE_X4_TI12`, PA6/PA7 대체 기능 AF2, Autoreload 65535, 입력 필터 없음.

## 시험 방법

모터 없이 하려고 TIM1이 PA8로 내는 20 kHz PWM(10에서 검증)을 A상(PA6)에 점퍼로 넣고, B상(PA7)을 GND 또는 3V3에 연결했다. 모델은 `Dir` 출력을 LD2(PA5)에 연결했다. 이후 `Count`와 `Dir`을 UART로 보내 PC의 MATLAB(`serialport`, 115200)에서 읽었다.

## 결과

### LD2로 본 방향 응답

![PA7 = 3V3, LD2 켜짐](images/80-encoder-test-pa7-3v3-ld2-on.webp)

*PA8 → PA6 점퍼, PA7 → 3V3. LD2(초록)가 켜져 있다.*

| B상(PA7) | LD2 | 해석 |
| --- | --- | --- |
| GND (Low) | 꺼짐 | 방향 비트 0 (증가). 사진은 없음, TODO |
| 3V3 (High) | **켜짐** | 방향 비트 1 (감소) |

A의 에지는 같은데 B 레벨만 바꿨더니 방향이 바뀌었다. TIM3이 A와 B를 모두 읽고 엔코더 모드가 동작한다는 증거다.

### UART로 받은 프레임

![MATLAB 수신 결과](images/87-uart-frames-received-100hz.png)

*`read_encoder_uart("COM4", 3)`, PA7 = 3V3 상태. 1800바이트, 300프레임(100.0개/초), 카운트 65535 고정, 방향 300개 모두 1.*

| 항목 | 값 | 의미 |
| --- | --- | --- |
| 받은 바이트 | 1800 | 300 × 6바이트. 빠진 바이트 없음 |
| 프레임 수 | 300 / 3초 | 샘플 시간 0.01 s와 일치 |
| 카운트 | 65535 | 0에서 1 감소(부호 있게 −1) |
| 방향 | 1 | 감소. B = High와 일치 |

## 문제와 해결

### 1. 점퍼 시험의 원리를 잘못 안내했다 (설계 단계 오류)

- **오해:** B를 고정하면 A 펄스가 한 방향으로 계속 센다고 생각했다("10 ms당 약 400씩 증가").
- **관찰:** LD2가 B = GND에서 꺼지고, A 점퍼를 빼면 켜지는 등 해석이 어긋났다.
- **원인:** 엔코더 모드는 A의 에지마다 B의 레벨로 방향을 정한다. B가 고정이면 A의 상승 에지는 한 방향, 하강 에지는 반대 방향으로 세어 카운트는 ±1로 흔들릴 뿐 늘지 않는다. 방향 비트는 마지막 에지를 따른다. 진짜 엔코더는 A, B가 90° 어긋난 신호를 낸다.
- **결론:** 이 점퍼 시험은 "B 레벨에 따라 방향이 바뀌는가"만 확인할 수 있다. 계속 한 방향으로 세는지는 실제 모터 엔코더로 확인해야 한다. 노트의 해당 설명을 정정했다.

### 2. `Dir`이 `boolean`이라 `Byte Pack`의 `uint8` 입력과 불일치

![데이터형 불일치 오류](images/81-uart-err-dir-boolean-vs-uint8.png)

*고치기 전. `Byte Pack` 3번 입력은 `uint8`인데 `Dir`이 `boolean`.*

![수정한 모델](images/82-uart-model-dir-uint8-convert.png)

*`Data Type Conversion`(`uint8`)을 `Byte Pack`으로 가는 가지에만 넣었다. `Digital Port Write`로 가는 가지는 `boolean` 그대로. 데이터형 표시가 일관됨.*

### 3. PC 스크립트의 파서가 실제 입력에서 실패

![파서 오류](images/86-uart-parser-error-double-vs-uint8.png)

*고치기 전. `좌변 크기가 1x1이고 우변 크기가 8x1이기 때문에 값을 대입할 수 없습니다`(`parseFrames`의 `typecast`). 수정 후 다시 실행한 결과는 위 "UART로 받은 프레임" 사진.*

- **원인:** `read(s, n, "uint8")`는 형식을 지정해도 `double`을 돌려준다. `typecast`가 `double` 4개를 `uint32`로 바꾸면 8개가 나와 오류가 났다. 파서 자체 시험은 `uint8` 배열을 넣어서 통과했고 이 차이를 놓쳤다.
- **해결:** 파서 안에서 `uint8`로 변환하고, 시험 입력도 `double`로 바꿔 실제 반환 형식과 같게 했다.
- **교훈:** 시험 입력은 값뿐 아니라 형식까지 실제와 같게 만들어야 한다.

## 판단 근거

- **카운트를 UART로 PC에서 숫자로 확인:** LED는 방향만 보여 주고 PWM+멀티미터는 간접적이다. UART는 값을 그대로 보여 주고 나중에 PID 로그에도 쓴다.
- **바이트 프레임으로 전송:** Simulink에서 숫자를 문자열로 바꾸는 것은 번거롭다. 바이트로 묶어 보내고 PC에서 해석한다.
- **헤더 + 6바이트 간격 확인:** 카운트 안에 170이 섞여도 오인하지 않게 한다.
- **점퍼 시험을 먼저:** 모터 엔코더는 5 V 전원(판매처 사양 4.5~7.5 V)이라 신호 레벨 문제가 겹친다. 논리와 UART 경로를 먼저 분리해서 확인했다.

## 한계와 다음 단계

- **한 방향으로 계속 세는지는 확인하지 못했다.** 모터 엔코더(A/B 90° 어긋남)를 손으로 돌려 카운트가 오르내리는지 본다.
- **회전당 카운트를 모른다.** 판매처 사양은 16펄스/회전(모터축)으로 출력축 1회전 1920이지만, 채널당 펄스인지 확인하지 못했다. 4배로 세면 7680이다. 출력축을 한 바퀴 돌려 카운트를 읽어 실측한다.
- **엔코더 5 V 신호:** 판매처 사양은 동작 전압 4.5~7.5 V다. 3.3 V로 구동해도 되는지, PA6/PA7이 5 V 허용 핀인지 확인이 필요하다(`docs/todo.md`). 확정 설계는 BSS138 레벨시프터다.
- B = GND 사진, 점퍼 시험에서 B = GND일 때 카운트 1·방향 0이 나오는지 확인은 남았다.
- 카운트는 `uint32`로 오지만 16비트 값이다. 속도는 `int16`으로 해석한 카운트 차이로 구한다.
- 재현: `models/experiments/nucleo_encoder_uart_test.slx`, `scripts/read_encoder_uart.m`, `cubemx/can_test/can_test.ioc`, git 커밋 `45ec6ef`.
