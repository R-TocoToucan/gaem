# Spec: test-harness (M0-2)

> 상태: 초안, 검토 대기. 상위 문서: spec/architecture.md v0.2. 선행: repo-setup(완료).

## 1. 목적

테스트를 한 줄 명령으로 돌리고, 모든 PR에서 같은 테스트와 린트가 자동으로 돌게 한다. 이후 모든 모듈은 이 장치 위에서 "구현 → 해당 테스트만 실행 → PR에서 전체 자동 검사" 순서로 작업한다.

## 2. 산출물

### 2.1 테스트 도구: GUT

- GUT 9.7.1(Godot 4.x용 최신 안정판)을 `addons/gut/`에 그대로 포함해 커밋함. 저장소만 받으면 별도 설치 없이 테스트가 돌게 하기 위함.
- 에디터 플러그인으로 활성화(`project.godot`의 `[editor_plugins]`). 에디터 하단 GUT 패널에서도 실행 가능.
- `.gutconfig.json`: 테스트 폴더 `res://tests`, 하위 폴더 포함, 파일 접두사 `test_`, 실행 후 종료.
- 애드온 코드는 GDScript 경고 대상에서 제외됨(Godot 기본 설정 `exclude_addons`). 프로젝트의 "타입 미지정 = 오류" 규칙이 GUT 코드에 걸리지 않음.
- 사전 확인: Godot 4.7.2 헤드리스에서 GUT 9.7.1 실행, 통과 시 종료 코드 0, 실패 시 1, 파일 단위 실행 동작 확인함.

### 2.2 테스트 규칙

- 위치: `tests/unit/`(모듈 단위, 노드 없이 core 로직 검사), `tests/integration/`(여러 모듈·씬 결합).
- 파일명: `test_<모듈 ID의 밑줄형>.gd`(예: `test_rng.gd`). 함수명: `test_<검사 내용>`.
- 모든 테스트 스크립트는 `extends GutTest`, 정적 타입.
- 표본 테스트 `tests/unit/test_sanity.gd` 1개를 둠. 장치 자체가 동작하는지 확인용.

### 2.3 로컬 명령: `tools/test.ps1`

| 사용 | 동작 |
| --- | --- |
| `tools/test.ps1` | 전체 테스트 |
| `tools/test.ps1 -File tests/unit/test_rng.gd` | 파일 하나 |
| `tools/test.ps1 -Dir tests/unit` | 폴더 하나 |

- Godot 경로는 환경 변수 `GODOT`(console exe). 없으면 설정 방법을 출력하고 종료.
- `.godot/`가 없으면 먼저 `--headless --import`를 1회 실행(새 클론에서 클래스 캐시가 없어 실패하는 것을 막음).
- 종료 코드는 GUT 결과를 그대로 전달(통과 0, 실패 1). 에이전트와 CI가 성공 여부를 출력 해석 없이 판단하게 하기 위함.

### 2.4 린트·포맷: gdtoolkit

- gdtoolkit 4.5.0(`gdformat`, `gdlint`). 팀 PC는 체크리스트대로 `pip install gdtoolkit`.
- 설정 파일 `gdlintrc`: 기본 규칙 + 한 줄 최대 길이 120.
- 대상: `core/`, `app/`, `presentation/`, `tests/`. `addons/`는 제외.
- `tools/lint.ps1`: `gdformat --check`와 `gdlint` 실행. `-Fix`를 주면 `gdformat`으로 자동 정리.

### 2.5 CI: `.github/workflows/ci.yml`

- 실행 시점: 모든 PR, main 푸시.
- 환경: Ubuntu. Godot 버전은 `.godot-version`에서 읽어 공식 릴리스를 내려받고 캐시함.
- 체크아웃 시 LFS 파일을 받지 않음(`lfs: false`). 로직 테스트에는 에셋이 필요 없고, LFS 무료 대역폭(월 10GiB)을 아끼기 위함.
- 단계: 체크아웃 → Godot 준비 → `--import` → GUT 전체 실행 → gdtoolkit 린트.
- 결과는 PR 화면에 통과/실패로 표시됨.

