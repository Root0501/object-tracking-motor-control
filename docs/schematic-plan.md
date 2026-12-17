# 회로도 구성 계획 (KiCad, 캐리어 보드)

작성: 2026-12-17. KiCad 프로젝트 골격은 [hardware/kicad/](../hardware/kicad/)에 있다. 핀은 [pin-assignment.md](pin-assignment.md) 2절과 6절, [hardware-build-guide.md](hardware-build-guide.md)의 연결표(2026-11-27 PWM 4채널 반영)를 따른다. 그 문서에서 "제안"인 핀은 여기서도 제안이다(아래 3절 상태 열).

## 1. 보드의 형태 (가정)

- **캐리어 보드:** Nucleo-F446RE를 소켓에 꽂고, 지금 쓰는 모듈들을 핀 소켓으로 얹는다. 칩을 직접 올리지 않으므로 지금 브레드보드 배선과 같은 회로를 PCB로 옮기는 것이다.
- Nucleo는 Arduino 소켓(CN5, CN6, CN8, CN9)만으로는 부족하다. PA11, PA12, PB7, PC6, PB1이 **Morpho(CN7, CN10)에만** 있어서 Morpho 2×19 소켓 두 줄이 필요하다.
- 모터 전원(6 V)과 로직 전원(3.3 V, 5 V)은 GND를 한 점에서 모으는 지금 구조를 유지한다.
- 이 가정이 PCB 계획과 다르면(예: 칩을 직접 올리는 보드) 시트 구성은 그대로 두고 시트 안의 부품만 바꾸면 된다.

## 2. 시트 구성

| 쪽 | 시트 이름 | 파일 | 들어갈 부품 | 시트 핀(최상위와 연결) |
| --- | --- | --- | --- | --- |
| 1 | 최상위 | `otmc_carrier.kicad_sch` | 하위 시트 5개 | |
| 2 | MCU (Nucleo-F446RE) | `mcu.kicad_sch` | Nucleo 소켓 (Arduino + Morpho) | 신호 20개 전부 |
| 3 | Motor drivers | `motor_drivers.kicad_sch` | TB6612FNG 모듈 #1(왼쪽), #2(오른쪽), 벌크 콘덴서, 모터 단자 4개 | PWM 4, 방향 4, STBY |
| 4 | Encoders | `encoders.kicad_sch` | BSS138 4채널 모듈, 엔코더 커넥터 FL, RR | 엔코더 3.3 V 쪽 4개 |
| 5 | Comms (CAN, BT, OLED) | `comms.kicad_sch` | SN65HVD230 모듈, CAN 커넥터, HC-05, OLED | CAN 2, UART 2, STATE, I2C 2 |
| 6 | Power | `power.kicad_sch` | XT30 입력, 퓨즈, 6 V 벅(미정), MP1584 5 V 벅, Nucleo VIN 입력 | 없음(전원 레일은 글로벌 라벨) |

연결 방식:

- **신호**는 하위 시트의 계층 라벨 → 최상위의 시트 핀 → 같은 이름의 로컬 라벨로 이어진다. 최상위 그림 한 장에서 어느 시트끼리 무엇이 오가는지 보인다.
- **전원 레일**(아래 4절)은 시트마다 글로벌 라벨로 놓았다. 부품을 놓을 때 KiCad 전원 심볼(`power:` 라이브러리)로 바꾸거나 같은 이름의 글로벌 라벨을 그대로 써도 된다. 이름이 같으면 연결된다.
- 각 하위 시트 왼쪽 위에 그 시트에 놓을 부품과 주의 사항을 적어 두었다.

## 3. 신호 넷 이름 표

방향은 MCU 기준이다. 상태 열은 [pin-assignment.md](pin-assignment.md) 2절의 상태를 옮긴 것이다.

