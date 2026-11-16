# 나중에 할 일 모음

작성: 2026-10-30. 여러 문서에 흩어져 있던 "나중에 할 것, 바꿀 것, 확인할 것"을 한곳에 모았다. 끝나면 `[x]`로 바꾸고, 새로 생기면 여기에 줄을 추가한다.

각 줄 끝의 링크는 근거가 적힌 문서다.

## 1. 지금 진행 중: mode_chart 스톨 경로

- [x] 입력 `stall`, `reset_cmd`, 변수 `retry_cnt`, 상수 4개 추가 (2026-10-30 확인)
- [x] `retry_cnt`의 Type을 `uint8`로 (2026-11-02 저장본에서 `uint8` 확인)
- [x] 차트 Update method를 Discrete, 샘플 시간 0.01로, 모델 솔버를 Fixed-step 0.01로 (2026-11-02 저장본 확인, 포트폴리오 03에 사진)
- [x] 입력 `fault`를 `comm_fault`로 이름 변경 (2026-11-02 완료. 모델의 `Step1` 같은 블록 이름은 그대로)
- [x] `Fault_Latched`, `Comm_Stop`(`Lost`/`Recovering`) 상태와 전이 만들기 → [codegen 4-1](codegen-rtos-misra.md). 2026-11-02 잘못 그린 전이 2개를 고쳐서 저장본의 전이 11개가 설계와 일치함을 확인
- [x] 수정 전 화면(`portfolio/images/24-…`)과 원인·해결을 포트폴리오 03 "문제와 해결"에 추가 (2026-11-02)
- [x] `stall` 펄스 1차 시험 (2026-11-02): 3번 복귀는 확인. 4번째 래치는 시험 입력(위상 지연 0, 리셋 1 s) 때문에 안 보임 → 포트폴리오 03에 기록
- [x] `stall` 펄스 2차 시험 (2026-11-02, 위상 지연 0, 리셋 13 s): 3번 복귀, 4번째(11.2 s)에 `Fault_Latched`, 13 s 리셋 후 복귀 확인. 포트폴리오 03에 사진 28~29
- [x] `stall` 펄스 3차 시험 (위상 지연 3, 리셋 13 s): 계획한 타이밍 그대로. 저장본(18:59)에 위상 지연 3, `Step2` 13, `Step1` 최종값 0 확인. 사진 30~31 (31은 `Pulse Generator` 설정 화면)
- [x] (대체됨, 2026-11-03) `comm_fault` 펄스로 `Run → Comm_Stop → Run` 시험: `Comm_Stop`이 `BT_Lost`(`Hold`/`Decel`)로 재설계되므로, 재설계 후 `bt_fault` 펄스 시험(Hold 중 복구, Decel 중 복구)으로 한다 ([drive-control-design](drive-control-design.md) 8장)
- [x] (2026-11-03 완료, 포트폴리오 03에 사진 32~33, 노트의 라벨 표도 갱신) 모델의 `Fault_Latched → Init` 라벨을 `[hasChangedTo(reset_cmd, 1) && ~stall]`로 바꾸고 시험: (a) 현재 설정(위상 지연 3, `Step2` 13 s)은 래치 11.4~13.0 s 그대로, (b) `Step2` 스텝 시간을 1로 하면 래치가 끝까지 유지됨. 적용 전후 사진을 포트폴리오 03에, 노트 [전이-라벨과-약어](../study-notes/Stateflow/전이-라벨과-약어.md)의 라벨 표도 같이 고칠 것
- [x] **차트 재설계 완료 (2026-11-03):** 저장본의 상태 8개, 전이 14개가 설계와 일치하고, `scripts/check_mode_chart.m`(시나리오 A~E 단언)가 통과함. 포트폴리오 05. 아래는 설계 기록 (단계별 안내 [mode_chart-재설계-단계별](../study-notes/Stateflow/mode_chart-재설계-단계별.md), 새 모델에서 시험 통과: `scripts/check_mode_chart_redesign.m`. 차트 입력은 `init_done`, `bt_fault`, `bt_cmd_zero`, `stall`, `reset_cmd`, 출력은 `stop_cmd`, `pwm_enable`. 설계 [drive-control-design](drive-control-design.md) 5장): `Run` → `Drive`, `Comm_Stop` → `BT_Lost`(입력 `comm_fault` → `bt_fault`, 진입 시 `stop_cmd = 1`로 감속 제한이 서서히 정지), `Safe_Stop`에 `pwm_enable = 0`. CAN 두절은 상태가 아니라 `vref_lat` 갱신 중단. (이전 안 "`Comm_Stop`에서 `target_rpm = 0` 삭제"는 이 결정으로 대체됨)
- [x] **목표 계산 블록 `TargetCalc` 완료 (2026-11-04, 직접 제작, `check_target_calc OK`, 포트폴리오 06)** (단계별 안내 [목표-계산-블록-단계별](../study-notes/제어/목표-계산-블록-단계별.md), 기준 구현으로 시험 통과: `scripts/check_target_calc.m`): 입력 `bt_cmd`, `vref`, `control_state`, `hb_ok`, `stop_cmd` → `target_rpm`. `models/target_calc.slx`에 만들고 스크립트로 확인
- [ ] `TargetCalc`의 숫자(120, 160, −60, +120, 30~120 범위)를 데이터 사전 매개변수로 옮길지 결정 (`DECEL_RATE`, `ACCEL_RATE`, `RPM_MAX`, `SPEED_MAX`)
- [x] `TargetCalc` + `mode_chart` + 속도 PID 합치기(`otmc_ctrl.slx`): `pwm_enable`로 PID 출력 PWM을 즉시 차단하고 PID 초기화. 근호 님이 직접 완성, `scripts/check_otmc_ctrl.m` 통과 (2026-11-05, [포트폴리오 07](../portfolio/07-otmc-ctrl-integration.md)). 합친 뒤에는 `otmc_ctrl`만 고치고 `mode_chart.slx`·`target_calc.slx`는 단위 시험용 스냅샷으로 둔다. 부품 분리나 코드 생성이 필요해지면 `Chart`를 모델 참조로 뺀다
- [x] **정지의 기준 확정 (2026-11-03): 속도 5% 이하.** `DECEL_RATE` = 80 RPM/s = 60 척도/s (직접 측정 1.96 s). 1 RPM 기준(약 107 RPM/s)은 쓰지 않음 → [포트폴리오 04](../portfolio/04-decel-rate-limiter.md)
- [x] 감속 제한(`Rate Limiter`) 구현 (2026-11-03, 직접 만든 `motor_pid`에서 SDI로 측정: 5% 1.96 s, 1 RPM 2.43 s, 포트폴리오 04. 실물 관성은 아직): `DECEL_RATE` = 120 척도/2 s = 60 척도/s (RPM_MAX 160이면 80 RPM/s). 가상 모터 복사본 시뮬레이션: 목표가 2.0 s에 0, 속도 5% 이하 1.96 s, 1 RPM 이하 2.43 s. "정지"의 기준(5% vs 1 RPM)을 정하고, 실물 관성은 coast-down과 램프 추종 시험으로 확정 → [감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)
- [x] `Rate Limiter` 1차 시도 (2026-11-03, 해결됨, 포트폴리오 04에 기록): 블록 기본값(Rising +1, Falling −1)이라 속도가 1 RPM/s로만 올라감 → 사진 `portfolio/images/34-…` (고치기 전 화면). 설정을 Rising 160, Falling −80, `Step` 최종값 160과 −160, 정지 시간 12로 바꿔 재시험하고, 결과를 포트폴리오 04 후보로 기록. **2차 (2026-11-03):** 설정(Rising 160, Falling −80, `Step` 160, `Step1` −160)은 사진 35로 확인, 상승은 1 s → 약 2.2 s에 160 도달로 정상. 정지 시간이 6 s라 감속이 중간에 잘림 → 12 s로 다시 돌려 SDI 커서로 5%, 1 RPM 이하 시각 측정
- [ ] 긴 전이 라벨 정리: 줄 바꿈 또는 이름 축약 (선택), 전이 모양 정리(상태 정렬, 연결점)
- [ ] `Safe_Stop`에서 `pwm_enable = 0` 출력과 PID 초기화 추가 검토 (목표 0은 PWM 차단이 아니다) → [entry 노트](../study-notes/Stateflow/entry-상태-액션.md)

