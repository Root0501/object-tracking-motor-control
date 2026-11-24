# 15. HC-05 블루투스 연결 — 폰에서 안 보이던 원인을 Nucleo 중계로 AT 명령을 읽어 찾기

날짜: 2026-11-23

## 목표

블루투스 수동 조종([CLAUDE.md](../CLAUDE.md) "블루투스 수동 조종")의 첫 단계로, HC-05(ZS-040)를 Nucleo의 USART6(PC6 TX, PC7 RX)에 연결하고 안드로이드 폰의 터미널 앱에서 **보드가 보낸 글자를 받는 것**까지 확인한다. 전용 앱은 팀원이 만들 예정이라 범용 앱(Serial Bluetooth Terminal)으로 시험한다.

## 구성

| 항목 | 값 |
| --- | --- |
| 보드 | NUCLEO-F446RE, 홀더(약 8 V)를 `VIN`에 연결, JP5는 `E5V` 쪽(2026-11-23 전원 시험) |
| 블루투스 | HC-05(ZS-040), VCC → Nucleo `5V` 핀(무부하 측정 4.78 V), GND 공통 |
| 배선 | HC-05 `TXD` → PC7(`D9`), HC-05 `RXD` → CN10-4(PC6) |
| CubeMX | USART6 `Asynchronous`, 9600 8N1, Driver `LL`, `MX_USART6_UART_Init` Static 끔 |
| 시험 모델 | `models/experiments/nucleo_hc05_test.slx`: `Counter Limited`(상한 25, Sample time 0.1) + `Constant` 65 → `Add` → `UART/USART Write`(USART6, blocking 끔) → 'A'~'Z'가 0.1 s마다 나감 |
| 중계 모델 | `models/experiments/nucleo_hc05_at.slx`: PC ↔ USART2(ST-LINK 가상 COM, 115200) ↔ USART6 양방향 중계(`UART/USART Read`의 `Output read length`와 `UART/USART Write`의 `Specify length of data to write` 사용) |