| 넷 이름 | 방향 | MCU 핀 | Nucleo 위치 | 주변장치 | 도착 시트 | 연결 대상 | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `MOT_FL_PWM` | 출력 | PA8 | D7 (CN9-8) | TIM1_CH1 | Motor | #1 `PWMA` | 시험함 |
| `MOT_RL_PWM` | 출력 | PA10 | D2 (CN9-3) | TIM1_CH3 | Motor | #1 `PWMB` | 확정 |
| `MOT_RR_PWM` | 출력 | PA9 | D8 (CN5-1) | TIM1_CH2 | Motor | #2 `PWMA` | 제안 |
| `MOT_FR_PWM` | 출력 | PA11 | Morpho CN10-14 | TIM1_CH4 | Motor | #2 `PWMB` | 확정 |
| `MOT_L_IN1` | 출력 | PB5 | D4 (CN9-5) | GPIO | Motor | #1 `AIN1` + `BIN1` | 제안 |
| `MOT_L_IN2` | 출력 | PB10 | D6 (CN9-7) | GPIO | Motor | #1 `AIN2` + `BIN2` | 제안 |
| `MOT_R_IN1` | 출력 | PA12 | Morpho CN10-12 | GPIO | Motor | #2 `AIN1` + `BIN1` | 확정 |
| `MOT_R_IN2` | 출력 | PA4 | A2 (CN8-3) | GPIO | Motor | #2 `AIN2` + `BIN2` | 제안 |
| `MOT_STBY` | 출력 | PB0 | A3 (CN8-4) | GPIO | Motor | #1, #2 `STBY` | 제안 |
| `ENC_FL_A` | 입력 | PA6 | D12 (CN5-5) | TIM3_CH1 | Encoders | BSS138 `LV1` | 시험함 |
| `ENC_FL_B` | 입력 | PA7 | D11 (CN5-4) | TIM3_CH2 | Encoders | BSS138 `LV2` | 시험함 |
| `ENC_RR_A` | 입력 | PA0 | A0 (CN8-1) | TIM2_CH1 | Encoders | BSS138 `LV3` | 제안 |
| `ENC_RR_B` | 입력 | PA1 | A1 (CN8-2) | TIM2_CH2 | Encoders | BSS138 `LV4` | 제안 |
| `CAN_TXD` | 출력 | PB9 | D14 (CN5-9) | CAN1_TX | Comms | SN65HVD230 `D` | 시험함 |
| `CAN_RXD` | 입력 | PB8 | D15 (CN5-10) | CAN1_RX | Comms | SN65HVD230 `R` | 시험함 |
| `BT_TXD` | 출력 | PC6 | Morpho CN10-4 | USART6_TX | Comms | HC-05 `RXD` | 제안 |
| `BT_RXD` | 입력 | PC7 | D9 (CN5-2) | USART6_RX | Comms | HC-05 `TXD` | 제안 |
| `BT_STATE` | 입력 | PB1 | Morpho CN10-24 | GPIO | Comms | HC-05 `STATE` | 제안(아직 안 씀) |
| `I2C1_SCL` | 출력 | PB6 | D10 (CN5-3) | I2C1_SCL | Comms | OLED `SCL` | 결정 |
| `I2C1_SDA` | 양방향 | PB7 | Morpho CN7-21 | I2C1_SDA | Comms | OLED `SDA` | 결정 |

시트 안에서만 쓰는 넷(최상위로 나오지 않음):

| 시트 | 넷 이름 | 뜻 |
| --- | --- | --- |
| Motor | `MOT_FL_O1`, `MOT_FL_O2` | #1 `AO1`, `AO2` → FL 모터 단자 |
| Motor | `MOT_RL_O1`, `MOT_RL_O2` | #1 `BO1`, `BO2` → RL 모터 단자 |
| Motor | `MOT_RR_O1`, `MOT_RR_O2` | #2 `AO1`, `AO2` → RR 모터 단자 |
| Motor | `MOT_FR_O1`, `MOT_FR_O2` | #2 `BO1`, `BO2` → FR 모터 단자 |
| Encoders | `ENC_FL_A_5V`, `ENC_FL_B_5V`, `ENC_RR_A_5V`, `ENC_RR_B_5V` | BSS138 `HV1`~`HV4` ↔ 엔코더 커넥터 |
| Comms | `CAN_H`, `CAN_L` | SN65HVD230 버스 쪽 → CAN 커넥터(라즈베리파이) |

