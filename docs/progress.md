# 진행 상황과 다음 시작 순서

마지막 갱신: 2026-10-30 (하루 작업을 마칠 때마다 갱신한다)

## 지금까지 한 것

- **프로젝트 구조:** `otmc.prj` (MATLAB 프로젝트), `models/`, `scripts/`, `data/`, `docs/`, `study-notes/`, `portfolio/`, `work/`(빌드 산출물, git 제외)
- **참조 모델 (정답 참고용, 막혔을 때만):** `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx` (Stateflow 모드 로직 + 시나리오 시험 22개 통과)
- **직접 만든 속도 루프:** `models/motor_pid.slx`
  - 구성: `Step 2개 → Add → Sum(+,−) → PID(z) → Discrete Transfer Fcn(가상 모터) → Scope`, 피드백 연결됨
  - 가상 모터: K = 1.6 RPM/%, τ = 0.2 s (임시값, 실물 측정 전)
  - **채택:** PID P = 5, I = 20, D = 0, 안티와인드업 = 고정(clamping), 출력 한계 0~100
  - 측정(SDI 커서): 상승 시간 약 0.17 s, ±5% 정착 시간 약 0.35 s, 오버슈트 0%
- **직접 만든 모드 차트:** `models/mode_chart.slx`
  - `Init → Run → Safe_Stop` 3상태, 전이 `[init_done]`, `[fault]`, `[~fault]`, 시험 입력 Step 2개 + Scope로 0 → 100 → 0 확인 (커밋 `36ecd5b`, 포트폴리오 03)
  - 스톨 경로용 데이터 추가: 입력 `stall`(포트 3), `reset_cmd`(포트 4), 변수 `retry_cnt`, 상수 `T_RETRY_WAIT=2`, `N_RETRY_MAX=3`, `T_OK_RESET=10`, `T_STABLE=0.5` (아직 전이·액션에서 쓰지 않음)
  - 시험용 `Constant 0` 2개를 `stall`, `reset_cmd`에 연결해 둠. 결과는 이전과 같음
- **환경:** Simulink Check, Coverage, Test 설치 완료. Polyspace는 설치 불가. F446RE 전용 보드는 목록에 없고 `STM32F4xx Based`는 있음
- **설계 결정(잠정):** Safe_Stop 복귀안 — 스톨은 대기 2 s → 재시도 3회 → 초과 시 `Fault_Latched`(수동 리셋), 통신 두절은 0.5 s 안정 후 자동 복귀. 수치는 모두 TBD ([`codegen-rtos-misra.md`](codegen-rtos-misra.md) 4-1장)
- **기록:** `portfolio/01~03`, `study-notes/` 노트 10개, 코드 생성·RTOS·MISRA 절차 문서

## 아직 안 한 것 / 주의

- **`retry_cnt`의 타입이 저장본에서 `int8`이다.** `uint8`로 다시 바꿔야 한다. (모델 탐색기에서 Type 변경)
- **커밋 안 된 변경:** `models/mode_chart.slx`(데이터 추가분), `CLAUDE.md`(할 일 목록 규칙), `docs/progress.md`, `docs/todo.md`(새 파일)
- `study-notes/`, `portfolio/`, `docs/`, `scripts/`는 MATLAB 프로젝트 밖이라 MATLAB Source Control에는 안 보인다. 이 폴더는 터미널의 `git add`로 커밋한다.
- 기호창 표에는 Type 열이 없어서 타입이 안 보인다. 모델 탐색기에서 확인하거나 저장 후 Claude에게 점검을 부탁한다.

## 다음 시작 순서

1. **MATLAB을 켠다.** `C:\OTMC_Project\otmc.prj`를 더블클릭해서 프로젝트를 연다.
2. **`mode_chart.slx`를 연다.** `Chart`를 더블클릭하고 모델링 탭의 **모델 탐색기**에서 `retry_cnt`의 Type을 `uint8`로 바꾼다. 적용하고 Ctrl+S.
3. **커밋한다.** 모델은 MATLAB 프로젝트의 Source Control 커밋 버튼으로, 나머지(`CLAUDE.md`, `docs/`)는 터미널로 하거나 Claude에게 "커밋해"라고 한다.
4. **Claude Code를 `C:\OTMC_Project` 폴더에서 열고 "왔어요"라고 말한다.** (이 파일과 `todo.md`를 읽고 순서를 알려 준다)
5. (선택) 옵시디언을 켜고 `study-notes` 폴더를 볼트로 연다.

## 오늘의 본 작업 (다음 세션)

[`todo.md`](todo.md) 1구역을 위에서부터 한다.

1. 차트 Update method를 Discrete, 샘플 시간을 0.01로, 모델 솔버를 Fixed-step 0.01로 (`after(n, sec)`에 필요)
2. `Fault_Latched`, `Comm_Stop`(`Lost`/`Recovering`) 상태와 전이 만들기 ([`codegen-rtos-misra.md`](codegen-rtos-misra.md) 4-1장의 표 참고)
3. `stall` 펄스로 시험: 3번 복귀, 4번째에 래치. **이 장면이 포트폴리오 03의 핵심 사진**이다
4. 끝나면 `Pulse Generator`로 `fault`를 한 번만 켜서 복귀 경로도 확인

## 그 뒤에 할 일

- **전체 목록은 [`todo.md`](todo.md)에 모아 두었다.** 새로 생기는 항목은 거기에 추가한다.
- 코드 생성 전 변경(고정 스텝, `double` → `single`, 상수를 `Parameter`로 등)은 [`codegen-rtos-misra.md`](codegen-rtos-misra.md)와 `todo.md` 2구역 참고
- 실물이 오면: PWM 50% 계단 시험으로 K, τ, 데드존을 측정하고 이득을 다시 맞춘다 (`study-notes/motor-plant-model.md`)
- 남은 확인 사항은 `CLAUDE.md`의 "남은 확인" 참고 (F446RE CAN 블록 지원 등)
