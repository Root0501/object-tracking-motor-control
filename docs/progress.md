# 진행 상황과 다음 시작 순서

마지막 갱신: 2026-11-03 (하루 작업을 마칠 때마다 갱신한다)

## 한 줄 요약

주행 방식(폰 BT 조종 + 라즈베리파이 속도 상한)을 정하고, **속도 루프(PID + 감속 제한)** 와 **모드 차트(`mode_chart`)** 를 직접 만들어 시험까지 끝냈다. **목표 계산 블록(`TargetCalc`)** 은 0단계(모델과 포트)와 1단계(유효 판정)를 끝냈고, 2단계(상한 저장) 연결까지 했지만 시험이 덜 끝났다. 다음 세션은 2단계 시험부터 이어 간다.

## 지금까지 한 것

- **프로젝트 구조:** `otmc.prj` (MATLAB 프로젝트), `models/`, `scripts/`, `data/`, `docs/`, `study-notes/`(주제 폴더와 한글 파일명, `목차.md`), `portfolio/`, `work/`(산출물, git 제외)
- **참조 모델 (정답 참고용, 막혔을 때만):** `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx` (예전 설계 기준이라 지금 결정과 다른 부분이 있다)
- **속도 루프 `models/motor_pid.slx` (직접 제작):** `Step → Add → Rate Limiter → Sum(+,−) → PID(z) → 가상 모터(1차 지연, K=1.6, τ=0.2 임시) → Scope`. PID P=5, I=20, D=0, 안티와인드업 고정, 출력 0~100. **`Rate Limiter` 상승 160, 하강 −80 RPM/s**: 160 → 0 감속에서 속도 5% 이하까지 1.96 s, 1 RPM 이하까지 2.43 s (SDI 측정). 포트폴리오 01, 02, 04
- **모드 차트 `models/mode_chart.slx` (직접 제작, 재설계 완료):** 솔버 Fixed-step 0.01 s, 차트 이산 0.01 s
  - 상태 8개: `Init`, `Drive`, `Safe_Stop`, `Fault_Latched`, `BT_Lost`(`Hold`, `Decel`, `Recovering`), 전이 14개
  - 입력 `init_done`, `bt_fault`, `stall`, `reset_cmd`, `bt_cmd_zero`, 출력 `pwm_enable`(PWM 즉시 차단), `stop_cmd`(감속 정지), 상수 `T_RETRY_WAIT`=2, `N_RETRY_MAX`=3, `T_OK_RESET`=10, `T_STABLE`=0.5, `T_BT_HOLD`=1
  - `reset_cmd`는 상승 에지(`hasChangedTo`)로 읽음. 스톨 3번 복귀, 4번째 래치, 수동 리셋 확인. BT 두절은 감지 0.3 s → `Hold` 1 s → `Decel`. 포트폴리오 03, 05
  - **시험:** `scripts/check_mode_chart.m`(시나리오 A~E 단언, 원본 불변) 통과
- **`TargetCalc` 진행 중 (`models/target_calc.slx`, 직접 제작, 저장본 확인):** 고정 스텝 0.01 s, 서브시스템 `TargetCalc`의 포트 5개+출력 1개 타입 일치. 1단계 `vref_dbl`, `cs_is_1`, `vref_ge_30`, `vref_le_120`, `valid`(AND 4입력)는 설정이 문서와 일치하고, 임시 `Constant` 시험으로 `hb_ok=0`이면 `valid=0`, `hb_ok=1`이면 1을 확인했다. 2단계 `sw_cap`(`Switch`, `u1`=`vref_dbl`, `u2`=시험용 `Step`, `u3`=`cap_prev`)과 `cap_prev`(`Unit Delay`, 초기값 120, 샘플 시간 -1)를 연결했다. **저장본에는 시험용 `Step`과 `Display`가 남아 있고 `valid`는 아직 `sw_cap`의 `u2`에 연결돼 있지 않다.** 포트 사진과 시험 사진은 세션 이미지 폴더에 있고 포트폴리오 06에는 아직 안 옮겼다.
- **설계 문서:** `docs/drive-control-design.md`(주행 방식 결정 10개, 신호 흐름, 차트 사양, 목표 계산 블록 5-1장, 시험 항목), `docs/codegen-rtos-misra.md`(STM32 RTOS·MISRA 코드 생성 절차), `docs/OTMC_architecture_stateflow.drawio`(스테이트플로우 페이지를 새 결정으로 갱신, 시스템 아키텍처 페이지는 그대로), `docs/todo.md`(전체 할 일 목록)
- **환경:** Simulink Check, Coverage, Test 설치. Polyspace는 쓸 수 없음. `NUCLEO-F446RE` 보드 이름은 없고 `STM32F4xx Based`는 있음
- **기록:** 포트폴리오 01~05(사진 `portfolio/images/` 43장), 학습 노트 17개와 목차

