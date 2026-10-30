# 객체인식 모터제어 프로젝트 — 계획

Oct 26, 2026 · @근호

## 프로젝트 개요

카메라로 속도제한 표지판을 인식하고, 그 제한속도에 비례해 4WD 모터 속도를 제어하는 프로젝트입니다. 개발은 MATLAB/Simulink로 하고 PCB 작업은 하지 않습니다.

| 항목 | 내용 |
| --- | --- |
| 인식 대상 | 속도제한 표지판 |
| 제어 목표 | 인식한 제한속도에 맞춘 모터 속도 제어 (표지판 값을 비례 축소해 RPM 또는 선속도로 대응) |
| 개발 환경 | MATLAB/Simulink 모델 기반 개발 (라즈베리파이 쪽 인식은 Simulink 미사용) |
| 모터드라이버 | TB6612FNG 모듈 |

## 구성

하드웨어는 첨부한 부품 시트("사용하는 부품")를 기준으로 하고, 전원은 보조배터리·9V·리튬 2직렬로 분리하는 구조로 확정했습니다.

| 분류 | 부품 | 수량 | 담당 |
| --- | --- | --- | --- |
| 모터 | DFRobot FIT0450 엔코더 모터 (6V, 160RPM, 120:1) | 4 | 근호 |
| 제어 보드 | STM32 Nucleo-F446RE (bxCAN 내장) | 1 | 근호 |
| 모터 드라이버 | TB6612FNG 모듈 (2모듈 = 4채널) | 2 | 근호 |
| CAN | SN65HVD230 트랜시버 (Nucleo 쪽) | 1 | 근호 |
| CAN | MCP2518FD/2515 인터페이스 (라즈베리파이 쪽, 보유) | 1 | 팀원 |
| 엔코더 입력 | BSS138 4채널 레벨시프터 (5V → 3.3V, 8채널) | 2 | 근호 |
| 영상처리 | Raspberry Pi 4 Model B 8GB, 카메라, microSD 64GB | 1세트 | 팀원 |
| 디버깅 | 0.96" OLED(SSD1306), 브레드보드, 멀티미터 | 1세트 | 근호 |

**전원 분리 구조**

| 대상 | 전원 | 비고 |
| --- | --- | --- |
| 라즈베리파이 | 보조배터리 5V | 모터 전원과 완전 분리 |
| STM32 Nucleo | 9V 배터리 | 독립 급전 |
| 모터(TB6612FNG VM) | 3.7V 리튬 2직렬, 약 7.4V | 벅 컨버터 모듈(XL4015/LM2596 등)로 6V 근처까지 감압 (완충 시 약 8.4V는 FIT0450 동작 상한 7.5V 초과) |

전원을 나눠 쓰더라도 제어 신호가 오가려면 각 전원의 GND를 한 점에서 공통으로 묶어야 합니다.

모터 전원 경로는 보호회로 내장 리튬 2직렬 → 퓨즈·스위치 → 벅 컨버터(6V) → TB6612FNG입니다.

## 역할과 데이터 흐름

&#91;embedded content: 데이터 흐름 · 라즈베리파이 3단계, Nucleo 5단계, 엔코더 피드백\]

경돈 님의 라즈베리파이가 인식한 제한속도 값을 CAN으로 보내면, 근호 님의 Nucleo가 이를 모터 속도 지령으로 바꿔 PID로 4개 모터를 제어하고 엔코더 값을 되먹입니다.

## 작성할 산출물

속도제한 표지판 인식 기반 속도 제어 시나리오에 맞춰 네 가지를 작성합니다.

| 산출물 | 다룰 내용 |
| --- | --- |
| 요구사항 분석 | 표지판 인식 → CAN 전달 → 속도 대응 → 4모터 속도 제어의 요구사항과 시험 항목(V모델) |
| 시스템 아키텍처 설계 | 라즈베리파이 ↔ CAN ↔ Nucleo → TB6612FNG → 모터·엔코더, 분리 전원 구조 |
| 스테이트플로우 | Stateflow로 표현할 동작 상태와 전이 (예: 초기화, 정상 주행, 속도 변경, 통신 두절 등 폴트) |
| 포트폴리오 기록 체크리스트 | 설계·검증 과정을 면접용 자료로 남기기 위한 기록 항목 |

## 버전 관리 계획

개인 개발은 MATLAB 내장 Git으로 로컬 저장소에서 관리하고, 라즈베리파이 인식 코드와 STM32 모델을 합치는 통합 단계부터 GitHub를 씁니다.

| 단계 | 도구 | 하는 일 |
| --- | --- | --- |
| 개인 개발 | MATLAB 내장 Git (로컬 저장소) | 모델·스크립트 변경 이력 관리, 이전 버전 복구 |
| 통합 | GitHub (새 통합용 저장소) | 인식(라즈베리파이) 코드와 STM32(Simulink) 모델을 한 저장소로 합침 |

**MATLAB Git 설정 시 챙길 것**

- .slx, .mdl, .sldd는 binary 형식으로 등록해야 합니다. 등록하지 않으면 자동 병합 중 파일이 깨질 수 있습니다.
- 모델 병합 충돌은 MathWorks가 권장하는 모델 자동 병합 기능으로 처리합니다.
- GitHub 연결 전에 SSH 키를 만들어 MATLAB Git 설정에서 켜고 GitHub 계정에 공개키를 등록하면, 로그인 창이 반복해서 뜨지 않습니다.
- 코드 생성 폴더와 캐시(예: slprj)는 .gitignore로 제외하는 방안을 제안합니다.

