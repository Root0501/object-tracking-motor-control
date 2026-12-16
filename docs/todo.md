# 할 일 목록

정리: 2026-12-14. 끝난 일은 `[x]`, 남은 일은 `[ ]`이다. 새로 생기면 알맞은 구역에 줄을 추가한다. 정리 전의 긴 목록(구매 후보, 진단 기록 포함)은 git 기록에 있다(`git show 85dc4f6:docs/todo.md`). 세션 상태는 [progress](progress.md), 시험 결과는 [test-summary](test-summary.md).

## 0. 고정 규칙

- CubeMX에 주변장치를 추가할 때: Driver Selector에서 그 타이머·UART를 `LL`로, Project Manager > Advanced Settings의 `Visibility (Static)`을 끄고, `Ctrl+S`(`GENERATE CODE`는 누르지 않음). CAN은 HAL 유지, TIM5는 HAL 시간 기준이라 엔코더에 쓰지 않는다. 근거: [설정 노트 3절](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)
- 모터 시험 때마다 **배터리 전압, 벅 출력, 모터 단자 전압**을 기록한다. 벅 출력이 6 V 아래로 처지거나 배터리가 약 7 V 아래면 중단하고 충전한다.
- 시험 모델을 확장할 때는 먼저 **다른 이름으로 저장**한다. 오류 화면은 **고치기 전에** 찍는다.
- 안내가 화면과 다르면 안내가 틀렸을 수 있다. 생성 코드, 마스크 속성, 레지스터로 확인한다.

## 1. 다음에 할 만한 것 (보드 없이 가능)

- [x] MISRA 코드 3곳 수정, PID 비교는 편차 기록(2026-12-14) → [misra-check](misra-check.md)
- [ ] 수정한 `otmc_top`을 올려 보드 시험 6개와 OLED 화면 확인
- [ ] 포트폴리오 `TODO` 보강: 03(`Step` 설정값, 확인 화면), 13·14(점퍼 사진, 레지스터 재확인), 16(모델 화면·설정·출력 캡처), 18(폰 앱 버전, 매크로 `Delay` 범위), OLED 실물 화면 사진(25)
- [ ] 시뮬레이션과 실측 응답을 같은 그래프에 겹치기(포트폴리오의 가장 강한 증거, 보드 로그는 이미 있음)

## 2. 근호 확인 필요

- [x] 모터 4개 단자의 0.1 µF 세라믹 납땜(2026-12-14 근호 확인)
- [x] 차체 충전 포트(XT30)와 충전 모듈 장착(2026-12-14 근호 확인)
- [ ] 첫 충전 때 팩 전압 8.4 V 이하와 발열을 봤는지(안 봤으면 다음 충전 때)
- [ ] GitHub 통합 저장소를 만들지(라즈베리파이를 쓸 수 없게 된 뒤에도 필요한지) → [CLAUDE.md](../CLAUDE.md)

## 3. 선택 (하면 좋지만 완료에는 필요 없음)

**제어 개선** (바꾸면 보드 재시험)
- [ ] 목표 0에서 듀티 4\~5 % 잔류(B18, B31): 목표 0이면 PWM을 끄고 PID 적분기를 초기화할지
- [ ] 한 바퀴 스톨 중 다른 바퀴가 목표의 2배까지 가속(평균 제어, B18)
- [ ] 폐루프 듀티가 24\~36 %로 흔들림: 속도 필터나 이득 조정
- [ ] 임시값 확정: 스톨(30 %, 5 RPM, 0.5 s), 복귀(2 s, 3회, 10 s, 0.5 s), BT 유지 1 s
- [ ] PWM 계단 시험으로 플랜트 K, τ, 데드존 측정 뒤 이득 재튜닝(지금 K = 1.6, τ = 0.2 s는 임시) → [모터-플랜트-모델](../study-notes/제어/모터-플랜트-모델.md)

**도구·코드 품질**
- [ ] Simulink Coverage로 상태·전이 커버리지, Simulink Test로 요구사항 연결(설치됨)
- [ ] 데이터 타입 명시와 `single` 통일, 상수를 데이터 사전 `Parameter`로 옮기기 → [codegen 3장](codegen-rtos-misra.md)
- [ ] C 코드 정적 분석 도구(Polyspace 사용 불가, cppcheck 없음), SIL·PIL 가능 범위
- [ ] `.ioc` 이름 `can_test` 정리, 긴 전이 라벨 정리

**측정·기록**
- [ ] 5 V 전류 합산(Nucleo 5 V 핀의 HC-05) 실측 → [CLAUDE.md 남은 확인 3](../CLAUDE.md)
- [ ] 회전당 카운트 재확인(사양 3840, 실측 약 3883): 10바퀴 + 영상 동시 기록
- [ ] 2S 셀 개별 전압, 방전 상태(7.6 V, 7.2 V)에서 벅 6 V 유지
- [ ] HC-05 `STATE`(PB1)로 연결 상태 읽기(지금은 0.3 s 무수신으로 판단)
- [ ] `nucleo-wiring-map` 그림의 PWM 핀(PA10, PA11, PA12) 갱신

## 4. 보류·제외

- 바닥 주행 시험이 필요한 것(2026-12-10 근호 결정): 발열, 좌편향 약 3 %, 고속에서 꺾임(D2), 부하 `RPM_MAX`, 바닥 감속, 4모터 전류와 배터리 보호회로 차단 값, RL·FR(일반 DC) 듀티 비율
- RTOS, 전용 조종 앱(2026-12-10)
- 라즈베리파이가 필요한 것(2026-12-10부터 사용 불가): `canCap` 재시험, Pi 쪽 bus-off 복구·오인식률 후속

## 5. 끝낸 것 (요약, 근거는 링크)

- [x] 요구사항 20개 실물(바퀴 띄움) 확인 → [requirements-traceability](requirements-traceability.md)
- [x] 문서: [요구사항 분석](requirements-analysis.md), [시스템 아키텍처](system-architecture.md), 스테이트플로우 그림([stateflow.svg](images/stateflow.svg), 2026-12-14)
- [x] 하드웨어: 전원 체인, TB6612 2개, 모터 4개, 엔코더 2개와 레벨시프터, HC-05, CAN, OLED, 9 V 단독 구동, `VM` 커패시터(2026-12-14 근호 확인)
- [x] 소프트웨어: `BtParser`, `CanParser`, 모드 차트, `TargetCalc`, PID, `StallDetect`, `RpmMeas`, OLED 표시, 워치독 → [portfolio](../portfolio/README.md)
- [x] 검증 자동화와 보드 회귀 → [verification-automation](verification-automation.md)
- [x] MISRA 설정 16개 적용과 코드 수정(12 통과 / 1 경고) → [misra-check](misra-check.md)
