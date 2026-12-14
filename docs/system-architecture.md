# 시스템 아키텍처 (최종)

작성 2026-12-10, 갱신 2026-12-14. 보드에 올라간 `models/otmc_top.slx`(블록, 상태 차트), CubeMX 설정(`cubemx/can_test/can_test.ioc`), [핀 배정](pin-assignment.md)을 기준으로 정리했다. 요구사항은 [요구사항 분석](requirements-analysis.md), 시험 결과는 [시험 정리](test-summary.md)에 있다.

## 1. 전체 그림

![시스템 아키텍처](images/system-architecture.svg)

편집용 원본은 [OTMC_architecture_stateflow.drawio](OTMC_architecture_stateflow.drawio)의 "시스템 아키텍처" 페이지다. 두 그림은 `scripts/gen_architecture.js`로 함께 만든다.

## 2. 구성 요소

| 구성 요소 | 역할 | 담당 |
| --- | --- | --- |
| 카메라, Raspberry Pi 4 | 속도제한 표지판 인식, CAN 송신 | 팀원 경돈 |
| CAN HAT(MCP2518FD), SN65HVD230 | CAN 버스 양 끝 | 팀원 / 근호 |
| 휴대폰(BT 터미널 앱), HC-05 | 속도 조종 | 근호 |
| Nucleo-F446RE | 속도 상한, 모드, 속도 제어, 보호 | 근호 |
| TB6612FNG ×2, DC 모터 ×4 | 구동. FL·RR은 FIT0450(엔코더), RL·FR은 일반 DC([제작 지침서](hardware-build-guide.md)) | 근호 |
| 엔코더 2개(FL, RR), BSS138 | 속도 되먹임 | 근호 |
| OLED SSD1306 | 상한·직전 상한·CAN·BT 표시 | 근호 |

## 3. 인터페이스

| 구간 | 규격 | MCU 핀 |
| --- | --- | --- |
| Pi → Nucleo | CAN 500 kbit/s, 표준 ID `0x100`, 4바이트, 10 Hz | CAN1 PB8(RX), PB9(TX) |
| 휴대폰 → Nucleo | 블루투스 SPP → UART 9600, 8바이트 ASCII([명령 사양](bt-command-spec.md)) | USART6 PC7(RX), PC6(TX) |
| Nucleo → 모터 드라이버 | PWM 20 kHz 4채널 | TIM1 PA8(FL), PA9(RR), PA10(RL), PA11(FR) |
| | 방향(모듈별 A·B 입력 묶음), STBY | PB5, PB10(왼쪽), PA12, PA4(오른쪽), PB0 |
| 엔코더 → Nucleo | A/B 2상, 5 V → 3.3 V, 출력축 1회전 3840카운트 | FL TIM3 PA6·PA7, RR TIM2 PA0·PA1 |
| Nucleo → OLED | I2C Fast | I2C1 PB6(SCL), PB7(SDA) |
| Nucleo → PC | UART 115200, 19바이트, 100 Hz([프레임](top-model-design.md)) | USART2 PA2·PA3 |

## 4. 소프트웨어 구조 (`otmc_top`, 10 ms 베어메탈)

```mermaid
flowchart LR
    UART["USART6 Read"] --> BT["BtParser<br/>체크섬, 끊김 0.3 s"]
    CAN["CAN Read"] --> CP["CanParser<br/>상한 값, 두절 0.5 s"]
    ENC["Encoder FL, RR"] --> RPM["RpmMeas<br/>평균, 최솟값"]
    BT -- "지령, 끊김, 해제" --> CHART
    BT -- 지령 --> TC
    CP -- "Vref, 유효, 수신 중" --> TC
    RPM -- "평균 RPM" --> PID
    RPM -- "최솟값" --> STALL
    subgraph Ctrl
        CHART["모드 상태 차트"] -- stop_cmd --> TC["TargetCalc<br/>min(지령, 상한) → 가감속 제한 → RPM"]
        TC -- "목표 RPM" --> PID["PID"]
        PID --> GATE["차단 스위치"]
        STALL["StallDetect"] --> CHART
        CHART -- "구동 허용" --> GATE
    end
    GATE -- "듀티(4채널 같은 값)" --> PWM["PWM, STBY"]
    CP --> OLED["OLED 문자 → I2C"]
    BT --> OLED
    CHART --> LOG["PC 로그(USART2)"]
    WD["Watchdog<br/>스텝 끝에서 IWDG 갱신"]
```

