---
title: Simulink 데이터 딕셔너리 (.sldd)
date: 2026-10-29
tags: [simulink, data-dictionary, project-setup]
---

# Simulink 데이터 딕셔너리 (`.sldd`)

모델들이 같이 쓰는 **파라미터와 신호 정의를 모델 밖의 한 파일에 모아 둔 것.**

## 왜 쓰나

모델에서 `RPM_MAX` 같은 값을 쓰려면 보통 MATLAB 워크스페이스에 변수를 만들거나 스크립트로 불러와야 한다. 그러면 모델마다 값이 어긋나거나, 스크립트를 안 돌려서 모델이 안 열리기도 한다. `.sldd`에 넣으면:

- 모델을 열기만 해도 값이 따라온다.
- 여러 모델(`ctrl`, `sim`, 나중에 `target`)이 같은 값을 쓴다. 한 곳만 고치면 된다.
- 값마다 설명을 붙일 수 있다. (예: `TBD: 부하 실측 후 확정`)

## 우리 프로젝트에서

`data/otmc.sldd`에 이런 값을 두었다.

- `TS` (제어 주기), `RPM_MAX` (160, TBD), `SPEED_MAX`
- `DELTA_V`, `V_TOL`, `V_STOP_EPS`, `SAFE_CAP`, `HB_LOSS_POLICY` (TBD)

모델에서는 `RPM_MAX/120`처럼 이름으로 쓰면 이 파일의 값이 들어간다. 모델에는 `DataDictionary = otmc.sldd`로 연결해 둔다.

## 다루는 법

- **보기와 수정:** MATLAB에서 `.sldd`를 더블클릭하면 편집 창이 열린다. 값을 고치고 저장한다.
- **git:** `.slx`처럼 바이너리라서 직접 편집하지 않는다. `.gitattributes`에 binary로 등록해 두었다.
- **나중에:** 신호 버스(Bus)와 열거형(enum)도 넣을 수 있다. 핀 배치·CAN 프레임이 정해지면 추가한다.

## 아직 정하지 않은 것

- 파라미터를 코드 생성 시 `const`로 둘지 등의 저장 방식(StorageClass). MISRA 점검 때 같이 정한다.
