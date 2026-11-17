# 할 일 목록

정리: 2026-11-17. 끝난 일은 `[x]`, 남은 일은 `[ ]`이다. 새로 생기면 알맞은 구역에 줄을 추가한다. 이전의 긴 버전은 git 기록에 있다(`git show d052675:docs/todo.md`). 단계별 순서와 완료 기준은 [roadmap](roadmap.md), 세션 상태는 [progress](progress.md).

## 0. 고정 규칙

- CubeMX에 주변장치를 추가할 때: Driver Selector에서 그 타이머·UART를 `LL`로, Project Manager > Advanced Settings의 `Visibility (Static)`을 끄고, `Ctrl+S`(`GENERATE CODE`는 누르지 않음). CAN은 HAL 유지, TIM5는 HAL 시간 기준이라 엔코더에 쓰지 않는다. 근거: [설정 노트 3절](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)
- 모터 시험 때마다 **배터리 전압, 벅 출력, 모터 단자 전압**을 기록한다. 벅 출력이 6 V 아래로 처지거나 배터리가 약 7 V 아래면 중단하고 충전한다.
- 시험 모델을 확장할 때는 먼저 **다른 이름으로 저장**한다. 오류 화면은 **고치기 전에** 찍는다.
- 안내가 화면과 다르면 안내가 틀렸을 수 있다. 생성 코드, 마스크 속성, 레지스터로 확인한다.

## 1. 지금 할 것 (단계 A: 모터 1개 구동)

> 하드웨어 제작 순서는 [hardware-build-plan](hardware-build-plan.md)(A1~A5).

- [ ] **A1 전원 체인 단독 제작과 시험**: 배터리 → 퓨즈 5 A → 스위치 → 벅(6 V). 부하 없이 6.0 V 확인, 전류 측정 지점(단자) 만들기
- [ ] **A2 TB6612 모듈 #1에 핀헤더 납땜**(핀이 안 붙어 있음), 인접 핀 단락 확인
- [ ] 휴대폰 거치대 도착(2026-11-17). 영상 RPM 검증에 쓴다(아래 4절)

- [ ] CubeMX에 TB6612 방향 GPIO 출력 4개(PB5, PB10, PA10, PA4)와 STBY(PB0) 추가 → [pin-assignment](pin-assignment.md)
- [ ] 벅 컨버터 출력을 멀티미터로 6 V 재확인(TB6612 `VM`에 연결하기 전)
- [ ] 새 시험 모델(예: `nucleo_motor_test`)에서 방향·STBY·듀티 계단(25, 50, 75 %)·두 엔코더 값을 UART로 확인. 모터는 **1개만**, 짧게, `STBY`를 Low로 시작
- [ ] 왼쪽·오른쪽 모터의 전진 레벨(`IN1`, `IN2`) 확인(거울 배치라 반대일 수 있음). B 채널 출력은 `BO2`, `BO1` 순서로 인쇄되어 있으니 이름을 보고 연결
- [ ] 이 시험의 CubeMX·Simulink 설정을 [설정 노트](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md) 2절에 이어 적고 포트폴리오 15로 정리

## 2. 설계 결정·값 확정 대기

- [ ] `RPM_MAX`: 무부하 160이 아니라 부하 상태 실측으로 확정 → [CLAUDE.md](../CLAUDE.md)
- [ ] 스톨 임계값 `DUTY_MIN`(30 %), `RPM_STALL`(5 RPM), `T_STALL`(0.5 s): 실물 기동 시험(모터 1개, 데드존과 기동 시간)으로 확정, 정상 출발이 오검출되는지도 본다
- [ ] 스톨 복귀 파라미터 `T_RETRY_WAIT`(2 s), `N_RETRY_MAX`(3), `T_OK_RESET`(10 s), `T_STABLE`(0.5 s) 확정(모두 제안값)
- [ ] BT 두절 유지 시간 `T_BT_HOLD`(1 s): 실제 BT 끊김 빈도와 길이를 로그로 본 뒤 조정
- [ ] 블루투스 명령 프레임과 체크섬 정의(속도 지령은 연속 값 0~120으로 확정). 폰 앱은 **최소 10 Hz(제안 20 Hz)로 계속 전송**(0.3 s 무수신으로 끊김 판단) → [drive-control-design](drive-control-design.md)
- [ ] `bt_cmd_zero` 임계값(`bt_cmd <= 1` 척도로 확정함): 실제 슬라이더 최소값과 잡음을 본 뒤 조정
- [ ] 수동 리셋 입력: Nucleo 사용자 버튼 B1 대 블루투스 명령, 리셋 버튼 바운스 측정
- [ ] 두절 중에 저장하는 "마지막 Vref"는 확정된 값만(drawio의 "n프레임 연속 인식 후 반영"과 같은 규칙)
- [ ] `.ioc` 이름이 `can_test`라 모터 프로젝트에 맞게 정리할지 결정
- [ ] 긴 전이 라벨 정리(선택): 줄 바꿈이나 이름 축약, 전이 모양 정리

