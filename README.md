# OTMC (Object Tracking Motor Control) — 객체인식 모터제어, STM32 모터제어 파트

카메라가 읽은 속도제한 표지판 값을 CAN으로 받아, 휴대폰(블루투스)으로 조종하는 4WD의 속도를 그 값 아래로 제한하는 프로젝트다. 이 저장소는 그중 **STM32 Nucleo-F446RE 모터제어**를 MATLAB/Simulink 모델 기반으로 개발한 기록이다. 표지판 인식(Raspberry Pi)은 팀원이 맡았다.

**처음 보는 사람은 [포트폴리오 한 장 요약](portfolio/00-summary.md)부터 보세요.**

| 보고 싶은 것 | 위치 |
| --- | --- |
| 한 장 요약(구성, 결과, 해결한 문제, 한계) | [portfolio/00-summary.md](portfolio/00-summary.md) |
| 마일스톤별 상세 기록 | [portfolio/README.md](portfolio/README.md) |
| 시스템 아키텍처와 스테이트플로우 | [docs/system-architecture.md](docs/system-architecture.md) |
| 요구사항과 시험 추적 | [docs/requirements-analysis.md](docs/requirements-analysis.md), [docs/requirements-traceability.md](docs/requirements-traceability.md) |
| 시험 결과 정리 | [docs/test-summary.md](docs/test-summary.md) |

MATLAB 프로젝트: `otmc.prj` (MATLAB에서 열면 경로·캐시 설정이 자동 적용됨)

| 폴더 | 내용 |
| --- | --- |
| `models/` | Simulink 모델 (`experiments/` = 시험용) |
| `scripts/` | 모델 생성·빌드 MATLAB 스크립트 |
| `tests/` | 보드 시험 자동 판정 |
| `cubemx/` | CubeMX `.ioc` |
| `docs/` | 계획, 요구사항, 아키텍처 |
| `portfolio/` | 마일스톤별 기록과 사진 |
| `study-notes/` | 학습 노트 |
| `datasheets/` | 데이터시트 (git 제외) |
| `work/` | 캐시·코드 생성 산출물 (git 제외) |