## 2. 코드 생성 전에 반드시 바꿀 것

- [ ] 데이터 타입 명시: `init_done`, `comm_fault`(재설계 후 `bt_fault`), `stall`, `reset_cmd`는 `boolean`, `target_rpm`은 `single`
- [ ] `double` → `single` 통일: `motor_pid.slx`, 차트, 참조 모델 → [codegen 3장](codegen-rtos-misra.md)
- [ ] 상수 4개(`T_RETRY_WAIT` 등)를 데이터 사전 `otmc.sldd`의 `Parameter`로 이동할지 결정
- [ ] `Run`의 `target_rpm = 100`을 확정된 식 `Vref/120 × RPM_MAX`로 교체
- [ ] 액션 언어(MATLAB / C) 중 어느 쪽이 생성 코드가 단순한지 직접 비교
- [x] 차트 속성에서 "가변 크기 배열 지원"과 "정수 오버플로 시 포화" 끔 (2026-11-02 저장본 확인). `retry_cnt`는 최대 4까지만 올라가서 포화 없이도 안전. 생성 코드와 MISRA 점검 때 다시 평가
- [ ] **`PWM Output` 블록의 숨은 `SampleTime`(0.1) (2026-11-16)**: 설정창에는 항목이 없고 마스크 속성이 `Visible = off`, `Enabled = off`인 숨은 파라미터다. 건드리지 않는다. 다만 듀티가 0.01 s마다 갱신되는지는 제어 모델을 만든 뒤 생성 코드의 `*_step()`에서 확인한다(이전 PWM 시험의 생성 코드는 입력이 상수라 결론이 못 됨) → [설정 노트 2-9](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)
- [ ] 모델 설정: System target `ert.tlc`, 하드웨어 보드 `STM32F4xx Based`, 비유한수·연속 시간 끄기, MISRA C 목표
- [x] `motor_pid.slx`와 `mode_chart.slx`를 알고리즘 전용 `otmc_ctrl.slx`로 합치고 입출력을 루트 Inport/Outport로 정리 (2026-11-05)

## 3. 설계 결정 대기 ("나중에 정할 것")

