# 진행 상황과 다음 시작 순서

마지막 갱신: 2026-11-02 (하루 작업을 마칠 때마다 갱신한다)

## 지금까지 한 것

- **프로젝트 구조:** `otmc.prj` (MATLAB 프로젝트), `models/`, `scripts/`, `data/`, `docs/`, `study-notes/`(주제 폴더와 한글 파일명, `목차.md` 있음), `portfolio/`, `work/`(빌드 산출물, git 제외)
- **참조 모델 (정답 참고용, 막혔을 때만):** `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx`
- **직접 만든 속도 루프:** `models/motor_pid.slx`
  - 구성: `Step 2개 → Add → Sum(+,−) → PID(z) → Discrete Transfer Fcn(가상 모터) → Scope`, 피드백 연결됨
  - 가상 모터: K = 1.6 RPM/%, τ = 0.2 s (임시값, 실물 측정 전)
  - **채택:** PID P = 5, I = 20, D = 0, 안티와인드업 = 고정(clamping), 출력 한계 0~100
  - 측정(SDI 커서): 상승 시간 약 0.17 s, ±5% 정착 시간 약 0.35 s, 오버슈트 0%
- **직접 만든 모드 차트:** `models/mode_chart.slx` (포트폴리오 03)
  - 솔버 Fixed-step 0.01 s, 차트 Discrete 0.01 s
  - 상태 7개: `Init`, `Run`, `Safe_Stop`, `Fault_Latched`, `Comm_Stop`(`Lost`, `Recovering`), 전이 11개. 저장본을 파일로 읽어 설계와 일치 확인
  - 입력 `init_done`, `comm_fault`, `stall`, `reset_cmd`, 출력 `target_rpm`, 변수 `retry_cnt`(uint8), 상수 `T_RETRY_WAIT=2`, `N_RETRY_MAX=3`, `T_OK_RESET=10`, `T_STABLE=0.5`
  - **스톨 시험 완료** (시험 모델: `Pulse Generator` 주기 2.8 s, 폭 10%, 위상 지연 3 s → `stall`, `Step2` 13 s → `reset_cmd`, `Step1` 최종값 0): 스톨 3번은 2 s 대기 후 복귀, 4번째(11.4 s)에 `Fault_Latched`, 13 s 리셋으로 해제, 14.2 s에 카운터 0부터 다시 시작. 1차(리셋 1 s)에서는 래치가 0.3 s 만에 풀려서 레벨 입력의 문제를 발견
  - 통신 두절 경로는 모델 복사본 시뮬레이션으로만 확인 (16 s 두절, 17.5 s 복귀). 직접 만든 시험 모델로는 아직 안 함
- **환경:** Simulink Check, Coverage, Test 설치 완료. Polyspace는 설치 불가. F446RE 전용 보드는 목록에 없고 `STM32F4xx Based`는 있음
- **설계 결정:**
  - Safe_Stop 복귀안(잠정): 스톨은 대기 2 s → 재시도 3회 → 초과 시 `Fault_Latched`(수동 리셋), 통신 두절은 0.5 s 안정 후 자동 복귀. 수치는 모두 TBD ([`codegen-rtos-misra.md`](codegen-rtos-misra.md) 4-1장)
  - **`reset_cmd`는 상승 에지로 읽는다 (A, 2026-11-02 결정).** 라벨은 `[hasChangedTo(reset_cmd, 1) && ~stall]`. 복사본에서 시험 완료, **모델에는 아직 적용 안 함**
- **기록:** `portfolio/01~03`(03은 시험 사진 26~31 포함), `study-notes/` 노트 13개, 코드 생성·RTOS·MISRA 절차 문서, 나중에 할 일 목록 `todo.md`

## 아직 안 한 것 / 주의

- **`mode_chart`의 `Fault_Latched → Init` 라벨이 아직 레벨(`[reset_cmd && ~stall]`)이다.** 에지로 바꿔야 한다.
- **커밋 안 된 변경:** `models/mode_chart.slx`(시험 설정 저장분), `portfolio/03`, `portfolio/README.md`, 사진 26~31, `docs/todo.md`, `study-notes/목차.md`, 새 노트 2개(`래치-고정-상태`, `레벨-입력과-에지-입력`). 마지막 커밋은 `8b44896`
- `study-notes/`, `portfolio/`, `docs/`, `scripts/`는 MATLAB 프로젝트 밖이라 MATLAB Source Control에는 안 보인다. 이 폴더는 터미널의 `git add`로 커밋하거나 Claude에게 "커밋해"라고 한다.
- 같은 Scope도 시각은 눈금 판독이라 틀리기 쉽다. 기록하기 전에 같은 설정으로 복사본 시뮬레이션을 돌려 숫자로 맞춘다 (2026-11-02에 위상 지연 0과 3을 혼동한 일이 있었다).

## 다음 시작 순서

1. **MATLAB을 켠다.** `C:\OTMC_Project\otmc.prj`를 더블클릭해서 프로젝트를 연다.
2. **Claude Code를 `C:\OTMC_Project` 폴더에서 열고 "왔어요"라고 말한다.** (이 파일과 `todo.md`를 읽고 순서를 알려 준다)
3. **`mode_chart.slx`를 열고 `Chart`를 더블클릭한다.** 맨 위 긴 화살표(`Fault_Latched → Init`)의 라벨을 `[hasChangedTo(reset_cmd, 1) && ~stall]`로 바꾸고 저장한다.
4. **시험 두 가지** (`Pulse Generator` 위상 지연 3 유지)
   - (a) `Step2` 스텝 시간 13: 래치 11.4~13.0 s, 13.01 s에 `Run` (이전과 같음)
   - (b) `Step2` 스텝 시간 1: 11.4 s 이후 끝까지 0으로 유지 (래치가 풀리지 않음). 찍은 뒤 `Step2`를 13으로 되돌린다
   - (b)의 Scope와 1차의 27번 사진(`portfolio/images/27-…`)을 비교하는 것이 포트폴리오 03의 "적용 전후" 사진이다
5. **저장하고 "커밋해"라고 한다.** (모델과 문서 변경이 한꺼번에 들어간다)
6. (선택) 옵시디언을 켜고 `study-notes` 폴더를 볼트로 연다. 옛 이름이 보이면 새로 고침한다.

## 그 뒤에 할 일

[`todo.md`](todo.md)가 전체 목록이다. 이번 작업 다음 순서:

1. `Pulse Generator`로 `comm_fault`를 한 번 켜서 `Run → Comm_Stop → Run`을 직접 시험 (복사본에서는 16 s 두절, 17.5 s 복귀)
2. 스톨 감지(듀티가 높은데 속도가 0이 `T_STALL` 동안 이어짐)와 `pwm_enable` 출력, PID 초기화를 모델에 추가
3. `target_rpm`을 `motor_pid.slx`의 목표 입력에 연결, `Run`의 100을 `Vref/120 × RPM_MAX` 식으로 교체
4. 코드 생성 전 변경: `double` → `single`, 데이터 타입 명시, 상수를 `Parameter`로 ([`codegen-rtos-misra.md`](codegen-rtos-misra.md), `todo.md` 2구역)
5. 실물이 오면: PWM 50% 계단 시험으로 K, τ, 데드존을 측정하고 이득을 다시 맞춘다 ([`study-notes/제어/모터-플랜트-모델.md`](../study-notes/제어/모터-플랜트-모델.md))
6. 남은 확인 사항은 `CLAUDE.md`의 "남은 확인" 참고 (F446RE에서 CAN, PWM, Encoder 블록이 빌드되는지)