출처: [Set Up Git Source Control](https://www.mathworks.com/help/matlab/matlab_prog/set-up-git-source-control.html)

## 확정된 사항과 남은 확인 사항

전원 구조, 모터 전원 경로, IMU 제외, 속도 대응 방식은 확정됐고, 남은 확인 사항은 엔코더·레벨시프터용 5V 공급과 벅 컨버터 출력 확인입니다.

**확정**

- 전원: 라즈베리파이는 보조배터리(5V), STM32는 9V 배터리, 모터는 리튬 2직렬(약 7.4V)로 분리
- 모터 전원: 리튬 2직렬 → 퓨즈·스위치 → 벅 컨버터(XL4015, 5A급, 출력 6V) → TB6612FNG. 리튬 배터리는 보호회로 내장 제품을 구입했고 충전기를 추가
- 스톨 보호: 전류 센서는 두지 않고, 듀티는 높은데 엔코더 속도가 0인 상태가 일정 시간 이어지면 PWM을 차단
- IMU(MPU-6050): 사용하지 않음
- 속도 대응: 표지판 값을 비례 축소해서 RPM 또는 선속도로 대응시킴
- 라즈베리파이 쪽 표지판 인식: Simulink를 쓰지 않음
- 버전 관리: 개인 개발은 MATLAB 내장 Git, 인식(라즈베리파이)과 STM32를 합칠 때는 GitHub의 새 통합용 저장소 사용

**남은 확인**

- 벅 컨버터 출력: 모터를 연결하기 전에 멀티미터로 출력을 6V에 맞춥니다. 배터리가 방전돼 입력이 출력에 가까워지면 출력도 같이 내려가므로, 방전된 상태에서도 출력을 측정합니다.
- 엔코더·레벨시프터용 5V: 분리 전원 구조에는 12V→5V 벅 컨버터가 없어서 이 5V를 어디서 받을지 정해야 합니다. Nucleo의 5V 핀에서 받을 수 있는지, 허용 전류가 충분한지 확인합니다.
- 스톨 시험: FIT0450 정지전류(모터당 2.8A)는 TB6612FNG 채널 평균 정격(1.2A)을 넘으므로, 스톨 감지 후 PWM이 차단되는 동작을 시험 항목에 넣습니다.
- 배터리 보호회로: 내장 보호회로의 과전류 차단 값이 모터 4개 기동 전류보다 낮으면 주행 중 전원이 순간 차단될 수 있어서, 제품 사양을 확인하고 실제 주행으로 시험합니다.

**나중에 정할 것**

- 속도 대응 수치: 기준 최대 RPM은 무부하 160RPM이 아니라 부하 상태에서 실측해 정하고, 인식할 제한속도 값의 범위도 함께 정합니다.

## Simulink의 STM32·CAN 지원 범위

STM32 Microcontroller Blockset이 STM32F4xx 시리즈를 지원 대상에 넣고 있어 Nucleo-F446RE는 대상으로 보이지만, CAN 블록은 문서에 Nucleo F767ZI(Cortex-M7 기반 상위 보드) 전용으로 적혀 있어 F446RE에서 되는지 직접 확인해야 합니다.

| 항목 | 문서에서 확인한 내용 | 판단 |
| --- | --- | --- |
| 보드 | "아래 시리즈 기반의 모든 Nucleo 보드" 목록에 STM32F4xx 포함. F446RE는 이름으로 나오지 않음 | 확인 필요 |
| 필요 제품 | Simulink + Embedded Coder, STM32CubeMX로 페리페럴 설정 연동 | Embedded Coder 라이선스 확인 필요 |
| PWM | PWM Output 블록 존재 | 지원 |
| 엔코더 | 타이머 페이지에 Encoder 블록(R2022b부터) 존재 | 지원 |
| CAN | 기능 목록은 FDCAN, FAQ는 CAN으로 서로 다름. CAN Transmit/Receive 블록 레퍼런스는 "Nucleo F767ZI에서만 지원"으로 기재. F446RE는 bxCAN | 불확실, 실제 테스트 필요 |

공식 지원 보드 요건 페이지는 열어보지 못했습니다. MATLAB에서 Hardware Implementation에 NUCLEO-F446RE가 선택되는지, CAN Transmit/Receive 블록이 빌드되는지 맨 먼저 확인하는 것이 좋습니다. CAN 블록이 안 되면 STM32CubeMX로 CAN을 설정하고 HAL 코드를 C 함수 블록으로 연결하거나, 라즈베리파이 간 통신 방식을 바꾸는 방안을 검토해야 합니다.

**Sources**

- [STM32 Microcontroller Blockset — Hardware Support](https://www.mathworks.com/hardware-support/stm32.html)
- [Get Started with Embedded Coder Support Package for STM32](https://kr.mathworks.com/help/ecoder/stm32-get-started.html)
- [Timer Peripherals](https://au.mathworks.com/help/stm32b/timer-peripherals.html)
- [CAN Transmit](https://au.mathworks.com/help/rtw/nucleo/ref/cantransmit.html)
- [CAN Receive](https://au.mathworks.com/help/rtw/nucleo/ref/canreceive.html)
- [STM32 Microcontroller Blockset (sp\_NUCLEO)](https://fr.mathworks.com/sp_NUCLEO)
