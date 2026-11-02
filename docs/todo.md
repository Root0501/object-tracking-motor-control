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
- [ ] `Pulse Generator`로 `comm_fault`를 한 번만 켜서 `Run → Comm_Stop → Run` 복귀 확인 (복사본에서는 16 s에 켜 17.5 s에 복귀 확인)
- [ ] 모델의 `Fault_Latched → Init` 라벨을 `[hasChangedTo(reset_cmd, 1) && ~stall]`로 바꾸고 시험: (a) 현재 설정(위상 지연 3, `Step2` 13 s)은 래치 11.4~13.0 s 그대로, (b) `Step2` 스텝 시간을 1로 하면 래치가 끝까지 유지됨. 적용 전후 사진을 포트폴리오 03에, 노트 [전이-라벨과-약어](../study-notes/Stateflow/전이-라벨과-약어.md)의 라벨 표도 같이 고칠 것
- [ ] 긴 전이 라벨 정리: 줄 바꿈 또는 이름 축약 (선택), 전이 모양 정리(상태 정렬, 연결점)
- [ ] `Safe_Stop`에서 `pwm_enable = 0` 출력과 PID 초기화 추가 검토 (목표 0은 PWM 차단이 아니다) → [entry 노트](../study-notes/Stateflow/entry-상태-액션.md)

## 2. 코드 생성 전에 반드시 바꿀 것

- [ ] 데이터 타입 명시: `init_done`, `fault`, `stall`, `reset_cmd`는 `boolean`, `target_rpm`은 `single`
- [ ] `double` → `single` 통일: `motor_pid.slx`, 차트, 참조 모델 → [codegen 3장](codegen-rtos-misra.md)
- [ ] 상수 4개(`T_RETRY_WAIT` 등)를 데이터 사전 `otmc.sldd`의 `Parameter`로 이동할지 결정
- [ ] `Run`의 `target_rpm = 100`을 확정된 식 `Vref/120 × RPM_MAX`로 교체
- [ ] 액션 언어(MATLAB / C) 중 어느 쪽이 생성 코드가 단순한지 직접 비교
- [x] 차트 속성에서 "가변 크기 배열 지원"과 "정수 오버플로 시 포화" 끔 (2026-11-02 저장본 확인). `retry_cnt`는 최대 4까지만 올라가서 포화 없이도 안전. 생성 코드와 MISRA 점검 때 다시 평가
- [ ] 모델 설정: System target `ert.tlc`, 하드웨어 보드 `STM32F4xx Based`, 비유한수·연속 시간 끄기, MISRA C 목표
- [ ] `motor_pid.slx`와 `mode_chart.slx`를 알고리즘 전용 `otmc_ctrl.slx`로 합치고 입출력을 루트 Inport/Outport로 정리

## 3. 설계 결정 대기 ("나중에 정할 것")

- [ ] `RPM_MAX`: 무부하 160이 아니라 부하 상태 실측으로 확정 → [CLAUDE.md](../CLAUDE.md)
- [ ] 자동/수동 모드 전환 방법, 수동 모드에서 인식 제한속도를 상한으로 쓸지
- [ ] 블루투스 명령 형식, 명령 끊김 타임아웃(실제 통신 지연 측정 후)
- [ ] 스톨 복귀 파라미터 확정: `T_STALL`(0.5 s 가정), `T_RETRY_WAIT`(2 s), `N_RETRY_MAX`(3), `T_OK_RESET`(10 s), `T_STABLE`(0.5 s). 모두 제안값
- [ ] 수동 리셋 입력: Nucleo 사용자 버튼 B1 vs 블루투스 명령
- [x] `reset_cmd`를 레벨(켜진 동안 참)로 둘지, 상승 에지(한 번 누름)로 처리할지 결정 → **A: 상승 에지로 결정 (2026-11-02)**. 레벨이면 입력이 1에 붙을 때 래치가 무력화됨 → [포트폴리오 03](../portfolio/03-stateflow-mode-chart.md) 스톨 시험 1차. 복사본에서 `[hasChangedTo(reset_cmd, 1) && ~stall]`로 바꿔 보니 입력이 1에 붙어도 래치 유지, 13 s 정상 리셋은 그대로 동작함. 설명은 [레벨-입력과-에지-입력](../study-notes/안전/레벨-입력과-에지-입력.md).
## 4. 확인해야 할 것