이름 규칙: `기능_위치_신호`, 대문자와 `_`만 쓴다. 바퀴 위치는 FL, FR, RL, RR, 좌우 묶음은 L, R. 5 V 쪽 신호는 `_5V`를 붙인다. 모듈 뒷면의 B 출력은 `BO2`, `BO1` 순서로 인쇄되어 있으니 배치할 때 이름으로 연결한다([pin-assignment.md](pin-assignment.md) 4절).

## 4. 전원 레일

| 레일 | 만드는 곳 | 전압 | 쓰는 곳 |
| --- | --- | --- | --- |
| `+BATT` | Power: 2S 배터리 → XT30 → 퓨즈 5 A | 6.0~8.4 V | 6 V 벅, 5 V 벅 입력 |
| `+6V_MOT` | Power: 6 V 벅 (**부품 미정**) | 6.0 V | TB6612 `VM` ×2 |
| `+5V_AUX` | Power: MP1584 벅 | 5.0 V | 엔코더 `VCC` ×2, BSS138 `HV` |
| `VIN_NUCLEO` | Power: 9V 배터리 입력(지금 방식) | 7~12 V | Nucleo `VIN` (CN6-8), JP5 = `E5V` |
| `+5V_NUCLEO` | MCU: Nucleo `+5V` (CN6-5) | 5 V | HC-05 `VCC` (지금 시험 방식) |
| `+3V3` | MCU: Nucleo `+3.3V` (CN6-4) | 3.3 V | TB6612 `VCC`, BSS138 `LV`, SN65HVD230, OLED |
| `GND` | 공통 | 0 V | 전부 |

PCB 단계에서 나눌 넷 클래스(제안, 아직 프로젝트 파일에 넣지 않음): `+BATT`, `+6V_MOT`, 모터 출력 넷은 굵은 선(4모터 전류 기준, 6 V 벅이 정해진 뒤 계산), 나머지는 기본.

## 5. TODO (정해지지 않은 것)

1. **6 V 벅 부품.** 기존 XL4015(HW-316E)는 입력 8~36 V라 2S 리튬(6.0~8.4 V)과 맞지 않아 다시 고르는 중이다. 정해지면 Power 시트에 넣고 `+6V_MOT` 정격 전류를 적는다.
2. **Nucleo 전원.** 9V 배터리를 계속 쓸지, 메인 배터리에서 5 V를 만들어 `E5V`로 줄지.
3. **HC-05 전원.** `+5V_NUCLEO`(지금) 대 `+5V_AUX`. 5 V 전류 합산을 아직 재지 않았다.
4. **CAN 종단 저항.** SN65HVD230 모듈에 120 Ω이 있는지 회로도(`SN65HVD230-CAN-Board-Schematic.pdf`)로 확인하고, 보드에 끊을 수 있는 점퍼를 둘지.
5. **OLED 핀 순서와 I2C 풀업.** 모듈마다 다르므로 실물 인쇄로 확인.
6. **커넥터 종류.** 모터(나사 단자 대 JST-XH), 엔코더(4핀 대 6핀 FIT0450 케이블 그대로), 배터리(XT30 PCB형).
7. **"제안" 상태의 핀**(3절 표)은 보드를 주문하기 전에 CubeMX와 시험으로 한 번 더 확인한다. 특히 PA9(RR PWM)와 USART6.
8. 엔코더는 FL, RR **2개만** 연결하는 결정(2026-11-16)을 따랐다. RL, FR에도 엔코더를 달려면 타이머(TIM4 등)와 핀을 새로 정해야 한다.
