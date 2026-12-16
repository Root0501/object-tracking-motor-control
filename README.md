# OTMC (Object Tracking Motor Control) — 객체인식 모터제어, STM32 모터제어 파트

카메라가 읽은 속도제한 표지판 값을 CAN으로 받아, 휴대폰(블루투스)으로 조종하는 4WD의 속도를 그 값 아래로 제한하는 프로젝트다. 이 저장소는 그중 **STM32 Nucleo-F446RE 모터제어**를 MATLAB/Simulink 모델 기반으로 개발한 기록이다.

![상한 30을 표시한 OLED와 지령 100 RPM을 보내는 폰](portfolio/images/26-frame-44s.jpg)

*표지판 상한 30이 걸려 OLED에 `LIMIT 30`이 보이고, 폰은 100 RPM 지령을 계속 보내는데도 바퀴는 약 38 RPM으로 돈다(바퀴를 띄운 상태).*

![시스템 아키텍처](docs/images/system-architecture.svg)

**처음 보는 사람은 [포트폴리오 한 장 요약](portfolio/00-summary.md)부터 보세요.**

## 팀

| 담당 | 내용 |
| --- | --- |
| 표지판 인식(Raspberry Pi) | 팀원. 저장소: [kimdon-dot/sign_detector](https://github.com/kimdon-dot/sign_detector). CAN 규격은 [teammate-can-interface](docs/teammate-can-interface.md) |
| STM32 모터제어 | 이 저장소. 요구사항 분석, 아키텍처, Simulink·Stateflow 제어 모델, 코드 생성, 차체 배선, 시험 |

## 하는 일

- **표지판 속도 상한:** CAN으로 받은 제한속도에 비례해 목표 속도를 제한한다. 사용자 지령이 더 높아도 상한을 넘지 않고, 통신이 끊겨도 마지막 상한을 유지한다.
- **블루투스 수동 조종:** 폰 터미널 앱이 8바이트 ASCII 프레임(체크섬 포함)을 20 Hz로 보낸다. 끊기면 1 s 유지 뒤 서서히 감속해 정지한다.
- **보호 기능:** 바퀴 걸림(스톨) 감지와 PWM 차단·재시도·잠금, 감속 기울기 제한, 독립 워치독.
- **상태 표시:** OLED에 현재 상한, 직전 상한, CAN·블루투스 연결 상태를 보여 준다.

## 개발 환경

| 구분 | 내용 |
| --- | --- |
| MATLAB | R2026b (26.2). Simulink, Stateflow, Simulink Coder, Embedded Coder, MATLAB Coder |
| 보드 지원 | STM32 Microcontroller Blockset 26.2 (`STM32F4xx Based` + CubeMX `.ioc`) |
| MISRA 점검 | Simulink Check (Model Advisor). 점검 결과는 [misra-check](docs/misra-check.md) |
| 핀·주변장치 설정 | STM32CubeMX 6.16.0, 펌웨어 패키지 STM32Cube_FW_F4 V1.28.3 |
| 보드 | Nucleo-F446RE (ST-LINK USB 연결) |
| 개발 PC | Windows 11 |

## 재현 방법

### 보드 없이 (PC 시뮬레이션)

MATLAB에서 `otmc.prj`를 열면 경로와 캐시 설정이 자동으로 적용된다. 저장소 폴더에서 명령 창에 입력한다:

```matlab
addpath tests
run_verification                 % PC 시뮬레이션 검사(scripts/check_*.m) 전부
run_verification("selftest")     % 보드 없이 판정 코드 확인
```

### 보드에서

1. [hardware-build-guide](docs/hardware-build-guide.md)와 [pin-assignment](docs/pin-assignment.md)대로 배선한다.
2. `models/otmc_top.slx`를 연다. 이 모델은 **Build 하면 보드에 바로 올라가도록**(`Build, load and run`) 설정돼 있으므로 바퀴를 띄우고 모터 전원을 끈 채 시작한다.
3. 시험은 `run_verification("COM4")`로 한다. 폰 버튼 설정과 시험 목록은 [verification-automation](docs/verification-automation.md)에 있다.

`cubemx/can_test/can_test.ioc`의 펌웨어 패키지 경로는 제작자 PC 기준이라, 다른 PC에서는 CubeMX에서 경로를 다시 지정해야 할 수 있다(확인하지는 않았다).

## 주요 파일

| 파일 | 하는 일 |
| --- | --- |
| `models/otmc_top.slx` | 최상위 모델(10 ms 주기). 아래 블록을 모두 묶고 보드 입출력과 연결 |
| `models/otmc_ctrl.slx` | 제어 알고리즘: 모드 차트, 목표 계산, PID, PWM 차단 |
| `models/mode_chart.slx` | Stateflow 모드 차트(스톨 재시도·잠금, 통신 끊김 처리) 단독 시험용 |
| `models/target_calc.slx` | 목표 속도 계산(사용자 지령과 표지판 상한 중 작은 값) |
| `models/motor_pid.slx` | 속도 PID와 안티와인드업 |
| `models/rpm_meas.slx` | 엔코더 카운트에서 바퀴 RPM 계산 |
| `models/bt_parser.slx`, `bt_parser_fcn.m` | 폰 명령 8바이트 프레임 파서 |
| `models/can_parser.slx`, `can_parser_fcn.m` | CAN 수신 파서(상한 값, 두절 판정) |
| `models/oled_text_fcn.m` | OLED 글자 그리기(한 스텝에 13바이트씩 나눠 전송) |
| `models/experiments/` | 보드 하드웨어 시험 모델(PWM, 엔코더, CAN, HC-05, OLED 등) |
| `data/otmc.sldd` | 데이터 사전(파라미터) |
| `scripts/check_*.m` | PC 시뮬레이션 단언 검사 |
| `scripts/set_misra_config.m`, `fix_misra_code.m` | MISRA 설정 변경과 코드 수정 |
| `scripts/add_watchdog.m` | 워치독 코드 삽입 |
| `scripts/read_*uart.m`, `parse_top_log.m` | 보드가 UART로 보내는 로그 읽기 |
| `tests/run_verification.m` | 요구사항별 시험을 실행하고 판정 |
| `cubemx/can_test/can_test.ioc` | CubeMX 설정(핀, 타이머, CAN, UART, I2C) |

## 폴더

| 폴더 | 내용 |
| --- | --- |
| `models/` | Simulink 모델 (`experiments/` = 시험용, `reference/` = 참조 모델) |
| `scripts/` | 검사·빌드·로그 MATLAB 스크립트 |
| `tests/` | 보드 시험 자동 판정 |
| `cubemx/` | CubeMX `.ioc` |
| `data/` | 데이터 사전 |
| `docs/` | 요구사항, 아키텍처, 설계, 시험 결과 |
| `portfolio/` | 마일스톤별 기록과 사진 |
| `study-notes/` | 학습 노트 |
| `resources/` | MATLAB 프로젝트가 자동으로 만드는 설정 파일. 직접 읽을 필요 없음 |
| `datasheets/` | 데이터시트 (git 제외) |
| `work/` | 캐시·코드 생성 산출물 (git 제외) |

## 상태와 한계

검증은 바퀴를 띄운 상태까지 했다. 바닥 부하에서의 속도, 전류, 정지 거리는 보증하지 않는다. 자세한 내용은 [한 장 요약](portfolio/00-summary.md)의 한계와 [시험 정리](docs/test-summary.md)를 본다.

## 라이선스

[MIT 라이선스](LICENSE)다. 이 저장소의 모델, 스크립트, 문서는 저작권 표시를 남기면 자유롭게 쓰고 고칠 수 있고, 이 저장소를 쓰다가 생긴 문제에 대한 책임은 지지 않는다. 모터를 구동하는 코드이므로 실제 차량이나 장비에 쓰려면 직접 검증해야 한다.

단 `cubemx/can_test/`의 STMicroelectronics가 자동 생성한 코드(`.c`, `.h`, `.s`, `.ld`)는 각 파일 머리의 ST 라이선스 표기를 따르며 MIT가 아니다.