- [ ] **F446RE에서 STM32 Blockset의 PWM, Encoder, CAN 블록이 빌드되는지** (`NUCLEO-F446RE`는 보드 목록에 없음, `STM32F4xx Based`는 있음) → [codegen 1장](codegen-rtos-misra.md), [CLAUDE.md 남은 확인 1](../CLAUDE.md)
- [ ] `models/experiments/can_test.slx`가 CAN을 Simulink 블록으로 했는지 CubeMX HAL 코드로 했는지
- [ ] C 코드 자체를 분석하는 MISRA 도구 확정 (Polyspace는 쓸 수 없음. 외부 정적 분석 검토)
- [ ] Simulink Check로 MISRA C:2012 모델링 표준 점검 실행해 보기 (설치됨, 아직 안 돌림)
- [ ] SIL 시험 가능 범위, PIL 가능 여부
- [ ] 벅 컨버터 출력 6V 조정(멀티미터), 엔코더·레벨시프터·HC-05용 5V 전류 합산, 휴대폰 OS(HC-05 vs BLE) → [CLAUDE.md 남은 확인 2~4](../CLAUDE.md)
- [ ] 배터리 보호회로 과전류 차단 값 vs 모터 4개 기동 전류 → [CLAUDE.md 남은 확인 6](../CLAUDE.md)

## 5. 실물이 온 뒤

- [ ] PWM 50% 계단 시험으로 플랜트 K, τ, 데드존 측정, 이득 재튜닝 (지금 K=1.6, τ=0.2 s는 임시) → [모터 플랜트 노트](../study-notes/제어/모터-플랜트-모델.md)
- [ ] 엔코더 노이즈에서 P=5의 영향 확인 → [portfolio 02](../portfolio/02-pid-gain-tuning.md)
- [ ] 스톨 시험(감지 → PWM 차단 → 복귀 → 래치), 정지전류가 TB6612FNG 평균 정격을 넘으므로 → [CLAUDE.md 남은 확인 5](../CLAUDE.md)
- [ ] 태스크 주기 지터와 `step()` 실행 시간 측정 (GPIO, DWT)
- [ ] 시뮬레이션과 실측 응답을 같은 그래프에 겹치기 (포트폴리오 가장 강한 증거)

## 6. 기록과 정리

- [ ] 포트폴리오 03의 `TODO`: `Step` 설정값, 기본 전이 빨간색 해소 확인 화면, 커밋 해시 (커밋은 `36ecd5b`)
- [ ] 안티와인드업 비교를 P=5, I=20으로 다시 (01은 P=1, I=1 기준), 역계산 Kb 변경 비교
- [ ] 이득 격자 표를 SDI로 같은 기준으로 재측정 → [portfolio 02](../portfolio/02-pid-gain-tuning.md)
- [ ] `object-tracking-motor-control/` 폴더 삭제 여부 결정
- [ ] GitHub 통합 저장소 연결 시 SSH 키 설정, 모델 병합 설정 → [CLAUDE.md](../CLAUDE.md)
- [ ] `resources/project/*.xml`이 팀 병합에서 충돌하기 쉬우니 통합 전 점검

## 7. 시험 자동화 (V모델)

- [ ] `mode_chart` 시나리오 단언 스크립트 (`scripts/check_otmc_sim.m` 방식)
- [ ] Simulink Coverage로 상태, 전이 커버리지 확인 (설치됨)
- [ ] Simulink Test로 시험 항목을 요구사항에 연결 (설치됨)
