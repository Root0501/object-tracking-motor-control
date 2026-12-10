# 검증 자동화 (`run_verification`)

작성: 2026-12-10. [요구사항–시험 추적표](requirements-traceability.md)의 "남은 것"을 실물 보드에서 시험하고 자동 판정한다. 팀원 저장소(`sign_detector`)의 `matlab.unittest` HIL 테스트 방식을 따랐다(Process Advisor는 이 PC에 없어 쓰지 않았다).

**상태: `RPM_MAX` 160에서 보드 시험 8개 통과(2026-12-10, B31~B40). 같은 날 `RPM_MAX`를 100으로 바꾸고 `timing`을 뺀 7개를 다시 돌려 통과했다(B41).**

## 1. 실행 (MATLAB 명령 창)

`input`으로 안내하므로 `matlab -batch`가 아니라 MATLAB 명령 창에서 실행한다.

```matlab
cd C:\OTMC_Project; addpath tests
run_verification                        % PC 시뮬레이션 검사 check_*.m 전부
run_verification("selftest")            % 보드 없이 판정 코드 확인
run_verification("COM4")                % PC 검사 + 보드 시험 (폰 버튼은 안내를 보고 누름)
run_verification("COM4", Only="decel")  % 보드 시험 하나만
run_verification("COM4", Only=["btLoss" "canCap"])  % 실패한 것만 다시 (통과한 시험은 뺌)
```

결과는 `work/verification/report_*.md`(통과/실패, 측정값)와 `raw_*.mat`(로그 원본)에 남는다. `work/`는 Git에서 제외되므로 남길 결과는 [시험 정리](test-summary.md)에 옮긴다.

## 2. 준비

- **바퀴를 띄운다.** 급할 때는 모터 전원 스위치를 끈다.
- `otmc_top`을 올린 보드, USB(COM4). 다른 시리얼 프로그램은 닫는다.
- 폰 Serial Bluetooth Terminal 매크로 6칸([시험 안내](bt-phone-test-guide.md) 3절). 시험에서 `D030`은 쓰지 않으므로 그 자리를 `BAD`로 바꾼다.

| 버튼 | Value | Repeat |
| --- | --- | --- |
| `D000` | `$000D74` | 50 ms |
| `D075` | `$075D76` | 50 ms |
| `D120` | `$120D77` | 50 ms |
| `S` | `$000S63` | 50 ms |
| `R` | `$000R62` | 끔 |
| `BAD` (`D030` 자리) | `$075D77` (체크섬을 일부러 틀림) | 50 ms |

- `canCap` 시험: 라즈베리파이 인식 프로그램을 끄고 `sudo ip link set can0 up type can bitrate 500000`. 화면에 나오는 `cansend` 명령을 Pi에 붙여 넣는다(나온 뒤 10초 안에). 암호 없는 ssh가 되면 `Pi="사용자@주소"` 옵션으로 자동 송신한다(이 경로는 시험하지 않음).

## 3. 시험과 요구사항

| 시험 | 요구 | 하는 일 | 통과 조건 |
| --- | --- | --- | --- |
| `decel` | SPD-05 | 지령 120 → 0 | 2 s 안에 5 RPM(5 %) 이하, 1 s보다는 길게 |
| `btLoss` | BT-02, BT-03, HMI-01 | 전송 중단 → 재전송 → 0 → 75 | 끊김 뒤 2.25 ± 0.3 s에 목표 0, 지령 0 없이는 재출발 안 함, `BT --` 표시(눈) |
| `holdResume` | BT-03 | `D075` 중에 껐다가 1초 안에 다시 켜기(버튼 두 번) | 끊김 판정 뒤 1 s 안에 복구, 목표 56 RPM 위 유지. 1 s를 넘기면 "판정 불가"로 다시 |
| `timing` | RUN-01 | 측정용 모델을 올리고 `D075` 20 s | 실행 시간 최대 < 10 ms, 스텝 간격 10 ± 1 ms(제안값) |
| `stopLock` | BT-04 | `S` → 75 → 0 → 75 | `S` 뒤 지령 0 없이는 재출발 안 함 |
| `badFrame` | BT-01 | 체크섬 틀린 프레임 반복 | 바이트는 들어오는데 끊김으로 판단 |
| `latch` | BT-05, SAF-01, SAF-03 | FL 바퀴를 손으로 잡아 스톨 4번 → `R` | 래치, `R` 직후 출발 안 함, 지령 0 뒤 재개 |
| `canCap` | SPD-04, CAN-02, CAN-03, HMI-01 | 60 → 송신 끊기 → 45 → 90 | 끊겨도 50 RPM 유지, 45 무시, 90 적용, `CAN --`·`LIMIT 90`(눈) |