- [ ] `RPM_MAX`: 무부하 160이 아니라 부하 상태 실측으로 확정 → [CLAUDE.md](../CLAUDE.md)
- [x] 자동/수동 모드 전환 방법, 수동 모드에서 인식 제한속도를 상한으로 쓸지 → 결정 (2026-11-03): 자동 모드는 이번 범위에서 제외, 제한속도는 상한으로 사용
- [ ] 블루투스 명령 형식, 명령 끊김 타임아웃(실제 통신 지연 측정 후). 속도 지령은 `RPM_MAX`와 무관한 고정 척도 0~120으로 보내고 **연속 값으로 확정(2026-11-05)**. 남은 것은 프레임·체크섬
- [x] `bt_cmd_zero` 판정: 연속 값이라 "정확히 0"이 아니라 `bt_cmd <= 1` 척도로 판정하기로 **확정 (2026-11-05, 근호 님 동의)**. 임계값 1은 `otmc_ctrl`의 `Compare To Constant` 하나만 고치면 바뀐다. 실제 슬라이더의 최소값과 잡음을 본 뒤 조정 → [drive-control-design](drive-control-design.md) 3장
- [ ] 스톨 복귀 파라미터 확정: `T_STALL`(0.5 s 가정), `T_RETRY_WAIT`(2 s), `N_RETRY_MAX`(3), `T_OK_RESET`(10 s), `T_STABLE`(0.5 s). 모두 제안값
- [x] 스톨 감지 블록(`otmc_ctrl` 안, 근호 님이 단계별로 만들 예정, 2026-11-06 동의): 루트 입력 `stall`을 없애고 `StallDetect`로 대체. 기준 구현으로 시험 통과(`scripts/check_otmc_ctrl.m`) → [스톨-감지-블록-단계별](../study-notes/제어/스톨-감지-블록-단계별.md) → 완료 2026-11-09, 시험 통과, [포트폴리오 08](../portfolio/08-stall-detect.md)
- [ ] 스톨 임계값 `DUTY_MIN`(30 %), `RPM_STALL`(5 RPM), `T_STALL`(0.5 s) 확정: **실물 기동 시험(모터 1개, 데드존과 기동 시간)으로 정한다**. 그 전 시뮬레이션은 임시값. 정상 출발이 오검출되는지도 같이 본다
- [x] **엔코더 사용 수 결정 (2026-11-16, 근호 님): FIT0450 4개 모두 쓰고 엔코더는 왼쪽 앞바퀴와 오른쪽 뒷바퀴 2개만 연결(A안, 대각선).** CLAUDE.md 확정 사항에 반영함. 남은 일은 아래 새 항목(`rpm_meas` 결합 설계, 핀 배정표). (근호 님 제안, 2026-11-15)(이전 기록): 엔코더 2개 + 일반 DC 모터 2개 안. 현재 `otmc_ctrl`은 `rpm_meas` 하나로 듀티 하나를 4모터에 주는 구조라 가능. 권고는 A안(같은 FIT0450 4개, 엔코더만 좌우 한 개씩 2개 연결). 일반 DC 모터를 섞는 B안은 같은 감속비·속도 규격을 구할 수 있는지 확인 필요, 엔코더 없는 바퀴는 스톨 감지와 속도 보정이 안 됨. 결정되면 CLAUDE.md(부품, 확정 사항), 핀 배정표, 레벨시프터 채널 수를 갱신
- [ ] **`rpm_meas` 결합 설계 (2026-11-16)**: 엔코더가 왼쪽 앞바퀴(전진 시 카운트 증가)와 오른쪽 뒷바퀴(전진 시 감소) 두 개라 부호가 반대다. 한쪽을 반전한 뒤 두 속도의 평균을 `rpm_meas`로 쓸지, 스톨 감지는 어느 값을 볼지(엔코더 없는 두 바퀴는 못 봄) 정한다. 핀 배정(TIM3 외에 두 번째 엔코더 타이머)과 레벨시프터 4채널도 같이. 근거: [포트폴리오 11](../portfolio/11-encoder-tim3-uart.md) 부호 실측 → **설계 초안(2026-11-16): [rpm-meas-design](rpm-meas-design.md)** (평균 + 스톨용 `min`, 분해능 1.5625 RPM/카운트). 시험은 아직
- [x] (결정됨 2026-11-16: 앞왼쪽 + 뒤오른쪽) 엔코더 2개를 쓰면 **대각선(예: 앞왼쪽 + 뒤오른쪽)** 배치가 유력(좌우와 앞뒤를 모두 한 개씩 확인, 마주 보는 자석 쌍마다 엔코더 하나). 배터리 쪽처럼 하중이 큰 바퀴를 고르면 슬립이 적다. 차체 앞뒤 정의와 배터리 위치 확인 후 결정
- [ ] **영상 RPM 정확도 검증 (2026-11-16)**: 모터를 고정하고 영상과 `read_encoder_uart`를 **동시에** 기록해 FIT0450의 영상 RPM과 UART RPM을 비교(지금은 약 5 % 차이, 원인 불명). 그다음 큰 표시, 노출 고정, 10초 이상으로 일반 모터를 재측정. 절차와 오차 원인은 [영상으로-RPM-측정하는-법](../study-notes/STM32-하드웨어/영상으로-RPM-측정하는-법.md). 분석은 표시 통과 시각의 위상 맞춤을 기본으로 개선 검토
- [ ] **FIT0450 회전당 카운트와 무부하 RPM (2026-11-16, 측정값이 충돌해 미확정)**: **출력축 직접 시험(뒤오른쪽 바퀴, 전진 방향 5바퀴) 두 번에서 순 카운트 −19431, −19402(0.15 % 일치) → 평균 3883/바퀴(= 32 × 121.3), 4096은 사실상 배제, 영상 RPM은 UART 기준보다 약 5 % 낮아 영상 분석에 불확실성**, 앞의 손 시험 −3864, −3919와 함께 **3840(120:1, 판매처 사양)에 가깝고** 영상 + UART의 4106(128:1)과 충돌. 3840이면 UART 카운트 속도에서 약 146 RPM, 영상은 137 RPM이라 영상 때 모터가 느렸거나 분석 오차 가능. **재확인:** 출력축을 기준선에 맞춰 10바퀴 양방향 시험, 모터를 고정한 상태에서 영상과 UART를 같은 구간에 동시 기록. **뒤오른쪽 모터는 전진 방향에서 카운트 감소, 앞왼쪽 모터는 전진 방향 5바퀴에서 +19415로 증가**(좌우 거울 배치로 부호가 반대, 같은 엔코더 배선 기준. 모델에서 한쪽 부호 반전 또는 A/B 교환을 정해야 함). 앞왼쪽의 회전당 3883은 뒤오른쪽과 0.1 % 안에서 일치. 모터축 원판 10바퀴는 전진 방향 −320, 반대 방향 +320으로 **모터축 1회전 32카운트가 양방향으로 확인됨**(2026-11-16). **모델의 RPM 변환 상수는 회전당 3840(32 × 120, 판매처 사양값)으로 결정(근호 님, 2026-11-16, CLAUDE.md 확정 사항에 반영).** 실측 평균 3883(+1.1 %)은 참고값이고, 재확인은 모터를 고정한 영상 + UART 동시 기록과 출력축 10바퀴 시험으로 한다. 이전 기록(아래의 4100/128 결론은 이 항목으로 대체됨):  벅 5.96 V, 모터 단자 5.94 V, 배터리 8.03 V에서 **약 137 RPM**(사양 160의 86 %), UART −9355 카운트/s → **회전당 약 4100카운트(±2 %)**, 추정했던 3840은 틀림. **모터축 1회전 32카운트는 실측으로 확인**(엔코더 원판 10바퀴 = +320, 영상·UART는 연달아 촬영) → 기어비 4106 ÷ 32 ≈ 128.3, 출력축 1회전 4096카운트 가능성이 높음(판매처 120:1과 다름). 일반 모터(228 RPM)는 FIT0450의 1.67배. **남은 것:** 출력축(바퀴)을 표시로 정확히 5바퀴 돌려 순 카운트가 약 20480인지 확인(기어비 128 직접 확인), 차량 전진 방향의 카운트 부호 기록, RPM 변환에 `counts_per_rev = 4096`을 쓸지 확정(모델 상수). (원래 항목) **(우선순위 1) FIT0450 무부하 RPM 실측과 회전당 카운트 확정**: 영상(RPM)과 UART 카운트를 **동시에** 기록해 회전당 카운트 = 카운트 속도 ÷ (RPM/60). `read_encoder_uart("COM4", 6, 3840)`이 카운트 속도와 RPM(3840 가정)을 출력. 모터 전류·배선 저항 측정은 그 뒤. 원래 항목(FIT0450 무부하 RPM 실측(같은 방법: 벅 6 V 직접 연결, 축에 점 표시, H.264 60 fps 영상, `scripts/rpm_from_video.m`)과 사양 160 RPM 비교. 일반 모터 228 RPM과의 비율로 듀티 보정 계수 결정. 영상에서 손으로 센 프레임 수와 교차 확인(점이 같은 모양으로 나타난 프레임 129와 272는 9회전 143프레임)
- [x] **일반 DC 모터 무부하 RPM 측정 완료 (2026-11-16): 5.9 V에서 약 228 RPM**(두 방법 228.5와 225.8, [포트폴리오 12](../portfolio/12-motor-layout-encoder-magnet-interference.md)). 처음 영상은 **HEVC(H.265)라 MATLAB이 열지 못함**(이 PC에 HEVC 디코더 없음). H.264로 변환하거나 H.264로 다시 촬영하면 `VideoReader`로 분석. 급하면 재생기에서 프레임 단위로 넘겨 N회전의 프레임 수를 세면 RPM = 60 × 60 × N ÷ 프레임 수. 벅 출력은 **무부하 6.0 V → 모터 구동 중 5.9 V**(−0.1 V), 이때 배터리 전압은 미기록(TODO). 영상 원본은 `work/rpm_tmp/spin.mp4`(git 제외)
- [ ] **갖고 있는 일반 DC 모터의 무부하 RPM 측정** (2026-11-15, 사진 `portfolio/images/89`: 노란 TT 기어 모터, 규격은 미확인, 통에 적힌 글자와 보유 개수 확인 필요; 대각선 배치면 좌우에 엔코더 모터와 일반 모터가 한 개씩 들어가 속도 차이로 휘는 효과가 상쇄됨): 바퀴나 축에 표시를 하고 6 V(벅 출력)로 구동하며 스마트폰 영상에서 프레임 수로 1회전 시간을 재거나 일정 시간 동안 회전 수를 센다. 같은 방법으로 FIT0450도 재서 160 RPM 사양과 비교하고, 엔코더를 연결해 카운트를 읽으면 회전당 카운트(3840 추정)도 확인됨. 규격이 다르면 모터별 듀티 보정 계수를 고려
- [ ] 수동 리셋 입력: Nucleo 사용자 버튼 B1 vs 블루투스 명령
- [x] 주행 방식 결정 (2026-11-03): 폰 BT로 전진 전용 속도 조절, Vref는 **속도 상한**(목표 = min(사용자 지령, 상한)), **CAN 두절 시 마지막 Vref가 상한으로 유지**, **BT 두절 시 서서히 감속 정지**. 정리는 [drive-control-design](drive-control-design.md). 참조 모델의 `HB_LOSS_POLICY = 0`과 같은 방향이며 `SAFE_CAP`은 "Vref를 받기 전의 상한"으로만 쓴다
- [x] `T_HOLD_MAX`(유지 시간 제한) 불필요: 마지막 Vref는 목표가 아니라 상한이라 무기한 유지해도 위험이 작다
- [x] 표지판이 없을 때의 상한 → 결정 (2026-11-03): Vref를 받기 전에는 상한 없음, **한 번 인식하면 전원이 꺼질 때까지 마지막 Vref 유지**(`control_state = 0`이어도, CAN이 끊겨도). 초기 상한은 `SPEED_MAX`(120), `SAFE_CAP`은 쓰지 않음
- [ ] 경돈에게 전달: `control_state`의 새 정의(0 = 아직 인식한 적 없음, 1 = Vref 유효, **1 → 0은 보내지 않음**, 와도 STM32는 마지막 Vref 유지). CAN 메시지 정의 맞추기 → [drive-control-design](drive-control-design.md) 7장
- [x] `docs/OTMC_architecture_stateflow.drawio` **스테이트플로우 페이지**를 새 결정에 맞게 수정 (2026-11-03, Claude): "(제한 해제)" 전이 삭제, `Drive` 묶음, `BT_Lost`(`Hold`/`Decel`), `Fault Latched`, 상한 규칙 메모 추가. 시스템 아키텍처 페이지는 그대로. 근호 님이 draw.io에서 확인해 배치는 괜찮음(2026-11-03). BT 화살표 라벨 겹침만 미세 조정함
- [x] BT 두절 2단계 잠정 확정 (2026-11-03): 감지 `T_CMD_TIMEOUT` = **0.3 s** → `Hold` 1 s → `Decel` 2 s. `T_BT_HOLD`(1 s)는 실제 BT 끊김 빈도와 길이를 로그로 본 뒤 조정 → [drive-control-design](drive-control-design.md) 3-1
- [ ] **폰 앱은 속도 지령을 주기적으로(최소 10 Hz, 제안 20 Hz) 계속 전송**: 0.3 s 무수신으로 끊김을 판단하기 때문. 값이 안 바뀌어도 보낸다. 명령 형식과 앱에 반영
- [x] 자동 모드(표지판 속도로 스스로 전진)는 이번 범위에서 제외 (2026-11-03)
- [x] BT 복구 조건 확정 (2026-11-03): `T_STABLE` 동안 안정 + 속도 지령이 0일 때만 재개
- [ ] 두절 중에 저장하는 "마지막 Vref"는 확정된 값만 (drawio의 "n프레임 연속 인식 후 반영"과 같은 규칙)
- [x] `reset_cmd`를 레벨(켜진 동안 참)로 둘지, 상승 에지(한 번 누름)로 처리할지 결정 → **A: 상승 에지로 결정 (2026-11-02)**. 레벨이면 입력이 1에 붙을 때 래치가 무력화됨 → [포트폴리오 03](../portfolio/03-stateflow-mode-chart.md) 스톨 시험 1차. 복사본에서 `[hasChangedTo(reset_cmd, 1) && ~stall]`로 바꿔 보니 입력이 1에 붙어도 래치 유지, 13 s 정상 리셋은 그대로 동작함. 설명은 [레벨-입력과-에지-입력](../study-notes/안전/레벨-입력과-에지-입력.md).

## 4. 확인해야 할 것

- [x] **F446RE에서 STM32 Blockset의 PWM, Encoder, CAN 블록이 빌드되는지** (`NUCLEO-F446RE`는 보드 목록에 없음, `STM32F4xx Based`는 있음) → [codegen 1장](codegen-rtos-misra.md), [CLAUDE.md 남은 확인 1](../CLAUDE.md) → 2026-11-10 진행: Nucleo 연결, Windows가 ST-Link(Debug, 대용량 저장소, 가상 COM4)로 인식, 커넥터 Mini-B 확인, LD1 빨강, LD3 빨강. STM32CubeProgrammer는 `C:/ST/STM32CubeProgrammer`에 설치됨. Nucleo 보드 목록에 F446RE 없음(`STM32F4xx Based`는 있음). **`stm32setup` 마법사 완료(2026-11-10)**: F4 계열 선택, GNU Tools for STM32·CMSIS 설치됨 확인, Armclang(유료, 선택)·STM32CubeCLT(선택)는 Skip, F4 펌웨어 V1.28.3은 `C:/Users/kimgeunho/STM32Cube/Repository`에 있음. STM32CubeMX는 `C:/Users/kimgeunho/AppData/Local/Programs/STM32CubeMX`. 다음: `STM32F4xx Based` 보드로 시험 모델 설정
- [x] 시험 모델 `nucleo_f446_test`에 `STM32F4xx Based` 설정, `cubemx/can_test/can_test.ioc` 연결 → Device `STM32F446R(C-E)Tx`, CPU 84 MHz, CAN1 500 kbps가 `.ioc`에서 읽혀 옴 (2026-11-10). Timers 그룹에는 PWM 주파수·핀 항목 없음(블록 쪽 설정으로 추정, 미확인). `STM32F4xx Based Boards` 라이브러리에 PWM Output, Encoder, CAN Read/Write, Digital Port Read/Write, UART/USART Read/Write, CAN Pack/Unpack 블록이 있음(PWM·Encoder·CAN 빌드는 미확인). **LED 깜빡임 모델 빌드·다운로드·LD2 동작 확인 완료 (2026-11-10, [포트폴리오 09](../portfolio/09-nucleo-f446re-bringup.md))**. 다음: PWM Output → Encoder → CAN Read/Write 순서로 빌드 확인
- [ ] PWM Output 블록은 `.ioc`에 설정된 타이머만 쓴다(2026-11-10 빌드 오류 `Timer module ... is not configured in STM32CubeMX`로 확인). `can_test.ioc`에 TIM1 CH1 PWM(PSC 0, ARR 4199 = 20 kHz, TIM1 클록 84 MHz)을 추가하는 중. 20 kHz는 시험용이며 최종 PWM 주파수는 모터 시험 뒤 결정. `.ioc` 이름이 `can_test`라 모터 프로젝트에 맞게 정리할지 나중에 결정
- [ ] CubeMX에서 주변장치를 추가할 때마다 Project Manager > Advanced Settings > Generated Function Calls의 `Visibility (static)`을 끈다(TIM1 추가 후 빌드 오류로 확인, 2026-11-10). 엔코더 타이머·USART6 추가 때도 적용
- [ ] 새 주변장치를 CubeMX에 추가할 때 Driver Selector에서 해당 타이머/UART를 `LL`로 맞춘다(TIM1이 HAL이라 빌드 오류, 2026-11-10). CAN은 HAL 유지. HAL 시간 기준 TIM5와 충돌하지 않게 인스턴스별로 바꾼다
- [ ] FIT0450 엔코더 사양 확인(2026-11-10 판매처 정보로 1차 확인, **DFRobot 공식 데이터시트는 미확인**): 엔코더 V2.0 커넥터 핀은 A, B, GND, VCC(사진 `portfolio/images/78`), 판매처 목록은 엔코더 동작 전압 4.5~7.5 V, 해상도 16 펄스/회전(모터축), 출력축 1회전 최대 1920(=16×120)이라고 함. 16이 채널당 펄스인지, x4로 세면 7680인지 공식 자료로 확인 → 샘플 0.01 s에서 카운트 1개가 몇 RPM인지 계산해 `RPM_STALL` 5 RPM과 속도 PID 흔들림에 미치는 영향 점검 ([노트](../study-notes/STM32-하드웨어/타이머-클록-주파수-계산.md) 5절)
- [ ] Encoder 블록 시험(`nucleo_encoder_test`): 빌드 성공, PWM을 A상, B상을 GND/3V3로 바꿔 LD2(`Dir`)가 꺼짐/켜짐으로 바뀌는 것 확인(2026-11-10, 사진 `portfolio/images/80`) → TIM3이 A·B를 읽음. 남은 것: (1) 카운트 값 크기 확인용 출력 방법 결정(PWM 듀티+멀티미터 또는 UART/Monitor & Tune), (2) 실제 모터 엔코더(A/B 90° 어긋남)로 한 방향 카운트 확인, (3) 확인되면 포트폴리오 11 작성. 점퍼 시험에서 B 고정은 ±1로 흔들릴 뿐 한 방향 계속 카운트가 아님(처음 안내 오류, 노트에 정정)
- [x] UART 전송 시험(`nucleo_encoder_uart_test`): USART2로 6바이트 프레임 100 Hz 수신 확인(2026-11-10, 3초에 1800바이트·300프레임, 카운트 65535, 방향 1 — 점퍼 시험 B=3V3와 일치). `Dir` boolean → uint8 변환 오류를 거침. 남은 것: B=GND에서 카운트 1·방향 0 확인(예측), 실제 모터 엔코더를 손으로 돌려 한 방향 카운트와 **출력축 1회전당 카운트 실측**
- [ ] 실제 모터 엔코더 시험 **1차 결과 (2026-11-15, 3.3 V 구동)**: 신호가 들어오고 방향이 구분됨(한쪽 방향 순 −32, 반대 방향 순 +31, 방향 비트도 그에 따라 바뀜), 정지 시 카운트 일정(65504). 처음 −32/+31은 엔코더(모터 뒤쪽) 축을 돌린 값. **바퀴 쪽을 돌린 2차 시험(2026-11-15)에서 −3864, −3919 → 출력축 1회전 약 3840카운트로 추정(= 모터축 32 × 120, x4 모드)**, 돌린 바퀴 수는 기록 없음. 바퀴에 표시를 하고 5바퀴로 재측정해 확정, 차량 전진 방향이 증가인지 감소인지 기록(필요하면 A/B 교환 또는 부호 반전). 케이블 색: A 초록, B 파랑, GND 검정, VCC 빨강. 원래 항목(근호 님이 2026-11-10에 나중에 하자고 함, 케이블 있음): A→D12, B→D11, GND, VCC→3V3, 손으로 모터 축을 돌리며 `read_encoder_uart("COM4", 3)` → 카운트 증감과 출력축 1바퀴당 카운트 실측 ([docs/progress.md](progress.md) 다음 시작 순서 4번). 3.3 V에서 안 되면 5 V + 레벨시프터. 그 뒤 포트폴리오 11에 결과 추가
- [ ] **모터 배치와 엔코더 자석 간섭** (2026-11-15, 사진 `portfolio/images/88`): 마주 보는 두 모터의 엔코더 자석 원판 간격이 약 1 cm라 자기력으로 한쪽을 돌리면 다른 쪽이 같이 돈다(간격을 몇 mm만 늘려도 멈춤). 간격 늘리기(플라스틱·알루미늄 스페이서, 자석·홀센서 근처에 철 볼트 금지)나 엇갈리게 배치로 해결하고, **간섭 시험**: 한 모터의 엔코더만 연결해 그 모터를 고정하고 이웃 모터를 돌려 `read_encoder_uart("COM4", 10)`의 카운트가 안 변하는지 확인(최종 간격에서). 거울 배치라 좌우 엔코더의 전진 방향 카운트 부호가 반대일 것 → A/B 교환 또는 소프트웨어 부호 반전을 핀 배정·모델에서 정함
- [ ] 엔코더 신호 레벨 확인 (**데이터시트로 PA6/PA7은 FT, 입력 −0.3~5.5 V 허용 확인, 2026-11-15**. 남은 것은 엔코더 출력의 실제 전압·출력 형태 멀티미터 실측과 레벨시프터 생략 여부 결정): VCC가 4.5 V 이상이면 출력이 5 V 논리일 가능성이 큼. 확정 설계는 BSS138 레벨시프터. PA6/PA7(TIM3)이 5 V 허용(FT) 핀인지 STM32F446 데이터시트로 확인하고, 레벨시프터 생략 가능 여부는 제안으로만 검토. 모터 연결 전 멀티미터로 A/B High 전압 측정
- [ ] PWM 시험(`nucleo_pwm_test`): 빌드·다운로드 성공(2026-11-10, TIM1 CH1 = PA8, PSC 0, ARR 4199, Constant 50). **Constant 50에서 PA8 DC 1.655 V 측정(멀티미터 ZOYI ZT102, 예상 1.65 V, 사진 `portfolio/images/64`)**. **Hz/% 모드로 주파수 20.02 kHz, 듀티 50.0 % 측정(사진 `portfolio/images/65`, `66`)**. **Constant 25에서 DC 0.828 V, 듀티 25.0 %, Constant 75에서 2.484 V, 75.0 % 측정**. PWM Output 블록 확인 완료(무부하) → [포트폴리오 10](../portfolio/10-pwm-output-tim1.md). 다음: Encoder 블록 → CAN Read/Write 블록 TIM1은 MOE(출력 허용)가 켜져야 핀에 파형이 나오므로 0 V 고정이면 MOE를 의심
- [x] [nucleo-f446re-pinout.md](nucleo-f446re-pinout.md)의 핀 대응을 ST UM1724 Rev 17 표(Table 19, 29, 10)로 확인(2026-11-15, `datasheets/UM1724_STM32_Nucleo-64_user_manual_MB1136.pdf`)
- [x] **STM32F446xC/E 데이터시트** 저장·확인 완료(2026-11-15, `datasheets/STM32F446xCxE_datasheet.pdf`, DS10693 Rev 11, 값은 노트 5절). RM0390 Rev 9 저장 완료(2026-11-16, 16.3 MB, 엔코더 모드 표 Table 107 476쪽, bxCAN 시험 모드 30.5절 1023쪽 등 확인 가능). (원래 항목) 핀별 5 V 허용 FT 여부, 대체 기능 AF 표를 읽어 [데이터시트-읽는-법](../study-notes/STM32-하드웨어/데이터시트-읽는-법.md) 5절의 질문에 답을 채우기. 레퍼런스 매뉴얼 RM0390도 필요(엔코더 모드, 고급 타이머 MOE). 터미널이 인터넷이 막혀 있어 브라우저 저장 창으로 받는다. 보드 뒷면에서 솔더 브리지 SB13/SB14/SB62/SB63, SB46/SB52 상태 확인, Morpho 홀수/짝수 열 위치는 UM1724 그림으로 확인
- [x] 핀 배치: TIM1 CH2/CH3(PA9/PA10)는 USART1 기본 핀과 겹침 → 블루투스는 USART6 사용 검토
- [x] CubeMX에 TIM2 엔코더(PA0/PA1, 32비트)와 TIM1 CH2 PWM(PA9) 추가, 화면과 `.ioc`로 확인(2026-11-16, [설정 노트 2-8](../study-notes/STM32-하드웨어/CubeMX와-Simulink-설정-정리.md)). 다음: 두 엔코더와 PWM 두 채널을 한 모델에서 빌드·시험하고(`nucleo_dual_test`), `Count`의 데이터형 확인
- [x] 두 엔코더·두 PWM 시험 (2026-11-16, **완료: PWM 두 채널, 빌드, FL(TIM3) +11519와 RR(TIM2) −11616(20초, 전진 약 3바퀴씩) 동시 확인**, [포트폴리오 14](../portfolio/14-dual-encoder-dual-pwm.md)): TIM2 `Encoder` 블록의 `Count` 데이터형(32비트라 `uint32` 예상, 미확인), `PWM Output` 채널 2 동작, FL(TIM3)과 RR(TIM2)을 손으로 돌려 부호 확인(FL 증가, RR 감소 예상), PA8/PA9 듀티를 멀티미터로 확인 → [rpm-meas-design](rpm-meas-design.md) 5절
- [x] 핀 배치를 정할 때 `can_test.ioc`의 HAL 시간 기준 TIM5와 엔코더용 타이머(TIM2/3/4/5)가 겹치는지 확인, PWM 타이머와 엔코더 핀 충돌(PA0/PA1, PB3 SWO) 점검
- [x] `models/experiments/can_test.slx`는 **Simulink 블록**(`CAN Read`, `CAN Write`, CAN1, 식별자 100 입력, 데이터 8바이트)을 쓴다. **2026-10-27에 `STM32F4xx Based`로 F446RE용 빌드에 성공**한 흔적이 있다(`work/legacy/can_test.elf`, `-DSTM32F446xx`, `STM32F446RETX_FLASH.ld`, `stm32f4xx_hal_can.c`, `stm_can_hal.c`). 확인 시각 2026-11-16
- [x] **CAN 빌드 재확인과 루프백 시험 (2026-11-16, CubeMX `CAN1.Mode=CAN_MODE_LOOPBACK` 저장 확인함, 다음은 모델 구성과 UART 확인)**: (1) 현재 `.ioc`(TIM1, TIM3 추가, LL, static 끄기 이후)로 `can_test` 복사본을 `Build`만 해서 여전히 빌드되는지 확인 → **완료: 성공(2026-11-16, `nucleo_can_test.bin` 10,320 B, 사진 `portfolio/images/92`)**, (2) CubeMX에서 CAN1 모드를 `Loopback`으로 두면 트랜시버와 다른 노드 없이 보드 안에서 송수신을 확인할 수 있는지 시험(수신값을 UART로 확인). 루프백 모드의 **존재**는 ST HAL 헤더로 확인됨(`CAN_MODE_LOOPBACK` = `CAN_BTR_LBKM`, 비트 30, "Loop Back Mode (Debug)", `CAN_MODE_SILENT_LOOPBACK`도 있음). **동작 설명은 RM0390 Rev 9 30.5절(1023~1024쪽)로 확인됨**(2026-11-16, `datasheets/RM0390_STM32F446_reference_manual.pdf`): 자기가 보낸 메시지를 수신으로 취급해 수신 필터를 통과하면 수신 메일박스에 저장, ACK 오류 무시, CANRX 핀 값 무시, CANTX에서 관찰 가능, Silent와 합친 모드는 CANTX를 열성으로 유지 → [bxCAN-루프백-모드](../study-notes/STM32-하드웨어/bxCAN-루프백-모드.md). 실제 버스 시험은 SN65HVD230과 라즈베리파이 쪽(경돈) 연결 후
- [x] **CAN 루프백 시험: 1차는 겉보기 성공, 2차(상태 출력 추가)는 CAN 코어가 초기화 모드를 못 벗어나 송신·수신 모두 안 됨(레지스터 INAK=1, 메일박스는 비어 있음) (2026-11-16)** — 레지스터 읽기 완료(BTR LBKM=1, MSR INAK=1, TSR 모두 빔). 다음은 PB8(D15)을 3V3에 연결하고 리셋해 INAK가 풀리고 수신이 되는지 확인(가설: CANRX 동기 대기), [CAN-루프백-UART-값-읽는-법](../study-notes/STM32-하드웨어/CAN-루프백-UART-값-읽는-법.md) 6절. 1차 상세: 첫 바이트가 1씩 늘고 길이 11, 식별자 14가 나왔으나, 생성 코드(`work/codegen/nucleo_can_test_ert_rtw/nucleo_can_test.c`)와 `stm_can_hal.c`를 보면 `MW_CAN_ReceiveMessage`는 FIFO가 비면 값을 쓰지 않고 1을 반환하고 모델은 반환값을 버린다. 데이터는 송신 버퍼와 같은 변수를 재사용한 이전 값, 식별자 14는 UART 전송 길이(14바이트)가 남은 값이다. 상태 출력(`Output status`)과 FIFO 수준을 프레임에 추가해 수신 여부를 직접 확인한다 → 원인이 정해지면 포트폴리오 13 (1차 화면 `images/4-7`은 세션 이미지 폴더)
- [ ] **CAN 루프백 후속 (2026-11-16)**: (1) [x] PB8 내부 풀업을 CubeMX에 적용하고 같은 결과 확인(점퍼를 뺀 상태임을 근호 님이 확인). (2) [x] `nucleo_can_test.slx` 저장본이 24바이트·상태 출력 구성인 것을 확인, `Stop time` 10.0이 보드 실행에 영향 없는지는 아직. (3) 점퍼 연결 사진, CubeMX PB8 Pull-up 화면, 점퍼 후 레지스터(MSR INAK) 재확인은 없음, 포트폴리오 13에 TODO. (4) RM0390의 CAN_ESR 절에서 LEC 코드표 대조. (5) 실제 버스 시험은 SN65HVD230 연결 후 CAN1 모드를 `Normal`로 되돌리고 라즈베리파이(경돈)와 500 kbps 일치 확인 → [포트폴리오 13](../portfolio/13-can-loopback.md)
- [ ] C 코드 자체를 분석하는 MISRA 도구 확정 (Polyspace는 쓸 수 없음. 외부 정적 분석 검토)
- [ ] Simulink Check로 MISRA C:2012 모델링 표준 점검 실행해 보기 (설치됨, 아직 안 돌림)
- [ ] SIL 시험 가능 범위, PIL 가능 여부
- [x] 벅 컨버터 출력 6V 조정 (2026-11-05 근호 님이 입력 약 7.7V에서 6V로 맞춤. 입력 8.4V, 7.4V 부근과 모터 부하 상태 측정은 아직) → [CLAUDE.md 남은 확인 2](../CLAUDE.md)
- [x] 휴대폰 OS: **안드로이드**로 확정(2026-11-05) → HC-05 유지 ([CLAUDE.md 남은 확인 4](../CLAUDE.md))
- [ ] 엔코더·레벨시프터·HC-05용 5V 전류 합산 → [CLAUDE.md 남은 확인 3](../CLAUDE.md). **`datasheets/`의 FIT0450, HC-05 문서에 소비 전류가 없다(2026-11-05 확인).** 멀티미터 전류 모드로 실측하거나 판매처 값을 찾는다. FIT0450 문서에는 엔코더 출력 레벨·오픈컬렉터 여부도 없으니 레벨시프터 연결 전에 실측
- [ ] **부하 시 전압 처짐 기록 (2026-11-16)**: 일반 모터 1개 무부하 구동 시 **벅 출력 5.97 V, 모터 단자 5.92 V, 배터리 8.08 V**(무부하 설정 6.0 V 대비 처짐 0.08 V: 벅 0.03 V, 벅 출력에서 모터까지의 배선·접촉 0.05 V). 이 조건에선 문제 없음. 8.08 V는 벅 칩 입력 하한(8 V)에 가까워 **방전된 배터리(7.6 V, 7.2 V)에서 같은 시험을 반복**하고, 모터 전류를 멀티미터 **10 A 입력**으로 재서 배선 저항(= 0.05 V ÷ 전류)을 구한다. 아래는 나머지 계획: 구동 중 **배터리 전압**, **벅 출력 단자와 모터 단자의 전압**(처짐이 벅인지 배선인지)을 같이 재고, 모터 2개, 4개, 바닥 주행으로 늘릴 때마다 같은 세 값과 벅 발열을 기록. 모터 4개 동시 정지전류(약 11 A)는 5 A 퓨즈·벅 정격을 넘으므로 스톨 시험은 이 전압 기록과 함께 짧게 시행
- [ ] 벅 컨버터 입력 하한 확인: `datasheets/XL4015...` 칩 입력 동작 전압은 **8~36 V**(판매처 표기 5~36 V)라, 입력 7.7 V에서 6 V를 맞춘 지금은 칩 사양 아래다. 방전까지 기다리는 시험은 생략하고, **모터를 연결한 시험 때마다 배터리 전압과 벅 출력을 같이 재서 기록**한다. 출력이 6 V 아래로 처지거나 입력이 약 7 V 아래면 시험을 멈추고 충전한다. 완충(8.4 V) 측정: **2026-11-09 완충 후 멀티미터로 벅 출력 6 V 확인했다고 근호 님이 알려 줌. 실제 전압값(배터리, 벅 출력)은 TODO, 알려 주면 기록**
- [x] 핀 배정표 만드는 방법 안내 (근호 님이 "나중에 알려 달라"고 함, 2026-11-05). Nucleo ↔ TB6612FNG 2개, 엔코더(레벨시프터), HC-05(USART1/6), SN65HVD230(CAN) → **제안 작성(2026-11-16): [pin-assignment](pin-assignment.md)**, 6절의 결정 3개(PWM 2채널 vs 4채널, A·B 입력 묶기, OLED 사용)를 근호 님이 정하면 확정
- [x] **TB6612FNG 데이터시트 확인 (2026-11-16)**: 진리표(`IN1`/`IN2`, 정회전·역회전·제동·정지), 로직 전원 범위(`VCC`를 3V3로 써도 되는지), PWM 최대 주파수. `datasheets/TB6612FNG.pdf`는 표가 이미지 페이지라 텍스트로 안 읽히고 이 PC에 `pdftoppm`이 없어 Read로 렌더링도 안 됨. 해결: 근호 님이 해당 페이지(3~4쪽)를 캡처해 보여 주거나 poppler 설치 → [pin-assignment](pin-assignment.md) 4절 → **완료(2026-11-16): `scripts/pdf_to_png.ps1`로 쪽을 PNG로 만들어 읽음. 진리표, Vcc 2.7~5.5 V, PWM 최대 100 kHz, 채널당 연속 1.0 A 확인**, [pin-assignment](pin-assignment.md) 4절
- [ ] 경돈 전달용 한 장 정리 (2026-11-05 "나중에 정리해 달라"): `control_state` 새 정의, BT 속도 지령은 연속 값 0~120, 폰 앱 10 Hz 이상 주기 전송, CAN 메시지 정의
- [x] **Nucleo를 PC에 연결할 USB 케이블 구입** (USB-A to Mini-B 데이터 케이블, 충전 전용 불가. 보드의 커넥터 모양을 실물로 확인). 없어서 Nucleo 빌드 확인(남은 확인 1)을 아직 못 한다 → 2026-11-09 케이블 도착. 다음은 Nucleo 연결과 블록 빌드 확인(근호 님이 직접, 절차는 안내 예정)
- [x] **9V 배터리와 스냅 커넥터 구입** → 2026-11-16 구입함(근호 님). 책상 시험은 USB 전원으로 대체 가능
- [ ] 9V 배터리로 Nucleo 구동: 연결 핀(VIN 등)과 전원 점퍼(JP5) 설정을 UM1724 전원 절로 확인한 뒤 안내(확인 전에는 연결하지 않는다), 전압 측정 후 연결 (2026-11-16)
- [ ] 배터리 보호회로 과전류 차단 값 vs 모터 4개 기동 전류 (2026-11-05 라벨 확인: `ZM186501P-2200` 보호회로 포함 18650 2200 mAh, 전지설계형식 `1ICR19/66`, 라벨에 차단 전류는 없음. `ICR`은 코발트계 표기라 고율 방전용이 아닐 가능성이 있다(추론). 판매처 사양 확인 또는 실주행 시험) → [CLAUDE.md 남은 확인 6](../CLAUDE.md)

## 5. 실물이 온 뒤

- [ ] PWM 50% 계단 시험으로 플랜트 K, τ, 데드존 측정, 이득 재튜닝 (지금 K=1.6, τ=0.2 s는 임시) → [모터 플랜트 노트](../study-notes/제어/모터-플랜트-모델.md)
- [ ] 엔코더 노이즈에서 P=5의 영향 확인 → [portfolio 02](../portfolio/02-pid-gain-tuning.md)
- [ ] 스톨 시험(감지 → PWM 차단 → 복귀 → 래치), 정지전류가 TB6612FNG 평균 정격을 넘으므로 → [CLAUDE.md 남은 확인 5](../CLAUDE.md)
- [ ] 리셋 버튼의 바운스와 잡음 측정 → 순간 잡음 한 번의 리셋을 막으려면 "에지 + 0.5 s 이상 누르기"(방법 B)가 필요한지 결정 → [레벨-입력과-에지-입력](../study-notes/안전/레벨-입력과-에지-입력.md)
- [ ] 로깅 펌웨어 (**RAM에 기록 후 한 번에 전송으로 결정, 2026-11-03**): 시험 중 10 ms마다 `목표, 듀티, RPM`을 배열에 저장하고(5 s × 100 Hz ≈ 3 KB), 끝난 뒤 UART(ST-LINK 가상 COM, USART2, 115200)로 한 번에 전송. 추가 장비는 필요 없음 → [감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)
- [ ] 감속 시험: 자유 감속(coast-down)과 램프 추종, 바퀴를 띄운 상태와 바닥, 배터리 완충과 방전 가까움. TB6612FNG의 제동(브레이크)과 자유 회전(출력 차단) 두 방식으로 → [감속-제한과-관성-측정](../study-notes/제어/감속-제한과-관성-측정.md)
- [ ] 태스크 주기 지터와 `step()` 실행 시간 측정 (GPIO, DWT)
- [ ] 시뮬레이션과 실측 응답을 같은 그래프에 겹치기 (포트폴리오 가장 강한 증거)

## 6. 기록과 정리

- [ ] 포트폴리오 03의 `TODO`: `Step` 설정값(`Step2`는 사진 28 있음), 기본 전이 빨간색 해소 확인 화면. 커밋 해시는 2026-11-03에 기록함
- [ ] 안티와인드업 비교를 P=5, I=20으로 다시 (01은 P=1, I=1 기준), 역계산 Kb 변경 비교
- [ ] 이득 격자 표를 SDI로 같은 기준으로 재측정 → [portfolio 02](../portfolio/02-pid-gain-tuning.md)
- [ ] `object-tracking-motor-control/` 폴더 삭제 여부 결정
- [ ] GitHub 통합 저장소 연결 시 SSH 키 설정, 모델 병합 설정 → [CLAUDE.md](../CLAUDE.md)
- [ ] `resources/project/*.xml`이 팀 병합에서 충돌하기 쉬우니 통합 전 점검

## 7. 시험 자동화 (V모델)

- [x] `mode_chart` 시나리오 단언 스크립트: 근호 님 `mode_chart.slx` 대상 `scripts/check_mode_chart.m`(시나리오 A~E, 그림은 `work/mode_chart_scenarios/`), 같은 설계를 새 모델에 만들어 시험하는 `scripts/check_mode_chart_redesign.m` (2026-11-03). 목표 계산 블록을 연결하면 시나리오를 늘린다
- [ ] Simulink Coverage로 상태, 전이 커버리지 확인 (설치됨)
- [ ] Simulink Test로 시험 항목을 요구사항에 연결 (설치됨)