## 확정된 주행 방식 (2026-11-03, 근호 님)

1. 조종은 폰 BT, **전진 전용 속도 조절**. 2. 라즈베리파이 Vref는 **상한**: `목표 = min(사용자 지령, 상한)`. 3. **Vref를 받기 전엔 상한 없음**, 한 번 인식하면 **전원이 꺼질 때까지 마지막 Vref가 상한으로 유지**(CAN 두절, `control_state=0`이어도). 4. **BT 두절**: 0.3 s 무수신이면 끊김 → 마지막 지령 1 s 유지 → 최고 속도에서 2초 안에 정지(속도 5% 이하 기준, 80 RPM/s = 60 척도/s). 5. 스톨은 즉시 PWM 차단 + 복귀/래치. 6. 자동 모드(표지판 속도로 스스로 전진)는 이번 범위에서 제외. 7. BT 복구는 `Hold` 중이면 즉시, `Decel` 중이면 안정 후 속도 지령이 0일 때만. 8. 폰 앱은 속도 지령을 **10 Hz 이상 주기로** 계속 전송. 9. BT 속도 지령은 `RPM_MAX`와 무관한 고정 척도 0~120. 10. 로깅은 RAM에 기록 후 UART로 한 번에 전송.

## 아직 안 한 것 / 주의

- **`target_calc.slx`는 미완성 상태로 커밋됐다** (시험용 블록이 들어 있다). 2단계를 끝내면서 지운다.
- **답이 필요한 질문:** BT 속도 지령을 **연속 값(0~120)** 으로 보낼지 **몇 단계(30/60/90/120)** 만 보낼지 (아직 답하지 않음)
- **사람과 해야 할 일:** 경돈에게 `control_state` 새 정의 전달(0 = 인식한 적 없음, 1 = Vref 유효, **1 → 0은 보내지 않음**), 폰 앱이 10 Hz 이상 주기 전송이 되는지 확인
- **소프트웨어로 지금 할 수 있는 가장 중요한 확인:** F446RE에서 PWM, Encoder, CAN 블록이 빌드되는지 (CLAUDE.md 남은 확인 1번, 아직 열려 있음)
- **제안값(TBD):** `T_BT_HOLD` 1 s, 가속 한계 120 척도/s, 복귀 파라미터, `RPM_MAX` 160(임시), 가상 모터 K와 τ(임시)
- `object-tracking-motor-control/` 폴더 삭제 여부는 아직 결정하지 않았다.

## 다음 시작 순서

1. **MATLAB을 켜고 `C:\OTMC_Project\otmc.prj`를 연다.**
2. **Claude Code를 같은 폴더에서 열고 "왔어요"라고 말한다.** (이 파일과 `docs/todo.md`를 읽고 안내한다)
3. `models/target_calc.slx`를 열고 `TargetCalc` 안을 연다. 작업 폴더는 깨끗하다.
4. **오늘의 본 작업:** 아래 `TargetCalc` 2단계 시험부터.

## 다음 세션의 본 작업: 목표 계산 블록 `TargetCalc` (2단계 시험부터)

[`study-notes/제어/목표-계산-블록-단계별.md`](../study-notes/제어/목표-계산-블록-단계별.md)를 따라 한다. **미리 새 모델에 만들어 시각별 기대값 17개로 시험했고 통과했다.**

