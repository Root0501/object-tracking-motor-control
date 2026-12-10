# 검증 자동화 (`run_verification`)

작성: 2026-12-10. [요구사항–시험 추적표](requirements-traceability.md)의 "남은 것"을 실물 보드에서 시험하고 자동 판정한다. 팀원 저장소(`sign_detector`)의 `matlab.unittest` HIL 테스트 방식을 따랐다(Process Advisor는 이 PC에 없어 쓰지 않았다).

**상태: 실제 보드에서 `decel`, `btLoss`, `stopLock`, `badFrame`, `latch`, `canCap` 통과(2026-12-10, B31~B36). `holdResume`은 자동 모드 전용이라 실행하지 못했다.**

## 1. 실행 (MATLAB 명령 창)

`input`으로 안내하므로 `matlab -batch`가 아니라 MATLAB 명령 창에서 실행한다.

```matlab
cd C:\OTMC_Project; addpath tests
run_verification                        % PC 시뮬레이션 검사 check_*.m 전부
run_verification("selftest")            % 보드 없이 판정 코드 확인
run_verification("COM4")                % PC 검사 + 보드 시험 (폰 버튼은 안내를 보고 누름)
run_verification("COM4", Only="decel")  % 보드 시험 하나만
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
| `decel` | SPD-05 | 지령 120 → 0 | 2 s 안에 8 RPM(5 %) 이하, 1 s보다는 길게 |
| `btLoss` | BT-02, BT-03, HMI-01 | 전송 중단 → 재전송 → 0 → 75 | 끊김 뒤 2.25 ± 0.3 s에 목표 0, 지령 0 없이는 재출발 안 함, `BT --` 표시(눈) |
| `holdResume` | BT-03 | 0.6 s 끊었다 잇기 | 목표 유지 (**자동 모드만**, 손으로는 건너뜀) |
| `stopLock` | BT-04 | `S` → 75 → 0 → 75 | `S` 뒤 지령 0 없이는 재출발 안 함 |
| `badFrame` | BT-01 | 체크섬 틀린 프레임 반복 | 바이트는 들어오는데 끊김으로 판단 |
| `latch` | BT-05, SAF-01, SAF-03 | FL 바퀴를 손으로 잡아 스톨 4번 → `R` | 래치, `R` 직후 출발 안 함, 지령 0 뒤 재개 |
| `canCap` | SPD-04, CAN-02, CAN-03, HMI-01 | 60 → 송신 끊기 → 45 → 90 | 끊겨도 80 RPM 유지, 45 무시, 90 적용, `CAN --`·`LIMIT 90`(눈) |

`latch`는 바퀴를 손으로 막으므로 모터 정지전류(2.8 A)가 TB6612 채널 평균 정격(1.2 A)을 넘는 구간이 0.5 s씩 생긴다.

## 4. 이 프로그램으로 닫히지 않는 것

| 요구 | 이유 |
| --- | --- |
| SPD-02 `RPM_MAX`, SPD-06 PID 이득 | 값을 정하는 일이고 바닥 시험은 보류 |
| CAN-01 오류 프레임 수 | Pi에서 `ip -details -statistics link show can0`로 따로 확인 |
| SAF-01 임계값, 엔코더 없는 두 바퀴 | 설계 한계 |
| RUN-01 실행 시간·지터 | 로그로는 잴 수 없음 |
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
- 자체 시험은 가상 차량에 결함 6가지를 넣어 해당 시험이 실패하는지까지 본다. 가상 차량은 설계 규칙을 옮긴 것이라 **실물 동작의 증거가 아니다.**
- 기대 RPM(155, 80, 120)은 `RPM_MAX` = 160 기준이다. 값을 바꾸면 `BoardTest.m`도 고친다.