`latch`는 바퀴를 손으로 막으므로 모터 정지전류(2.8 A)가 TB6612 채널 평균 정격(1.2 A)을 넘는 구간이 0.5 s씩 생긴다.

### 3-1. 제어 주기 측정 (`timing`)

1. `matlab -batch "run('scripts/make_timing_model.m')"`: `otmc_top`을 복사해 `models/experiments/otmc_timing.slx`를 만든다(원본은 그대로).
2. 프로젝트를 열고 `otmc_timing`을 열어 `Ctrl+B`로 빌드해 올린다.
3. `run_verification("COM4", Only="timing")`
4. **측정이 끝나면 `otmc_top`을 다시 빌드해 올린다.**

측정용 모델은 DWT 사이클 카운터(84 MHz)로 스텝 시작과 끝을 재서 로그의 `cnt_fl`, `cnt_rr` 자리에 실행 시간과 스텝 간격을 싣는다. 실행 시간은 모델 스텝 함수 안에서 잰 값이라 인터럽트 진입·태스크 전환 시간은 빠진다. 전체 실행(`Only` 없이)에는 포함되지 않는다.

## 3-1. 워치독 시험 (R-SAF-04)

1. `matlab -batch "run('scripts/make_watchdog_test.m')"`: 모터가 3 s 돌면 스텝이 일부러 멈추는 `otmc_wdtest`를 만든다.
2. `otmc_wdtest`를 열어 `Ctrl+B`로 올린다.
3. `run_verification("COM4", Only="watchdog")`. 시작 전에 보드 리셋 버튼을 누른다. `D075`를 보내면 3초쯤 뒤 바퀴가 서고, 지령 0을 보내기 전에는 다시 돌지 않아야 한다.
4. **끝나면 `otmc_top`을 다시 올린다.**

## 4. 이 프로그램으로 닫히지 않는 것

| 요구 | 이유 |
| --- | --- |
| SPD-02 `RPM_MAX`, SPD-06 PID 이득 | 값을 정하는 일이고 바닥 시험은 보류 |
| CAN-01 오류 프레임 수 | Pi에서 `ip -details -statistics link show can0`로 따로 확인 |
| SAF-01 임계값, 엔코더 없는 두 바퀴 | 설계 한계 |
| RTOS, MISRA C, Simulink Test·Coverage | 별도 작업 |

## 5. 구성

| 파일 | 역할 |
| --- | --- |
| `tests/run_verification.m` | 실행, 보고서, 자체 시험 |
| `tests/BoardTest.m` | 보드 시험과 판정 |
| `tests/Bench.m` | 명령 주기와 로그 읽기(손 / 시리얼 자동 / 가상 차량) |
| `tests/SimTest.m` | `scripts/check_*.m` 일괄 실행 |
| `scripts/parse_top_log.m` | 19바이트 로그 해석(`read_top_log`와 공용) |

- 손으로 누르는 방식은 안내한 버튼을 눌렀다는 전제가 있다. 로그로 구분되는 경우는 "판정 불가"로 실패시키지만, `stopLock`에서 `S`를 계속 보낸 것과 `S` 뒤 `D075`는 로그가 같아 구분하지 못한다.
- 자동 모드(`Stim="COMx"`)는 PC가 HC-05에 연결된 COM 포트로 20 Hz 명령을 보낸다. 지금 이 PC에는 블루투스 장치가 잡히지 않아 쓰지 못한다.
- 자체 시험은 가상 차량에 결함 8가지를 넣어 해당 시험이 실패하는지까지 본다. 가상 차량은 설계 규칙을 옮긴 것이라 **실물 동작의 증거가 아니다.**
- 기대 RPM은 `Bench.RpmMax`(= 100)에서 계산한다. 모델의 `to_rpm`을 바꾸면 이 값도 같이 바꾼다.
