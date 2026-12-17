# OTMC 캐리어 보드 KiCad 프로젝트

Nucleo-F446RE를 꽂고 모듈(TB6612FNG ×2, BSS138, SN65HVD230, HC-05, OLED, 벅)을 얹는 캐리어 보드의 회로도 골격이다. 시트 구성, 넷 이름, TODO는 [docs/schematic-plan.md](../../docs/schematic-plan.md)에 있다.

| 파일 | 내용 |
| --- | --- |
| `otmc_carrier.kicad_pro` | 프로젝트 파일. KiCad에서 이 파일을 연다 |
| `otmc_carrier.kicad_sch` | 최상위 시트. 하위 시트 5개와 시트 사이 신호 |
| `mcu.kicad_sch` | Nucleo-F446RE 소켓 |
| `motor_drivers.kicad_sch` | TB6612FNG 모듈 2개, 모터 단자 |
| `encoders.kicad_sch` | BSS138 레벨시프터, 엔코더 커넥터(FL, RR) |
| `comms.kicad_sch` | CAN(SN65HVD230), 블루투스(HC-05), OLED |
| `power.kicad_sch` | 배터리 입력, 퓨즈, 6 V 벅(부품 미정), 5 V 벅 |

- KiCad 7 형식으로 저장했다(이 저장소를 만든 환경에서 검증할 수 있는 버전). 팀은 **KiCad 10**을 쓴다(2026-12-17, 근호 님). KiCad 10은 옛 형식을 그대로 열고, 저장하면 KiCad 10 형식으로 바뀐다. 처음 열었을 때 모든 시트를 한 번 저장해 커밋하면 이후 변경 이력이 깔끔하다. KiCad 10 형식으로 저장한 파일은 KiCad 7~9에서 열리지 않는다.
- 지금은 **부품 심볼이 없다.** 시트, 시트 핀, 계층 라벨, 전원 레일 라벨, 부품 메모만 있다. 부품을 놓을 때 라벨에 선을 이어 쓴다.
- PCB 파일(`.kicad_pcb`)은 아직 없다. 회로도를 채운 뒤 PCB 편집기에서 "회로도에서 PCB 업데이트"로 만든다.