- 한 스텝(10 ms) 안에서 읽기 → 판단 → 출력 → 로그를 한 번씩 한다. RTOS는 쓰지 않는다.
- `PC 로그`에는 지령, 끊김, 구동 허용, 정지, 듀티, 목표·측정 RPM, 엔코더 카운트가 실린다.
- 속도 값은 0~120 척도로 통일하고, 마지막에 `RPM = 척도 / 120 × RPM_MAX(100)`로 바꾼다.

## 5. 모드 (상태 차트)

진입 동작과 전이 조건까지 그린 그림: [stateflow.svg](images/stateflow.svg)(drawio "스테이트플로우" 페이지와 같음).

```mermaid
stateDiagram-v2
    [*] --> Init
    Init --> Drive: 초기화 완료, 지령 0
    Drive --> Safe_Stop: 스톨
    Safe_Stop --> Drive: 2 s 뒤 재시도
    Safe_Stop --> Fault_Latched: 재시도 3회 초과
    Fault_Latched --> Init: R (스톨 없음)
    Drive --> BT_Lost: 블루투스 끊김
    BT_Lost --> Drive: Hold에서 복구, 또는 Recovering 0.5 s 안정
    BT_Lost --> Safe_Stop: 스톨
    state BT_Lost {
        [*] --> Hold
        Hold --> Decel: 1 s 경과
        Decel --> Recovering: 복구, 지령 0
        Recovering --> Decel: 다시 끊김 또는 지령이 0 아님
    }
```

`S`(정지)는 상태를 바꾸지 않고 지령을 0으로 만들며, 속도 1 이하의 `D`가 와야 다시 따른다.

## 6. 안전 장치

| 상황 | 동작 | 위치 |
| --- | --- | --- |
| 블루투스 명령이 0.3 s 없음 | 1 s 유지 → 감속 정지 → 지령 0 뒤 재개 | BtParser, 차트 |
| CAN 두절 | 마지막 상한 유지 | TargetCalc |
| 깨진 명령·프레임 | 버림 | BtParser, CanParser |
| 스톨(듀티 높은데 속도 0) | PWM 차단, 3회 재시도 뒤 잠금 | StallDetect, 차트 |
| 프로그램 멈춤 | 약 0.1 s 뒤 리셋, 지령 0 뒤 재출발 | Watchdog |
| 핀이 떠 있음(리셋 중) | TB6612 내부 풀다운으로 STBY Low(출력 꺼짐) | 드라이버 |
| 전원 이상 | 5 A 퓨즈, 배터리 보호회로, 전원 3계통 분리 | 하드웨어 |

## 7. 처음 설계에서 바뀐 것

| 항목 | 처음 | 최종 | 이유 |
| --- | --- | --- | --- |
| PWM | 좌우 2채널 | 모터별 4채널 | 모터 종류에 따라 듀티를 다르게 줄 여지(2026-11-27). 지금 4채널은 같은 값 |
| 엔코더 | 4개 | 2개(FL, RR 대각선) | 레벨시프터 1개로 충분(2026-11-16) |
| 하트비트 | 별도 CAN 신호 | 새 프레임 수신 시각으로 판정 | 팀원 프레임 그대로 사용 |
| RTOS | 적용 | 베어메탈 | 10 ms 한 주기로 충분(2026-12-10) |
| 조종 앱 | 전용 앱 | 범용 터미널 앱 | 요구 시험을 통과(2026-12-10) |
| 멈춤 대책 | 없음 | 워치독 | 요구사항 분석에서 발견(2026-12-10) |

## 8. 확인 범위와 남은 것

- 바퀴를 띄운 상태까지 확인했다. 바닥 부하의 속도, 전류, 정지 거리는 모른다.
- 엔코더 없는 RL, FR은 되먹임도 스톨 감지도 없다.
- HC-05 `STATE` 핀(PB1)은 배정만 했고 쓰지 않는다.
- 5 V 전류 합산(Nucleo 5V 핀의 HC-05)은 재지 않았다(TODO).
- 모터 전원 커패시터(1000 µF + 0.1 µF)와 모터 단자 4곳의 0.1 µF, 차체 충전 포트(XT30)는 장착했다(2026-12-14 근호 확인). 노이즈 억제 효과는 재지 않았다.
- RL·FR(일반 DC)은 FL·RR과 같은 듀티를 받는다. 속도 차이에 따른 바퀴 끌림과 발열은 확인하지 않았다.