설정과 이유는 [CubeMX와-Simulink-설정-정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2-10, 2-11절.

![중계 모델](images/15-hc05-relay-model.png)
*PC → USART2 → USART6(위), USART6 → USART2 → PC(아래) 중계. 위쪽 `Counter` 줄은 AT 시험 때 지워야 했다.*

## 결과

폰의 Serial Bluetooth Terminal(Bluetooth Classic 탭)에서 HC-05(주소 98:D3:41:F6:EC:C1)에 연결하자 `ABCDEFGHIJKLMNOPQRSTUVWXYZABC...`가 순서대로 이어서 올라왔다(Nucleo → HC-05 → 폰, 9600 baud). 글자가 깨지거나 빠지는 것은 보이지 않았다. 도착 속도(초당 10자 예상)와 글자 손실률은 재지 않았다(TODO).

![폰 기기 목록](images/15-phone-devices-hc05-paired.jpg)
*주소 98:D3:41:F6:EC:C1이 AT로 읽은 `ADDR`과 같다.*

![폰 터미널 수신](images/15-phone-terminal-abc-stream.jpg)
*`Connected` 이후 A~Z 순환 수신(보내기 방향).*

**받기 방향(2026-11-24):** `nucleo_hc05_echo`(`UART/USART Read`(USART6, Data length 32, Sample time 0.01) → `UART/USART Write`(USART6, 길이 지정)로 받은 글자를 그대로 돌려보냄)로 시험했다. 폰에서 `A`, `B`, `hello`, 46자(`ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789abcdefghij`), `A`를 빠르게 여러 번 보냈고 **모두 같은 글자가 돌아왔다**(빠진 글자 없음, 3번 연속 `A`도 3번 돌아옴).

![폰 에코 시험](images/15-phone-terminal-echo.jpg)
*파랑 = 폰이 보낸 글자, 초록 = 돌아온 글자. 앱 시각은 폰 기준이다.*

앱 시각의 보냄→받음 간격(왕복): 38, 29, 34, 37 ms가 많았고 170 ms(46자), 230 ms, 338 ms, 356 ms도 있었다(총 12쌍 중 눈으로 읽은 값, 재시험 필요). 왕복 시간이라 편도 지연과는 다르다. BT 두절 판정(명령 0.3 s 무수신, [CLAUDE.md](../CLAUDE.md))을 정할 때 이 변동 폭을 고려해야 한다(TODO: 폰 앱이 10 Hz로 보낼 때 도착 간격을 직접 측정).

## 문제와 해결

**증상:** HC-05 LED는 빠르게 깜빡이는데 폰의 블루투스 검색 목록에 HC-05가 없었다.

![폰 검색에 HC-05 없음](images/15-phone-scan-hc05-not-found.jpg)
*`연결 가능한 기기`에 `BID-AT200`만 있다. HC-05 없음.*

**원인 추적 (HC-05의 상태를 읽을 수단이 없었다):** USB-UART 어댑터가 없어서 Nucleo로 PC와 HC-05 사이를 중계해 AT 명령을 보내기로 했다.

1. **중계 경로 분리 시험.** 처음엔 어디가 문제인지 몰라 구간별로 나눴다.
   - HC-05를 빼고 PC6과 PC7을 점퍼로 직접 연결(루프백)해도 응답이 없었다.
   - `Read`(USART2)를 `Write`(USART2)에 바로 연결한 에코에서는 `AT` + CR/LF 4바이트가 4바이트로, 이어서 32바이트를 보내면 합계 36바이트로 돌아왔다 → **USART2 쪽과 길이 연결은 정상**, 문제는 USART6 쪽으로 좁혀졌다.

![USART2 에코 시험](images/15-usart2-echo-test.png)
*`AT`(4바이트) 후 `n = 4`, 32바이트 추가 후 `n = 36`.*

2. **핀 위치 확인.** UM1724 그림 24로 CN10의 홀수 핀이 안쪽 열임을 확인하고, 멀티미터 도통으로 CN10-3이 `SCL/D15`(PB8)와 울리는 것을 확인했다 → 이웃 CN10-4가 PC6. 점퍼를 올바른 핀(CN10-4와 PC7)에 꽂자 루프백에서 `n = 4`가 돌아왔다 → 중계 경로 전체 정상.

![루프백 성공](images/15-usart6-loopback-n4.png)
*PC6 ↔ PC7 직결 후 `AT` 전송, `n = 4`.*

3. **AT 모드에서 응답 없음, 원인은 `.ioc` 저장 누락.** HC-05를 AT 모드(LED 2초에 한 번)로 만들고 `AT`를 보냈지만 응답이 없었다. CubeMX 화면은 38400이었지만 저장된 `.ioc`를 열어 보니 `USART6.BaudRate=9600`이었다(`Ctrl+S` 누락, 빌드는 저장된 `.ioc`를 읽는다). 저장 후 다시 빌드하자 `OK`가 왔다. 고치기 전 화면이 아래 사진이다.

![AT 무응답](images/15-hc05-at-no-response.png)
*저장 전 빌드로 보낸 `AT`: `readline`이 시간 초과(빈 값).*

![CubeMX 화면의 38400](images/15-cubemx-usart6-38400-screen.png)
*화면에는 38400이었다. 저장된 `.ioc`는 9600이었다.*

![AT OK](images/15-hc05-at-ok.png)
*저장·재빌드 후 `AT` → `OK`(+ CR/LF) 4바이트.*

4. **원인 확정: 마스터 모드.** 여러 AT 명령으로 모듈 상태를 읽었다.

![HC-05 상태](images/15-hc05-at-status-master.png)
*`ROLE:1`(마스터), `UART:9600,0,0`, `PIN:"1234"`, `ADDR:98D3:41:F6ECC1`, `STATE:INITIALIZED`, `CMODE:0`, `VERSION:3.0-20170601`.*

마스터 모듈은 상대를 찾아가 연결하는 쪽이라 폰의 검색 목록에 나타나지 않는다(LED가 빠르게 깜빡여도 폰이 찾을 수 있는 상태는 아니었다).

**해결:** `AT+ROLE=0`을 보내 `OK` 응답을 확인했고(슬레이브로 변경), 전원을 버튼 없이 다시 켜자 폰의 검색 목록에 HC-05가 나타나 페어링되고 연결됐다. `AT+CMODE=1`과 `AT+ROLE?`, `AT+CMODE?`는 같은 시도에서 응답이 오지 않아(시간 초과) 값을 되읽지 못했다. 슬레이브 동작은 폰 연결로 확인됐지만 `CMODE` 값은 확인하지 못했다(TODO). 이후 USART6를 9600으로 되돌려 `.ioc`를 저장하고 `nucleo_hc05_test`로 다시 빌드했다.

## 판단 근거

- **어댑터 대신 Nucleo 중계:** USB-UART 어댑터 주문 기록이 없었고(대신 로직 애널라이저를 주문), 기존에 검증된 USART2(ST-LINK 가상 COM)와 `UART/USART Read/Write` 블록 조합만으로 해결할 수 있었다. 로직 애널라이저는 읽기 전용이라 AT 명령을 보낼 수 없다.
- **구간 분리(루프백, 에코):** 한 번에 PC → Nucleo → HC-05 전체를 의심하지 않고 "USART2만 → USART6 루프백 → HC-05" 순서로 가정을 하나씩 제거해 `.ioc` 문제와 핀 문제를 따로 찾았다.
- **데이터 보율 9600 유지:** HC-05의 `AT+UART?`가 9600이라 코드를 바꿀 필요가 없었다. AT 모드 통신은 별도 보율(38400, 일반적으로 알려진 값, 시험으로 응답 확인)이다.

## 한계와 다음 단계

- 받기 방향은 에코로 확인했다(위). 글자 손실률과 지연의 통계(수백 개)는 아직이고, 에코는 받은 값을 해석하지 않는다. 명령 프레임 파서는 설계 단계다.
- 송신(A~Z)과 수신(에코)을 한 모델에서 동시에 돌리는 시험은 아직. 보율 9600이 BT 속도 지령(10 Hz 이상) 프레임에 충분한지는 명령 프레임이 정해진 뒤 계산(TODO).
- `CMODE` 값 확인, 연결 끊김 후 자동 재연결 동작 확인(`STATE` 핀 PB1 연결 포함)은 아직.
- 5 V를 Nucleo `5V` 핀에서 받는 구성의 전류 여유는 미측정(알려진 한도 [CLAUDE.md "남은 확인" 3번]).
- 전용 앱과 명령 프레임(고정 길이 + 체크섬)은 팀원 작업/설계 대기.
- 로직 애널라이저가 도착하면 PC6 파형으로 보율을 직접 측정할 수 있다.

## 재현 정보

- 모델: `models/experiments/nucleo_hc05_test.slx`, `models/experiments/nucleo_hc05_at.slx`, `.ioc`: `cubemx/can_test/can_test.ioc`
- 노트: [CubeMX와-Simulink-설정-정리](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2-10, 2-11, [Nucleo-커넥터와-솔더-브리지](../study-notes/STM32-하드웨어/Nucleo-커넥터와-솔더-브리지.md), [로직-애널라이저](../study-notes/STM32-하드웨어/로직-애널라이저.md)
- 커밋: TODO(아직 커밋 안 함)
