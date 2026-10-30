---
title: .gitignore와 .gitattributes
date: 2026-10-29
tags: [git, version-control, project-setup]
---

# `.gitignore`와 `.gitattributes`

## `.gitignore`: 추적하지 않을 파일 목록

git이 **추적하지 않을 파일과 폴더**를 적어 두는 목록이다. 여기 적힌 파일은 `git status`에 나오지 않고 커밋에도 안 들어간다.

우리 프로젝트의 목록은 이렇게 나뉜다.

| 항목 | 이유 |
| --- | --- |
| `work/`, `*.slxc`, `slprj/`, `*_ert_rtw/` | 빌드하면 언제든 다시 생기는 파일. 용량이 크고 매번 바뀌어 충돌만 일으킴 |
| `cubemx/**/Drivers/` | `.ioc`로 다시 만들 수 있는 ST 라이브러리 |
| `datasheets/` | 타사 PDF라 저작권과 용량 문제 |
| `object-tracking-motor-control/` | 자체 `.git`이 있는 별도 저장소라 겹쳐 추적하면 안 됨 |
| `.vscode/`, `Thumbs.db`, `study-notes/.obsidian/` 등 | 개인 환경 파일 |

> **주의:** 이미 추적 중인 파일은 `.gitignore`에 나중에 추가해도 계속 추적된다. 그래서 첫 커밋 전에 정리하는 것이 좋다.

## `.gitattributes`: 파일을 어떻게 다룰지 지정

`.gitignore`와 역할이 다르다. 파일 종류별 취급 방식을 정한다.

- `*.slx`, `*.sldd`, `*.mdl` 등을 **binary**로 등록해서 자동 병합 중 파일이 깨지지 않게 한다.
- 모델 병합 충돌은 MathWorks의 모델 비교·병합 도구로 처리한다.
- `* text=auto`로 텍스트 파일의 줄바꿈(CRLF/LF)을 자동 정규화한다.

## MATLAB 프로젝트와 함께 쓸 때

- 프로젝트 정의 파일(`otmc.prj`, `resources/project/*.xml`)은 **추적한다.** 프로젝트 경로와 설정이 들어 있다.
- Simulink 캐시·코드 생성 폴더는 프로젝트 설정으로 `work/`에 모으고, `work/` 한 줄로 제외한다.
- `slprj/`, `*_ert_rtw/` 같은 패턴은 설정이 어긋났을 때를 위한 안전망으로 남겨 둔다.

## 관련

- [[simulink-data-dictionary]]: `.sldd`도 바이너리라 `.gitattributes`에 등록