**이어서 할 일 (2단계 시험):**
1. `vref_dbl` 입력에 임시 `Constant 60`을 연결한다 (`vref` 포트는 안에서 연결이 없어 0이라 지금 `Display`가 0이었다).
2. `Step`을 `Pulse Generator`로 바꾼다 (진폭 1, 주기 10, 펄스 폭 30%, 위상 지연 3), `Display`는 `Scope`로 바꾸고 정지 시간 10 s에서 돌린다.
3. **기대:** 0~3 s 120(초기값), 3~6 s 60, 6 s 이후에도 **60 유지**. 120으로 돌아가면 `u3` 연결 오류.
4. 확인되면 임시 블록을 지우고 `valid`를 `sw_cap`의 `u2`에, `vref` 포트를 `vref_dbl`에 다시 연결한다. 저장 후 3단계(사용자 지령 선택)로 간다.

- 모델 `models/target_calc.slx`, 서브시스템 이름은 반드시 `TargetCalc`
- 입력(번호 순서): `bt_cmd`(double), `vref`(uint8), `control_state`(uint8), `hb_ok`(boolean), `stop_cmd`(boolean) → 출력 `target_rpm`
- 구조: 유효 판정(`hb_ok && control_state == 1 && 30 ≤ vref ≤ 120`) → 상한 저장(`Switch` + `Unit Delay`, 초기값 120) → 지령 선택(`stop_cmd`면 0) → `min(지령, cap)` → `Saturation`(0~120) → `Rate Limiter`(+120, −60) → `Gain`(160/120)
- 단계마다 확인하고, 끝나면 `run('scripts/check_target_calc.m')`로 시험 (`check_target_calc OK`)
- 끝난 뒤: 저장, "커밋해", 포트폴리오 06 기록

## 그 뒤에 할 일

[`todo.md`](todo.md)가 전체 목록이다.

1. `TargetCalc` + `mode_chart` + 속도 PID를 합친다 (`otmc_ctrl.slx`): `pwm_enable`로 PID 출력의 PWM을 즉시 차단하고 PID 초기화
2. 코드 생성 전 변경: `double` → `single`, 데이터 타입 명시, 상수를 데이터 사전 매개변수로 ([`codegen-rtos-misra.md`](codegen-rtos-misra.md), `todo.md` 2구역)
3. 시스템 아키텍처 drawio 페이지에 BT 속도 지령과 CAN 메시지 변경 반영 여부 결정
4. 실물이 오면: 플랜트 K, τ, 데드존 측정, 감속 시험(자유 감속, 램프 추종), 스톨 시험, 로깅 펌웨어(RAM 기록 방식), 리셋 버튼 바운스 측정

## 작업 방식 메모 (새 세션용)

- **직접 만들기:** 모델은 근호 님이 손으로 만들고 Claude는 안내와 막힌 곳 도움을 한다 (`.slx`를 Claude가 대신 만들지 않는다).
- **확인 방법:** 근호 님이 화면을 보여 주면 Claude가 저장본을 **임시 복사본**으로 읽고(`matlab -batch`) 시뮬레이션해서 점검한다. 원본은 건드리지 않는다. 단계마다 저장(Ctrl+S) 후 확인한다.
- **미리 검증:** 단계별 안내는 Claude가 새 모델에 먼저 만들어 시험한 뒤 기대값과 함께 준다.
- **커밋:** 근호 님이 "커밋해"라고 할 때만 한다 (`git add -A`). push는 하지 않는다 (원격 저장소는 통합 시점에 SSH 키부터).
- **기록 규칙:** 포트폴리오(`portfolio/`)와 학습 노트(`study-notes/`), `docs/todo.md`는 `CLAUDE.md`의 규칙대로 갱신한다. 오류 화면은 **고치기 전에** 찍어 둔다.
- **Scope 사진의 시각은 눈금 판독이라 틀리기 쉽다.** 기록하기 전에 같은 설정을 복사본 시뮬레이션으로 숫자로 맞춘다.
- Stateflow 오류 메시지는 원인과 무관한 데이터 이름을 가리키는 일이 잦다 (정의하지 않은 데이터, 새로 만든 데이터). 먼저 기호 창의 이름과 포트를 의심한다 ([[mode_chart-재설계-단계별]]).
