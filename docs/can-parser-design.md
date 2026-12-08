# `CanParser` 설계 (표지판 CAN 프레임 수신)

작성: 2026-12-08. 프레임은 [teammate-can-interface](teammate-can-interface.md)(ID `0x100`, 4바이트, 10 Hz), `control_state`와 `hb_ok`의 뜻은 [drive-control-design 7장 4번](drive-control-design.md)에서 확정했다. 이 문서는 **그 프레임을 `otmc_ctrl`의 입력(`vref`, `control_state`, `hb_ok`)으로 바꾸는 블록**의 설계다. 4장의 항목은 제안이다. 블록은 근호 님이 만든다.

## 1. 위치

```
CAN Read(CAN1) ─ data, length, id, status ─► CanParser ─► vref, control_state, hb_ok ─► otmc_ctrl 입력 2, 3, 4
                                                  └────► lost_cnt (진단용, 로그·OLED)
```

## 2. 인터페이스 (시험 스크립트가 확인한다)

모델 `models/can_parser.slx` 최상위의 서브시스템 **`CanParser`**. 샘플 시간 0.01 s.

| 구분 | 이름 | 형 | 뜻 |
| --- | --- | --- | --- |
| 입력 1 | `rx_data` | `uint8` 8개 | `CAN Read`의 데이터. 앞 4바이트만 쓴다 |
| 입력 2 | `rx_len` | `uint8` | 데이터 길이(DLC) |
| 입력 3 | `rx_id` | `uint32` | 식별자 |
| 입력 4 | `rx_status` | `uint8` | **0 = 이번 스텝에 받음, 1 = 받은 것 없음** |
| 출력 1 | `vref` | `uint8` | 마지막으로 받아들인 프레임의 바이트 0 |
| 출력 2 | `control_state` | `uint8` | `vref`가 30, 60, 90, 120 중 하나면 1, 아니면 0 |
| 출력 3 | `hb_ok` | `boolean` | 최근 0.5 s 안에 프레임을 받았으면 1 |
| 출력 4 | `lost_cnt` | `uint16` | 빠진 프레임 누적 수(alive로 계산) |

## 3. 처리 규칙 (한 스텝마다)

1. **받아들이는 조건:** `rx_status == 0` 그리고 `rx_id == 256`(= `0x100`) 그리고 `rx_len == 4`. 하나라도 아니면 `rx_data`를 **쳐다보지 않는다.**
   - `CAN Read`는 받은 것이 없으면 출력을 갱신하지 않아 낡은 값이 남는다([포트폴리오 13](../portfolio/13-can-loopback.md)에서 겉보기 성공의 원인).
   - 루프백 시험에서 쓴 식별자 `100`은 **10진수**였다. 팀원의 ID는 16진수 `0x100` = **256**이다.
2. 받아들이면 `vref` = 바이트 0. 바이트 1(확정 중)과 바이트 3(상태)은 쓰지 않는다.
3. 받아들이면 감시 시간을 0으로, 아니면 1 늘린다(최대 50). `hb_ok` = (감시 시간 < 50). 마지막 프레임으로부터 50번째 스텝에 0이 된다.
4. `lost_cnt`: 받아들였고 **그 직전까지 `hb_ok`가 1이었고** alive(바이트 2)가 이전과 다르면 `mod(alive - 이전 - 1, 256)`을 더한다. 그다음 이전 alive를 갱신한다.
5. 처음 상태: `vref` = 0, `control_state` = 0, `hb_ok` = 0, `lost_cnt` = 0.

상한을 유지하는 일은 이 블록이 하지 않는다. `TargetCalc`가 `hb_ok`이고 `control_state == 1`일 때만 새 값을 받아 보관한다.

## 4. 제안 (확정 아님)

- DLC가 4가 아닌 프레임은 버림
- 바이트 0이 네 값이 아니면(0 또는 엉뚱한 값) `vref`는 그 값 그대로 두고 `control_state` = 0으로 무시시킴
- 0.5 s 넘게 끊겼다가 온 첫 프레임은 `lost_cnt`에 넣지 않음(팀원 프로그램을 다시 켜면 alive가 0부터라 가짜 손실이 된다)

## 5. 시험

1. **PC:** `scripts/check_can_parser.m`이 6 s(600스텝) 시나리오를 넣고 모든 스텝을 기준 구현과 비교한 뒤, 손으로 정한 시점을 단언한다. 낡은 값이 남은 스텝, 다른 ID(100), 다른 DLC, `byte1 = 0`, 엉뚱한 속도, alive 건너뜀과 255 → 0, 두절, 팀원 재시작을 넣었다.

```powershell
matlab -batch "run('scripts/check_can_parser.m')"
```

2. **보드 루프백(PC 시험 통과 뒤):** `CAN Write`로 `0x100` 프레임을 10 Hz로 보내고 `CAN Read` → `CanParser` → UART 로그로 확인한다. 송신 코드 `models/experiments/can_test_tx_fcn.m`, 판정 `scripts/read_can_parser_uart.m`(PC에서 송신 코드 → `CanParser` → 판정까지 통과, 2026-12-08), 설정은 [설정 노트 2-23](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md).
3. **`otmc_top`에 넣기:** 상수 `vref`, `control_state`, `hb_ok`를 이 블록 출력으로 바꾼다. 프레임이 없으면 `control_state` = 0이라 지금처럼 상한 없이 달린다.

## 6. 만드는 방법

`BtParser`와 같게 `MATLAB Function` 블록 하나에 `persistent` 상태 4개(마지막 바이트 0, 감시 시간, 이전 alive, 손실 수)를 두면 된다. 출력 형은 2장 표대로 맞춘다.
