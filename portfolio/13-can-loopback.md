# 13. CAN 루프백 송수신 — 겉보기 성공을 가려내고, 레지스터로 원인(CANRX 동기)을 찾기

- 날짜: 2026-11-16
- 모델: `models/experiments/nucleo_can_test.slx`(`CAN Write` → `CAN Read` → UART), 직접 제작. 이전 모델 `can_test.slx`를 복사해 시작했다
- CubeMX 설정: `cubemx/can_test/can_test.ioc` (CAN1 `Loopback`)
- PC 스크립트: `scripts/read_can_uart.m`
- 관련 노트: [CAN 루프백 UART 값 읽는 법](../study-notes/STM32-하드웨어/CAN-루프백-UART-값-읽는-법.md), [bxCAN 루프백 모드](../study-notes/STM32-하드웨어/bxCAN-루프백-모드.md), [CubeMX와 Simulink 설정 정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2-7절
- 이전 기록: [11 엔코더 입력과 UART 출력](11-encoder-tim3-uart.md)
- 상태: **보드 안 루프백에서 `CAN Write`가 보낸 프레임을 `CAN Read`가 그대로 받는 것을 확인했다**(식별자 100, 길이 8, 3초 300프레임, 첫 바이트 증가가 빠짐없이 1). CANRX(PB8)를 High로 잡아야 했고, 처음에는 점퍼로, 이어서 CubeMX 내부 풀업으로 해결해 점퍼 없이 재현했다. 트랜시버·라즈베리파이 연결·500 kbps 일치·종단 저항은 이 시험에서는 확인하지 못했다(실제 버스는 [26](26-can-real-bus-end-to-end.md)에서 확인). 커밋 해시: `be635dc`(루프백 기록), 풀업 변경은 `f1ebf90`

## 목표

CLAUDE.md 남은 확인 1번(F446RE에서 Simulink CAN 블록이 쓸 수 있는가)의 마지막 항목이다. 빌드는 이미 성공했으므로(`images/92`) 이번에는 **보드 안에서 송수신이 실제로 되는지**를 트랜시버와 다른 CAN 노드 없이 확인한다. 안 되면 CubeMX + HAL 코드를 C 블록으로 잇거나 통신 방식을 바꿔야 해서 설계가 달라지는 항목이다.

## 구성

CubeMX에서 CAN1 동작 모드를 `Loopback`으로 바꿨다. 이렇게 하면 보낸 메시지가 수신 쪽으로 되돌아와 필터를 통과하면 수신 FIFO에 쌓인다(RM0390 30.5절).

![CubeMX CAN1 Operating Mode = Loopback](images/93-can-loopback-cubemx-operating-mode.webp)

*CubeMX CAN1 Parameter Settings. Operating Mode `Loopback`, Prescaler 6, BS1 11 Times, BS2 2 Times → 500000 bit/s. 나머지(Time Triggered, Bus-Off 자동 관리, Wake-Up, 재전송, FIFO Locked, 송신 우선순위)는 Disable. `.ioc`에는 `CAN1.Mode=CAN_MODE_LOOPBACK`.*

| 곳 | 설정 | 이유 |
| --- | --- | --- |
| CubeMX | CAN1 Operating Mode `Loopback`, 500 kbps(6, 11, 2) | 트랜시버·다른 노드 없이 송수신 확인. 속도는 실제 버스 때 그대로 쓰려고 유지 |
| 모델 설정 | 고정 스텝 0.01 s, `Build, load and run`, `STM32F4xx Based` + `can_test.ioc` | 100 Hz 주기. 이번에는 보드에 올려야 하므로 `Build`가 아니라 `Build, load and run` |
| `Counter Free-Running` | 8비트, 샘플 시간 0.01 | 첫 데이터 바이트가 1씩 늘어 "새 메시지가 도착했는지"를 구분 |
| `Constant` + `Mux` | 카운터 + `zeros(1,7,'uint8')` → `CAN Write` `Data` | `uint8` 8바이트 만들기 |
| `Constant` 8, 100 | `CAN Write` `Length`, `Id` | 데이터 길이, 식별자(100은 임의 선택) |
| `CAN Read`/`Write` | **상태 출력과 FIFO 수준 출력을 켬(2차부터)** | 1차에서 수신이 없었는데도 성공처럼 보였다(문제 1) |
| `Byte Pack` | 입력 8개 `{'uint8','uint8','uint8','uint32','uint32','uint8','uint32','uint8'}`, 정렬 1 → 24바이트 | 데이터, 길이, 식별자, 수신 FIFO·상태, 송신 FIFO·상태를 빈칸 없이 붙임 |
| `UART/USART Write` | USART2, blocking 끔, 길이 지정 끔 | ST-LINK 가상 COM으로 PC에 전송, 제어 주기가 전송을 기다리지 않게 |

![1차 시험 모델 (상태 출력 없음)](images/95-can-loopback-first-run-model.png)

*1차 시험 모델. `CAN Read`의 `Data`, `Length`, `Id`만 `Byte Pack`(헤더 170 포함 4입력)으로 묶어 USART2로 보낸다. 송신은 `Counter`+`Mux`로 만든 8바이트, `Length` 8, `Id` 100.*

![CAN Read 블록 설정 (1차)](images/94-can-read-block-first-run-status-off.png)

*`CAN Read`의 설정창(1차). Module CAN1, Data, Unpacked, FIFO 0, `Output status`와 `Output receive FIFO fill level` 등이 모두 꺼져 있다.*

## 결과

### 1차: 겉보기 성공 (프레임 14바이트, 상태 출력 없음)

```
받은 바이트 4228, 프레임 302 (100.7개/초)
첫 바이트 증가량 분포: 0 0개, 1 301개, 그 밖 0개
출력2 값: 11 / 출력3 값: 14
```

첫 바이트가 301번 모두 1씩 늘어 성공처럼 보였다. 그러나 `Length`가 11, `Id`가 14로 보낸 값(8, 100)과 달랐다.

### 2차: 상태 출력을 넣었더니 송수신 모두 실패

```
받은 바이트 7224, 프레임 301
수신 상태: 0(수신함) 0개, 1(수신 없음) 301개
송신 상태: 0(성공) 0개, 그 밖 301개 / 송신 빈 메일박스 값: 0
```

수신 상태와 송신 상태가 301개 모두 1(실패)이었다.

### CAN1 레지스터 (CubeProgrammer Hot plug, `0x40006400`)

![CAN1 레지스터 읽기](images/96-can1-registers-inak-stuck.webp)

*STM32CubeProgrammer, ST-LINK Hot plug 연결, Device memory 주소 `0x40006400`, 크기 `0x20`, 32비트로 읽음(프로그램 실행 중).*

| 레지스터 | 값 | 뜻 |
| --- | --- | --- |
| MCR (`…400`) | `00010010` | 초기화 요청 해제(INRQ=0), 자동 재전송 끔(NART=1, CubeMX와 일치) |
| MSR (`…404`) | `00000009` | **INAK=1: 하드웨어가 초기화 모드에서 못 나옴** |
| TSR (`…408`) | `1C000000` | 송신 메일박스 3개 모두 비어 있음 |
| ESR (`…418`) | 0 | 오류 없음 |
| BTR (`…41C`) | `401A0005` | **LBKM=1(루프백 켜짐)**, BRP 5, TS1 11 TQ, TS2 2 TQ → `.ioc`와 일치 |

### 3차: PB8(D15)을 3V3에 점퍼로 연결하고 리셋 → 성공

```
받은 바이트 7225, 프레임 300 (100.0개/초)
수신 상태: 0(수신함) 300개, 1(수신 없음) 0개
송신 상태: 0(성공) 300개, 그 밖 0개 / 송신 빈 메일박스 값: 2
수신 FIFO 채움 값: 0 / 길이 값: 8 / 식별자 값: 100
수신한 프레임의 첫 바이트 증가량: 1 299개, 그 밖 0개
```

수신 300개 모두 성공, 식별자 100, 길이 8, 첫 바이트가 299번 모두 1씩 증가(손실 없음). 송신 직후 빈 메일박스 2는 "방금 요청한 메일박스 하나가 사용 중"이라는 정상 값이고, 수신 FIFO 0은 "하나 읽고 나서 남은 것 없음"이다. 점퍼 연결 상태와 재시험 사진은 없다(TODO). 점퍼 후 레지스터는 다시 읽지 않았다(INAK가 풀렸는지는 수신 성공으로 추정).

### 4차: 점퍼 없이, CubeMX PB8 내부 풀업으로 → 성공

```
받은 바이트 7239, 프레임 301 (100.3개/초)
수신 상태: 0(수신함) 301개, 1(수신 없음) 0개
송신 상태: 0(성공) 301개, 그 밖 0개 / 송신 빈 메일박스 값: 2
수신 FIFO 채움 값: 0 / 길이 값: 8 / 식별자 값: 100
수신한 프레임의 첫 바이트 증가량: 1 300개, 그 밖 0개
```

CubeMX에서 PB8 `Pull-up`을 저장하고, 점퍼를 빼고, 모델을 저장해 `Build, load and run`으로 다시 올렸다. 3차와 같은 결과다. 점퍼를 뺀 상태에서 시험한 것을 근호 님이 확인했다. CubeMX CAN1 GPIO Settings 화면(근호 님 제공)에서 PB8 `CAN1_RX`가 `Pull-up`(Modified 체크), PB9 `CAN1_TX`가 `No pull-up`인 것을 확인했다.

![CubeMX CAN1 GPIO Settings, PB8 Pull-up](images/109-cubemx-can1-pb8-pullup.webp)

*CubeMX CAN1 > GPIO Settings. PB8 `CAN1_RX`: Alternate Function, `Pull-up`, Maximum output `Very High`, Modified 체크. PB9 `CAN1_TX`: `No pull-up and no pull-down`. 핀 그림에서 PA8 = `TIM1_CH1`, PA9 = `TIM1_CH2`, PA0 = `TIM2_CH1`, PA1 = `TIM2_CH2`도 함께 보인다.*

![점퍼를 뺀 Nucleo 보드](images/97-nucleo-can-loopback-no-jumper.webp)

*4차 시험 때 보드(USB 연결, MB1136 rev C). Arduino 소켓에 점퍼선이 꽂혀 있지 않다. D15(SCL, 오른쪽 위 묶음 맨 위)에 3V3 점퍼가 없는 상태에서 위 결과가 나왔다.*

## 문제와 해결

### 문제 1: 수신이 없는데도 성공처럼 보인 시험

- **증상:** 1차에서 첫 바이트가 1씩 늘고 에러 없이 끝났다. `Length` 11, `Id` 14는 이상했지만 처음에는 "의미를 모르는 출력"으로만 봤다.
- **원인:** 생성 코드(`nucleo_can_test.c`)와 MathWorks의 `stm_can_hal.c`를 읽어 확인했다. `MW_CAN_ReceiveMessage`는 FIFO가 비면 **값을 쓰지 않고 1을 반환**하고, 상태 출력이 없던 모델은 반환값을 버린다. 데이터 버퍼는 송신 데이터와 같은 변수(코드 생성의 변수 재사용)라 직전 스텝의 송신 카운터가 남아 있었고, `Id` 14는 UART 전송이 남긴 "보낸 바이트 수"(14)였다.
- **해결:** `CAN Read`/`Write`의 상태 출력과 FIFO 수준 출력을 켜고 프레임을 24바이트로 늘려 **수신 여부를 직접 값으로** 보게 했다. 시험 결과 해석 규칙을 `CAN-루프백-UART-값-읽는-법` 노트에 남겼다.
- **교훈:** 값이 그럴듯해도 상태(반환값) 없이는 통과로 보지 않는다. 기대값(`Id` 100, `Length` 8)과 다른 값이 보이면 이유를 먼저 설명해야 한다.

### 문제 2: AI 안내(Claude)의 해석 하나가 틀렸다

- **증상:** 2차에서 `txFifo` = 0을 "송신 메일박스가 가득 찼고 `HAL_CAN_Start`는 성공했다"고 해석했다.
- **원인 확인:** 레지스터를 읽어 보니 TSR의 메일박스 3개가 모두 비어 있었다. `HAL_CAN_GetTxMailboxesFreeLevel` 소스를 읽으니 HAL 상태가 `READY`/`LISTENING`이 아니면 비어 있어도 0을 돌려준다. 즉 0은 "시작 실패 상태(`ERROR`)"였다.
- **해결:** 추정을 버리고 레지스터를 직접 읽는 방법으로 바꿨다. 노트와 todo의 해석을 고쳤다.
- **교훈:** AI 답은 가설이다. 소스나 측정으로 확인하기 전에는 결론으로 쓰지 않는다.

### 문제 3: 루프백인데도 CAN 코어가 시작하지 못함 (INAK = 1)

- **증상:** 설정은 모두 맞았다(BTR이 `.ioc`와 일치, LBKM = 1). 그런데 MSR의 INAK가 1로 남아 코어가 초기화 모드를 못 벗어났고, `HAL_CAN_Start`가 10 ms 타임아웃 후 `ERROR`가 되어 송신 요청을 거부했다.
- **원인(실측으로 확인):** RM0390은 초기화 모드를 나가기 전 **CANRX에서 11개 연속 열성 비트가 보일 때까지 기다린다**고 하고, 루프백은 "CANRX 핀 값을 무시한다"고도 적고 있다. 문서만으로는 이 동기 구간도 핀을 무시하는지 알 수 없었다. 트랜시버가 없어 PB8(CAN RX)이 떠 있는 상태였고, **PB8을 3V3에 묶자 바로 송수신이 되었다.** 즉 루프백이어도 코어 시작 단계는 CANRX가 High여야 한다.
- **해결:** 먼저 PB8(Arduino D15)을 3V3에 점퍼로 연결해 가설을 확인했고(3차), 영구 해결로 CubeMX의 CAN1 GPIO Settings에서 PB8을 `Pull-up`으로 바꿨다(`.ioc`의 `PB8.GPIO_PuPd=GPIO_PULLUP`, 생성된 `stm32f4xx_hal_msp.c`에서도 `GPIO_PULLUP` 확인, PB9 TX는 `NOPULL` 그대로). 점퍼를 빼고 같은 결과를 재현했다(4차, 점퍼를 뺀 상태임을 근호 님이 확인). 트랜시버를 연결하면 SN65HVD230이 RXD를 High로 잡아 풀업이 해가 되지 않을 것으로 보지만 실제 버스에서 확인하지는 않았다.
- **교훈:** "문서에 핀 값은 무시한다고 쓰여 있다"와 "핀을 신경 쓸 필요가 없다"는 같지 않았다. 레지스터를 읽는 것이 문서 해석 논쟁보다 빨랐다.

## 판단 근거

| 선택 | 이유 |
| --- | --- |
| 루프백 시험부터 | 트랜시버(SN65HVD230)와 라즈베리파이 없이도 `CAN Write` → `CAN Read` 블록 경로가 보드에서 도는지 먼저 확인할 수 있다 |
| UART 프레임에 상태·FIFO 수준을 넣음 | 반환값을 버리는 블록 설정에서는 수신 여부를 알 수 없다. 로그 한 줄로 원인(수신 없음, 송신 실패, 시작 실패)을 가를 수 있게 했다 |
| 원인 파악에 CubeProgrammer 레지스터 읽기 | 디버거 없이 Hot plug로 실행 중인 보드의 CAN 상태(INAK, TSR, BTR)를 직접 볼 수 있다. 가설 둘 중 하나(루프백 미적용)를 즉시 기각했다 |

## 한계와 다음 단계

- **내부 풀업은 책상 시험용이다:** 트랜시버가 없는 상태에서 충분했다. 실제 버스(`Normal` 모드, SN65HVD230 연결)에서 INAK가 정상적으로 풀리는지는 다시 확인해야 한다.
- **루프백만 확인:** SN65HVD230 배선, 라즈베리파이와의 500 kbps 일치, 종단 저항, 실제 ACK는 확인하지 못했다. 실제 버스에서는 모드를 `Normal`로 되돌려야 한다.
- **단일 노드, 3초 300프레임:** 장시간 안정성, 수신 FIFO 오버런, 다른 식별자와 데이터 길이는 시험하지 않았다. 폴링(1 ms 대기)으로 읽는다.
- **모델 저장본:** 보드에 올린 24바이트·상태 출력 구성이 `nucleo_can_test.slx` 저장본에 반영된 것을 확인했다(`CAN Read` 상태·수신 FIFO 출력 켬, `CAN Write` 상태·송신 FIFO 출력 켬, `Byte Pack` 8입력). `Stop time` 10.0이 보드 실행에 영향을 주는지는 확인하지 못했다.
- **다음:** CAN 메시지 형식(`Vref`, `control_state`, 하트비트)을 팀원과 정하고, SN65HVD230을 연결해 `Normal` 모드로 실제 버스 시험(라즈베리파이와 500 kbps 일치).

## 재현 정보

- 모델: `models/experiments/nucleo_can_test.slx`, 스크립트: `scripts/read_can_uart.m`(`read_can_uart("COM4", 3)`, 파서 자체 시험 `read_can_uart("selftest")`)
- 생성 코드 확인 위치: `work/codegen/nucleo_can_test_ert_rtw/nucleo_can_test.c`(git 제외), MathWorks 소스 `toolbox/stm32b/stm32shared/src/stm_can_hal.c`
- 레지스터 읽기: STM32CubeProgrammer, ST-LINK Hot plug, `0x40006400`~`0x4000641C`(MCR, MSR, TSR, RF0R, RF1R, IER, ESR, BTR)
- 커밋: `be635dc`(루프백), `f1ebf90`(PB8 풀업)
