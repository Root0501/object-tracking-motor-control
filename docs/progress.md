# 진행 상황과 다음 시작 순서

마지막 갱신: 2026-10-29 (하루 작업을 마칠 때마다 갱신한다)

## 지금까지 한 것

- **프로젝트 구조:** `otmc.prj` (MATLAB 프로젝트), `models/`, `scripts/`, `data/`, `docs/`, `study-notes/`, `portfolio/`, `work/`(빌드 산출물, git 제외)
- **참조 모델 (정답 참고용, 막혔을 때만):** `models/reference/ref_otmc_ctrl.slx`, `ref_otmc_sim.slx` (Stateflow 모드 로직 + 시나리오 시험 22개 통과)
- **직접 만든 속도 루프:** `models/motor_pid.slx`
  - 구성: `Step 2개 → Add → Sum(+,−) → PID(z) → Discrete Transfer Fcn(가상 모터) → Scope`, 피드백 연결됨
  - 가상 모터: K = 1.6 RPM/%, τ = 0.2 s (임시값, 실물 측정 전)
  - **채택:** PID P = 5, I = 20, D = 0, 안티와인드업 = 고정(clamping), 출력 한계 0~100
  - 측정(SDI 커서): 상승 시간 약 0.17 s, ±5% 정착 시간 약 0.35 s, 오버슈트 0%
- **기록:** `portfolio/01-motor-speed-loop.md`, `portfolio/02-pid-gain-tuning.md`, `study-notes/` 노트 8개

## 아직 안 한 것 / 주의

- 첫 커밋은 했다 (2026-10-30, 터미널 `git add -A` 후 커밋). 저장소는 일반 Git이라 MATLAB 프로젝트에서 이어서 커밋해도 된다.
- `models/motor_pid.slx`는 MATLAB 프로젝트에 등록하고 MATLAB 커밋 버튼으로 두 번째 커밋까지 했다 (2026-10-30).
- `study-notes/`, `portfolio/`, `docs/`, `scripts/`는 MATLAB 프로젝트 밖이라 MATLAB Source Control에는 안 보인다. 이 폴더는 터미널의 `git add`로 커밋한다.
- 선택 사항: 채택 이득(P=5, I=20)으로 와인드업 비교를 다시 해 보기 (01의 비교는 P=1, I=1 기준)

## 내일 시작 순서

1. **MATLAB을 켠다.** `C:\OTMC_Project\otmc.prj`를 더블클릭해서 프로젝트를 연다. (경로와 캐시 설정이 자동으로 적용된다)
2. **`motor_pid.slx`를 연다.** 한 번 실행해서 Scope가 100으로 수렴하는지, 저장 표시(`*`)가 없는지 확인한다. 있으면 `Ctrl+S`.
3. **첫 커밋을 한다.** 먼저 `motor_pid.slx`를 프로젝트에 추가한다 (Project 창에서 파일을 우클릭 → 프로젝트에 추가). 그다음 MATLAB 프로젝트의 Source Control(Git)로 커밋한다. 프로젝트 밖 폴더(`study-notes/`, `portfolio/`, `docs/`, `scripts/`)는 일반 git으로 같이 추가한다.
4. **Claude Code를 `C:\OTMC_Project` 폴더에서 열고 "왔어요"라고 말한다.** (이 파일을 읽고 시작 순서를 알려 준다)
5. (선택) 옵시디언을 켜고 `study-notes` 폴더를 볼트로 연다.

## 오늘의 본 작업: Stateflow 첫 차트

- 순서는 [`study-notes/stateflow-first-chart.md`](../study-notes/stateflow-first-chart.md)를 따른다.
- 먼저 `models/mode_chart.slx`를 새로 만들어 `Init → Run → Safe_Stop` 3상태만 만든다.
- 다음에 [`docs/OTMC_architecture_stateflow.drawio`](OTMC_architecture_stateflow.drawio)를 보면서 User, Speed(Normal/Over), 복귀 조건을 늘린다.
- 끝나면 차트의 `target_rpm`을 `motor_pid.slx`의 목표 입력에 연결한다.

## 그 뒤에 할 일 (참고)

- 코드 생성·RTOS·MISRA 절차: [`codegen-rtos-misra.md`](codegen-rtos-misra.md). 솔버를 고정 스텝으로 바꾸고 `double`을 `single`로 바꿀 계획.
- 2026-10-30: Simulink Check, Coverage, Test 설치 완료. Polyspace는 설치 불가.
- 2026-10-30: Safe_Stop 복귀안 잠정 채택 (스톨은 대기 2 s, 재시도 3회, 초과 시 수동 리셋 / 통신 두절은 0.5 s 안정 후 자동 복귀, 값은 TBD). 상세는 `codegen-rtos-misra.md` 4-1장.
- 2026-10-30: `mode_chart.slx` 첫 3상태 차트(전이 3개 + 시험 입력 + Scope) 완료, 0 → 100 → 0 확인. 저장본 점검 통과. 포트폴리오 03에 기록. 다음은 스톨 경로(`stall`, `reset_cmd`, `retry_cnt`, `Fault_Latched`) 추가. 커밋은 아직 안 했다.

- 스톨 감지(듀티는 높은데 속도가 0이 일정 시간), 속도 단위 변환(Vref 30/60/90/120 → 목표 RPM)
- 실물이 오면: PWM 50% 계단 시험으로 K, τ, 데드존을 측정하고 이득을 다시 맞춘다 (`study-notes/motor-plant-model.md`)
- 남은 확인 사항은 `CLAUDE.md`의 "남은 확인" 참고 (F446RE CAN 블록 지원 등)