### 2.6 Claude Code 자동 서식 훅

- `.claude/settings.json`에 PostToolUse 훅 추가: Claude Code가 `.gd` 파일을 만들거나 고친 직후 그 파일에만 `gdformat`을 실행함.
- 훅 스크립트는 `tools/hooks/format-gd.ps1`. 입력으로 받은 파일 경로가 `.gd`가 아니거나 `addons/` 아래면 아무것도 하지 않음.
- 서식만 정리하고 테스트는 걸지 않음(테스트를 훅에 걸면 수정마다 실행되어 토큰·시간 낭비).
- gdtoolkit이 설치되지 않은 PC에서는 조용히 건너뜀(작업을 막지 않음).

### 2.7 문서 반영

- `CLAUDE.md` 테스트 절에 실제 명령(`tools/test.ps1 -File ...`, `tools/lint.ps1`)을 채움.
- `docs/MAP.md`에 `addons/gut/`, `tools/`, `.github/workflows/` 줄 추가.

## 3. 완료 기준

1. Windows에서 `tools/test.ps1` 실행 시 표본 테스트 통과, 종료 코드 0.
2. 일부러 실패하는 테스트를 넣으면 종료 코드 1(확인 후 삭제).
3. `tools/test.ps1 -File tests/unit/test_sanity.gd`가 그 파일만 실행.
4. 새로 클론한 폴더(`.godot/` 없음)에서도 `tools/test.ps1`이 동작.
5. `tools/lint.ps1`이 표본 테스트에서 통과.
6. 이 작업의 PR에서 CI가 실행되어 통과로 표시됨.
7. Claude Code가 서식이 어긋난 `.gd`를 저장하면 훅이 자동으로 정리함.

## 4. 범위 밖

결정론 리플레이 해시 테스트(state-serialization에서 추가), 밸런스 시뮬레이션(M3), 커버리지 측정, Windows CI 러너.

## 5. 작업 경계

- **항상:** 테스트 명령은 파일·폴더 지정형을 우선 사용.
- **먼저 확인:** GUT 버전 변경, CI 단계 추가(빌드·배포 등).
- **금지:** CI에서 LFS 파일 받기, 테스트를 Claude Code 훅에 거는 것(훅은 서식 정리까지만).

## 6. 작업 분할(예정)

1. GUT 추가, `.gutconfig.json`, 표본 테스트
2. `tools/test.ps1`, `tools/lint.ps1`, `gdlintrc`
3. CI 워크플로
4. 자동 서식 훅
5. CLAUDE.md·MAP.md 반영, 완료 기준 확인(1~5, 7은 Windows 실기)

## 7. 영향

- 이후 모든 모듈의 테스트가 이 도구와 명령 형식에 의존함. 도구를 바꾸려면 기존 테스트 전체를 옮겨야 하므로 지금 확정하는 것이 비용이 가장 작음.
- CI가 생기면 "PR → CI 통과 → 병합" 규칙이 실제로 작동함. 다만 GitHub에서 main 직접 푸시를 막는 설정(브랜치 보호)이 없으면 CI를 건너뛰는 병합이 여전히 가능함(8절 3).

## 8. 결정 사항

1. **GUT 추가:** 승인됨.
2. **Claude Code 훅:** 이번 작업에 포함(2.6).
3. **브랜치 보호:** 적용. 이 작업의 PR에서 CI가 한 번 돈 뒤, 저장소 설정에서 main에 "PR 필수 + CI 통과 필수"를 걺(CI 검사 이름이 한 번 생겨야 필수 항목으로 고를 수 있음).

## 9. 미결 사항

1. **린트 강도.** 서식·규칙 위반을 CI 실패로 처리할지(제안), 경고로만 둘지.