## 3. 보드·하드웨어 확인

- [ ] HC-05용 USART6(PC6 TX, PC7 RX), STATE(PB1) CubeMX 추가와 폰 터미널 앱으로 시험
- [ ] OLED(SSD1306) I2C1(PB6/PB7) 추가와 표시 시험(결정함: 사용)
- [ ] **CAN 실제 버스:** SN65HVD230 배선(PB9 TX, PB8 RX, 3V3, GND, CANH/CANL), 종단 저항 위치(모듈에 있는지 실물과 회로도로 확인), CAN1 모드를 `Normal`로 복귀, 라즈베리파이(경돈)와 **500 kbps 일치** 확인, PB8 내부 풀업이 `Normal`에서도 문제없는지 → [포트폴리오 13](../portfolio/13-can-loopback.md)
- [ ] **모터 구성 확정(2026-11-17 근호 님 설명: FL·RR = FIT0450+엔코더, FR·RL = 일반 DC)**: CLAUDE.md는 "FIT0450 4개"로 적혀 있어 어긋남 → 사진(노란 TT 기어 모터, 양축, 모델명 인쇄 없음)으로는 모델을 특정할 수 없다. 같은 모양의 일반 제품 사양: 1:48, 3~6 V, 무부하 약 200 RPM @6 V(±10 %)·약 90 RPM @3 V, 무부하 전류 ≤200 mA @6 V, 정지 전류 판매처마다 약 1.0~1.5 A, 정지 토크 약 0.8 kg·cm @6 V → [Adafruit 3777](https://www.adafruit.com/products/3777) 등(우리 실측 228 RPM @5.9 V와 대체로 맞음, 이 모터의 실제 값은 아님). 직접 확인(2026-11-17 근호 님 결정): **기어비는 손으로 세지 않고**, 모터를 구동해 바퀴에 표시를 하고 영상으로 출력축 RPM을 잰다(`scripts/rpm_from_video.m`, 전압을 몇 단계로). 제어에는 기어비가 아니라 듀티 대 출력 RPM이 필요하므로 이것으로 충분하다. 추가로 멀티미터로 무부하 전류와 짧은 정지 전류(TB6612 채널 1.0 A 연속 정격 대비)를 재고 문서를 맞춘다. 같은 듀티에서 일반 DC가 약 1.6배 빠르므로(무부하 228 대 145 RPM) 4모터 시험 때 바퀴 간 끌림·발열·전류를 보고, 속도 루프(엔코더 FL, RR만 피드백)를 차체에서 다시 식별한다
- [ ] 엔코더 신호 레벨: 엔코더 출력의 실제 전압·출력 형태를 멀티미터로 실측(VCC 4.5 V 이상이면 5 V 논리일 가능성), 5 V로 구동하면 BSS138 레벨시프터 경유(확정 설계). PA6/PA7, PA0/PA1의 5 V 허용 여부는 데이터시트 Table 10으로 확인(PA6/PA7은 FT 확인함)
- [ ] 엔코더·레벨시프터·HC-05용 5 V 전류 합산(Nucleo 5 V 핀 허용 전류). 문서에 소비 전류가 없어 멀티미터 전류 모드로 실측 → [CLAUDE.md 남은 확인 3](../CLAUDE.md)
- [ ] FIT0450 엔코더 공식 사양(DFRobot 데이터시트) 확인: 판매처는 16펄스/회전(모터축)이라는데 실측은 모터축 1회전 32카운트(x4)
- [ ] **차체 치수 확인**: 스탠드오프 길이(약 3 cm)와 나사 규격(M3?)·개수, 두 판 사이에 들어갈 부품의 높이(모터+엔코더, 2S 배터리 홀더, TB6612, 벅, 커패시터, 커넥터)를 재서 [hardware-build-plan](hardware-build-plan.md) 단계 E 기준과 비교, 모자라면 더 긴 스탠드오프. 배치를 판 위에 연필로 표시하는 모형 맞춤. **(2026-11-17) 스탠드오프 1개 분실 → 40~50 mm로 새로 구매 예정**: 한 종류로 통일(30 mm와 섞지 않음), 6~8개, 나사 규격(M3?)은 기존 나사·판 구멍과 맞춰 확인, 사기 전에 가장 높은 부품 높이를 먼저 잰다. **(2026-11-17 사진으로 잼, 1층에서 가장 높은 2개)**: 모터(판 위에 올린 상태) 약 20 mm, **배터리 케이스 약 21 mm**(근호 님 정정: 처음 34 mm로 읽은 검은 상자는 배터리 케이스, 실제 21 mm). 21 + 굽힘 여유 10 + 약 5 = 약 36 mm라 **40 mm로 결정(여유 약 4 mm)**. 남은 확인: TB6612에 핀헤더와 점퍼선을 꽂은 높이, `VM` 커패시터를 세우면 높이, 벅의 가장 높은 부품
- [ ] **구매(2026-11-17): 스탠드오프 40 mm × 6~8개(근호 님이 40 mm면 충분하다고 판단), 미니 브레드보드 170홀(SYB-170형) × 2~3개**. 스탠드오프 후보(디바이스마트, 2026-11-17 확인): 황동 3파이는 **최대 30 mm**라 40 mm 없음 → ① [금속(니켈 느낌) 3파이 F-40mm, 상품 18881, 170원, "10개 단위" 표기](https://www.devicemart.co.kr/goods/view?no=18881) (암-암, 앞뒤 동일, 나사로 고정) ② 금속 M-40mm(상품 18885, 140원, 나사산 길이 미표기) ③ 황동 F-30 + M-10 겹쳐서 40 mm(2개 조립) ④ 알루미늄 M3×40 10개 세트 7,000원. 나사: 가구 조립용 볼트·너트 세트(35 mm, "약 3 mm", 너트 대변 6.9 mm)는 규격 불명이라 기존 황동에 안 맞았음. 디바이스마트 [PCB서포트용 나사 M3×5 니켈(10원, 100개 단위)](https://www.devicemart.co.kr/goods/search?search_text=PCB%EC%84%9C%ED%8F%AC%ED%8A%B8%EC%9A%A9+%EB%82%98%EC%82%AC)와 M3×10(10원, 10개 단위)만 검색됨, 아크릴 두께(약 3 mm?)를 재서 길이를 정하고 기존 황동의 나사 규격(M2.5 등)도 확인(TODO). 미니 브레드보드는 신호선 전용(모터 전류는 브레드보드 접점으로 흘리지 않고 납땜·단자대로 배선), 높이 약 9~10 mm, 뒷면 접착이나 M2 나사 고정 구멍 2개. 국내 쇼핑몰에서 "SYB-170" 또는 "미니 브레드보드 170홀"로 검색(치수는 판매처마다 44~48 × 33~35 mm로 달라 구매 전 확인)
- [ ] 9V 배터리로 Nucleo 구동: `VIN`과 점퍼 JP5 설정을 UM1724 전원 절로 확인한 뒤 연결(확인 전에는 연결하지 않음)
- [ ] 배터리 보호회로 과전류 차단 값 확인(라벨 `ZM186501P-2200`에는 없음, 판매처 사양 또는 실주행 시험) 대 모터 4개 기동 전류 → [CLAUDE.md 남은 확인 6](../CLAUDE.md)
- [ ] 벅 컨버터 입력 하한: 칩 입력 8~36 V(판매처 5~36 V), 완충 배터리 8.03~8.08 V에서 6 V 확인. 방전된 배터리(7.6 V, 7.2 V)에서 같은 시험을 반복하고 모터 전류(멀티미터 10 A 입력)로 배선 저항 계산
- [ ] 모터를 2개, 4개, 바닥 주행으로 늘릴 때마다 전압 처짐과 벅 발열 기록. 4모터 정지전류(약 11 A)는 5 A 퓨즈·벅 정격을 넘으므로 스톨 시험은 짧게

## 4. 엔코더·RPM 측정

- [ ] **`RpmMeas` 구현과 시험**: 두 엔코더 카운트 → `rpm_meas`(평균)와 스톨용 `rpm_min`, 순환 처리. 손으로 계산한 시험점으로 `scripts/check_rpm_meas.m` 작성 → [rpm-meas-design](rpm-meas-design.md)
- [ ] **회전당 카운트 재확인**: 사양 3840(결정, 모델 상수), 실측 평균 약 3883(+1.1 %). 바퀴에 기준선을 표시하고 정확히 10바퀴 양방향(두 엔코더), 모터를 고정한 상태에서 영상과 UART를 같은 구간에 동시 기록 → [포트폴리오 11](../portfolio/11-encoder-tim3-uart.md)
- [ ] 영상 RPM의 약 5 % 불확실성 해소(휴대폰 거치대 도착 2026-11-17, 바로 가능): 영상과 `read_encoder2_uart`를 동시에 기록해 비교, 일반 모터 재측정 → [영상으로-RPM-측정하는-법](../study-notes/STM32-하드웨어/영상으로-RPM-측정하는-법.md)
- [ ] 자석 간섭 시험: 한 모터의 엔코더만 연결해 고정하고 이웃 모터를 돌려 카운트가 안 변하는지 확인(최종 배치에서) → [포트폴리오 12](../portfolio/12-motor-layout-encoder-magnet-interference.md)
- [ ] 엔코더 노이즈가 속도 PID(P = 5)에 주는 영향 확인, 필요하면 `rpm_meas`에 저역통과 → [포트폴리오 02](../portfolio/02-pid-gain-tuning.md)

## 5. 실물 시험·튜닝 (단계 B)

- [ ] PWM 50 % 계단 시험으로 플랜트 K, τ, 데드존 측정, 이득 재튜닝(지금 K = 1.6, τ = 0.2 s는 임시) → [모터-플랜트-모델](../study-notes/제어/모터-플랜트-모델.md)
- [ ] 감속 시험: 자유 감속(coast-down)과 램프 추종, 바퀴를 띄운 상태와 바닥, 배터리 완충과 방전 가까움. TB6612의 제동(PWM Low 구간, 듀티 0 %)과 자유 회전(`IN1` = `IN2` = L) 두 방식으로 → [감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)
- [ ] 스톨 시험(감지 → PWM 차단 → 복귀 → 래치). 정지전류(약 2.8 A)가 TB6612 연속 정격(채널당 1.0 A)을 넘으므로 짧게 → [CLAUDE.md 남은 확인 5](../CLAUDE.md)
- [ ] 스톨 시 PWM 차단을 `STBY` = L로 할지 `IN` L/L로 할지 정하고 복귀 시간 측정(데이터시트에 대기 복귀 시간 없음)
- [ ] 로깅 펌웨어: RAM에 기록 후 한 번에 UART 전송(10 ms마다 목표, 듀티, RPM, 5 s × 100 Hz ≈ 3 KB) → [감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)
- [ ] 시뮬레이션과 실측 응답을 같은 그래프에 겹치기(포트폴리오의 가장 강한 증거)

## 6. 코드 생성·통합 (단계 D)

- [ ] 데이터 타입 명시(`init_done`, `bt_fault`, `reset_cmd`는 `boolean`, `target_rpm`은 `single`)와 `double` → `single` 통일 → [codegen 3장](codegen-rtos-misra.md)
- [ ] `TargetCalc`와 차트의 숫자·상수(120, 160, −60, +120, `T_RETRY_WAIT` 등)를 데이터 사전 `otmc.sldd`의 `Parameter`로 옮길지 결정
- [ ] 액션 언어(MATLAB / C) 중 어느 쪽이 생성 코드가 단순한지 비교
- [ ] 모델 설정: System target `ert.tlc`, 하드웨어 보드 `STM32F4xx Based`, 비유한수·연속 시간 끄기, MISRA C 목표
- [ ] 생성 코드에서 `PWM Output`이 0.01 s마다 갱신되는지 확인(숨은 `SampleTime` 0.1은 설정창에 없어 건드리지 않음) → [설정 노트 2-9](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)
- [ ] 태스크 구성과 RTOS 적용 방식 결정, 태스크 주기 지터와 `step()` 실행 시간 측정(GPIO, DWT)
- [ ] MISRA: Simulink Check(설치됨, 아직 안 돌림)로 모델링 표준 점검, C 코드 정적 분석 도구 확정(Polyspace는 사용 불가)
- [ ] SIL 시험 가능 범위, PIL 가능 여부

## 7. 팀·통합

- [ ] **경돈에게 질문 전달**(15개, ★ 11개): [teammate-can-interface 3장](teammate-can-interface.md). 경돈은 이미 CAN 0x100, 4바이트(속도 km/h, 확정 여부, alive, 상태), 10 Hz, 500 kbit/s로 정했고 `Vref`·`control_state`·별도 하트비트는 없다. 우리 `TargetCalc` 입력은 이 프레임에서 변환해 만든다(매핑은 [drive-control-design 7장 4번](drive-control-design.md))
- [x] **하트비트 재검토 결론 확정(2026-11-17 근호 님 승인)**: 별도 하트비트 메시지는 필요 없고, `hb_ok`를 "0x100을 최근 0.5 s 안에 새로 받았는가"로 다시 정의, 제어 동작은 그대로(두절 = 마지막 상한 유지), 수신 감시는 진단(OLED·로그)용 → [teammate-can-interface 2장](teammate-can-interface.md). 남은 일: 경돈에게 "우리는 하트비트를 요구하지 않는다, alive는 그대로 둬도 된다"고 제안
- [ ] CAN 수신 프레임 파서 설계: ID 0x100 필터, 4바이트 해석, 새 프레임 플래그(FIFO가 비면 출력이 갱신 안 되는 함정), 범위 검사(30/60/90/120), alive 건너뜀 카운트
- [ ] SN65HVD230 쪽: 경돈 HIL은 Pi 안 can0↔can1 연결이고 CAN 칩 종류와 종단 저항은 README에 없다. 실제 버스 시험 때 `Normal` 모드(ACK 필요, 경돈 SWR-35)와 양 끝 종단 저항 유무를 확인
- [ ] GitHub 통합 저장소 연결: SSH 키 설정, 모델 병합 설정, 통합 전 `resources/project/*.xml` 충돌 점검 → [CLAUDE.md](../CLAUDE.md)
- [ ] 라즈베리파이 + Nucleo 연동 시험: 표지판 인식 → 속도 상한 → 실주행

## 8. 문서·기록·시험 자동화

- [ ] 요구사항 분석(V모델 시험 항목 포함), 시스템 아키텍처 최종(drawio의 시스템 아키텍처 페이지에 BT·CAN 변경, 엔코더 2개, PWM 2채널 반영)
- [ ] Simulink Coverage로 상태·전이 커버리지, Simulink Test로 시험 항목을 요구사항에 연결(설치됨)
- [ ] 포트폴리오 03의 `TODO`: `Step` 설정값(`Step2`는 사진 28 있음), 기본 전이 빨간색 해소 확인 화면
- [ ] 포트폴리오 13, 14의 사진 `TODO`: 점퍼 연결 사진, 점퍼 후 레지스터(MSR `INAK`) 재확인
- [ ] 포트폴리오 13: RM0390의 CAN_ESR 절에서 `LEC` 코드표 대조, `nucleo_can_test`의 `Stop time` 10.0이 보드 실행에 영향 없는지 확인
- [ ] 안티와인드업 비교를 P = 5, I = 20으로 다시(01은 P = 1, I = 1 기준), 이득 격자 표를 SDI로 같은 기준으로 재측정 → [portfolio 02](../portfolio/02-pid-gain-tuning.md)
- [ ] `object-tracking-motor-control/` 폴더 삭제 여부 결정
- [x] 시스템 아키텍처 drawio 갱신(2026-11-17: 엔코더 2개, PWM 2채널, TB6612 좌우, USART6, I2C1, 구현 상태 박스). 스테이트플로우와 최종 점검은 남음

---

## 9. 완료 기록 (요약, 근거는 링크)

### 설계·결정
- [x] 주행 방식(폰 BT 전진 전용, Vref는 상한, CAN 두절 시 마지막 Vref 유지, BT 두절 시 서서히 정지, 자동 모드 제외, 표지판 인식 전엔 상한 없음, `T_HOLD_MAX` 불필요, BT 복구 조건) → [drive-control-design](drive-control-design.md)
- [x] 정지 기준 5 % 이하, `DECEL_RATE` 80 RPM/s(= 60 척도/s) → [포트폴리오 04](../portfolio/04-decel-rate-limiter.md)
- [x] BT 두절 2단계(`T_CMD_TIMEOUT` 0.3 s → `Hold` 1 s → `Decel` 2 s), `reset_cmd` 상승 에지, `bt_cmd_zero` 판정, BT 속도 지령 연속 값, 안드로이드(HC-05 유지)
- [x] 엔코더 2개(FL, RR 대각선), RPM 변환 회전당 3840, PWM 좌우 2채널, 같은 모듈 A·B 입력 묶기, OLED 사용 → [CLAUDE.md 확정 사항](../CLAUDE.md), [pin-assignment](pin-assignment.md)
- [x] 스테이트플로우 drawio 페이지를 새 결정에 맞게 수정(2026-11-03)

### 시뮬레이션 모델
- [x] `mode_chart` 스톨 경로, 재설계(상태 8개, 전이 14개), 시나리오 단언 `check_mode_chart` → [포트폴리오 03, 05](../portfolio/03-stateflow-mode-chart.md)
- [x] 감속 제한(`Rate Limiter`, 5 % 1.96 s, 1 RPM 2.43 s) → 포트폴리오 04
- [x] `TargetCalc`(17점 통과) → [포트폴리오 06](../portfolio/06-target-calc.md)
- [x] `otmc_ctrl` 통합(PWM 차단과 PID 초기화 포함, `Safe_Stop`의 `pwm_enable = 0` 포함), `StallDetect` → [포트폴리오 07, 08](../portfolio/07-otmc-ctrl-integration.md)
- [x] 차트 데이터형·솔버 설정(`retry_cnt` `uint8`, Fixed-step 0.01 s, 가변 크기·정수 오버플로 포화 끔), `Run`의 `target_rpm = 100` 교체는 `TargetCalc`로 대체됨
- [x] 시험 스크립트: `check_mode_chart`, `check_target_calc`, `check_otmc_ctrl`

### 보드 I/O
- [x] F446RE에서 PWM·Encoder·UART·CAN 블록 빌드·동작(`STM32F4xx Based` + `can_test.ioc`), 도구 설치(`stm32setup`, CubeMX, CubeProgrammer) → [포트폴리오 09](../portfolio/09-nucleo-f446re-bringup.md)
- [x] PWM TIM1 CH1(20 kHz, 25/50/75 % = 0.828/1.655/2.484 V) → [포트폴리오 10](../portfolio/10-pwm-output-tim1.md)
- [x] 엔코더 TIM3 방향 응답, UART 100 Hz 프레임, 실제 모터 엔코더(모터축 32카운트, 출력축 약 3883, 좌우 부호 반대) → [포트폴리오 11](../portfolio/11-encoder-tim3-uart.md)
- [x] CAN 루프백(겉보기 성공을 가려내고 레지스터로 원인 CANRX 확인, PB8 내부 풀업으로 해결) → [포트폴리오 13](../portfolio/13-can-loopback.md)
- [x] CubeMX에 TIM2 엔코더(PA0/PA1, 32비트)와 TIM1 CH2 PWM(PA9) 추가, 두 엔코더·두 PWM 시험(PWM 0.828 V/2.484 V/20.05 kHz, FL +11519, RR −11616) → [포트폴리오 14](../portfolio/14-dual-encoder-dual-pwm.md)

### 문서·확인
- [x] 핀 정리 UM1724 표로 확인, STM32F446 데이터시트와 RM0390 저장·확인, 핀 배정표(제안), TB6612FNG 데이터시트 확인(`scripts/pdf_to_png.ps1`) → [pin-assignment](pin-assignment.md)
- [x] 일반 DC 모터 무부하 약 228 RPM(5.9 V, 영상 분석), FIT0450 무부하는 UART 기준 약 145 RPM → [포트폴리오 12](../portfolio/12-motor-layout-encoder-magnet-interference.md)
- [x] 벅 컨버터 6 V 조정과 완충 후 확인, 일반 모터 무부하 구동 시 배터리 8.08 V, 벅 5.97 V, 모터 단자 5.92 V
- [x] USB 케이블, 9V 배터리와 스냅 커넥터 구입
