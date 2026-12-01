# Spec: repo-setup (M0-1)

> 상태: 초안, 검토 대기. 상위 문서: spec/architecture.md v0.2

## 1. 목적

Windows 환경의 팀원 두 명과 Claude Code가 같은 규칙으로 작업할 수 있는 빈 Godot 프로젝트 저장소를 만든다. 이 단계에서는 게임 기능을 만들지 않는다.

## 2. 산출물

### 2.1 엔진·프로젝트 설정

- Godot 4.7.x 안정판(작업 시점 최신 패치, 2026-12-01 기준 4.7.2)으로 생성. 사용 버전은 저장소 루트의 `.godot-version` 파일에 기록하고 팀 전원이 같은 버전을 씀.
- 프로젝트는 저장소 루트에 둠(하위 폴더 없음).
- 렌더러: Compatibility(아래 8절 미결 사항 1 참조).
- GDScript 경고 설정: 타입 미지정 선언·반환을 오류로 처리. 정적 타입 사용을 강제하기 위함.

### 2.2 폴더 구조

```
/
├─ core/          게임 로직. Node·시그널·시간 API 사용 금지(ADR-001에서 목록 확정)
├─ app/           app-foundation: 설정, 씬 전환, 입력·오디오·테마 연결
├─ presentation/  연출·UI 씬과 스크립트. core의 이벤트만 구독
├─ data/          콘텐츠 데이터(.tres), 번역 표(data/localization/strings.csv)
├─ assets/        이미지·사운드·폰트 최종 파일(LFS 대상). 원본(PSD 등)은 클라우드 드라이브
├─ tests/         unit/, integration/
├─ tools/         PowerShell 스크립트(.ps1)
├─ docs/          MAP.md, adr/
├─ spec/          설계도·명세
└─ addons/        서드파티 애드온(GUT 등, test-harness에서 추가)
```

빈 폴더는 `.gitkeep`으로 유지함.

### 2.3 Git 설정

- `.gitignore`: `.godot/`, `builds/`, `*.tmp`, OS·에디터 부산물. `.import` 파일과 `export_presets.cfg`는 커밋함(Godot 4 권장 방식).
- `.gitattributes`:
  - 텍스트 파일(`*.gd`, `*.tscn`, `*.tres`, `*.cfg`, `*.csv`, `*.md`, `*.ps1` 등)은 `eol=lf`로 고정. Windows에서 줄바꿈이 섞여 불필요한 변경이 생기는 것을 막기 위함.
  - LFS 대상: `*.png`, `*.jpg`, `*.webp`, `*.wav`, `*.ogg`, `*.mp3`, `*.ttf`, `*.otf`, `*.glb`.
- `.editorconfig`: 탭 들여쓰기(Godot 기본), UTF-8, 파일 끝 줄바꿈.

### 2.4 에이전트 설정

- `CLAUDE.md`(50줄 이하): 프로젝트 한 줄 소개, 폴더 역할, 금지 규칙(core의 Node·시그널·시간 API, 코드 내 문장·키 직접 사용, assets 읽기), 테스트 명령(test-harness 완료 후 채움), 작업 범위 규칙(작업 지시에 명시된 파일만 수정).
- `.claude/settings.json`: `assets/**`, `.godot/**`, `builds/**` 읽기 거부. 대용량·바이너리 파일을 읽어 토큰을 낭비하지 않게 하기 위함.
- `docs/MAP.md`: 폴더별 역할과 주요 파일 위치. 에이전트가 저장소 전체를 탐색하지 않고 이 파일로 위치를 찾게 함.
- `docs/design-summary.md`: 노션 기획안 요약. 에이전트가 기획 맥락을 노션 없이 참조하게 함.
- `.vscode/`: 권장 확장(godot-tools, Claude Code, EditorConfig), Godot 실행·디버그 구성(F5), 줄바꿈·탭 설정. Godot 실행 파일 경로는 개인별 경로이므로 저장소에 넣지 않고 각자 사용자 설정에 지정함.

### 2.5 최소 실행 확인

- `app/main.tscn` 빈 씬 하나를 메인 씬으로 지정. 실제 타이틀·씬 전환은 app-foundation에서 만듦.

## 3. 완료 기준

1. Windows에서 Godot 4.7.x로 프로젝트를 열 때 오류·경고가 없음.
2. F5 실행 시 빈 창이 뜨고 정상 종료됨.
3. `git check-attr -a assets/test.png` 결과에 `filter: lfs`가 표시됨(확인 후 테스트 파일 삭제).
4. Windows에서 `.gd` 파일을 저장·커밋해도 줄바꿈 변경이 diff에 나타나지 않음.
5. CLAUDE.md가 50줄 이하이고, Claude Code 세션에서 `assets/` 아래 파일 읽기가 거부됨.
6. 새로 클론한 저장소에서 LFS 파일 없이도 프로젝트가 열림(CI 전제 조건).

## 4. 범위 밖

GUT·CI·린트(test-harness), 해상도·입력·오디오·번역 표 내용(app-foundation), 게임 로직 일체.

## 5. 작업 경계

- **항상:** 정적 타입, 폴더 역할 준수, 커밋 전 완료 기준 확인.
- **먼저 확인:** 새 애드온 추가, LFS 대상 확장자 변경, 렌더러 변경.
- **금지:** assets 폴더에 원본 작업 파일(PSD 등) 커밋, `.godot/` 커밋.

## 6. 작업 분할(예정)

1. 프로젝트 생성, 폴더 구조, .gitignore/.gitattributes/.editorconfig, .godot-version
2. CLAUDE.md, .claude/settings.json, docs/MAP.md
3. 완료 기준 1~6 확인(Windows 실기 확인 필요: 1, 2, 4)

## 7. 영향

- 이후 모든 모듈이 이 폴더 구조와 규칙을 전제로 작성됨. 폴더 역할을 바꾸려면 이 명세와 CLAUDE.md, MAP.md를 함께 고쳐야 함.
- LFS 대상 확장자는 저장 용량(무료 10GiB)과 직결되므로, 추가 시 확인 절차를 거침.

## 8. 미결 사항

1. **렌더러.** Compatibility(OpenGL 기반, 구형·저사양 PC 지원 폭이 넓음, 2D 카드 게임에 충분) / Forward+(고급 후처리 이펙트 가능, 요구 사양 높음). 2D 중심이므로 Compatibility로 생성함. 팀 확인 필요. 나중에 바꿀 수는 있으나 셰이더·이펙트를 다시 확인해야 함.
2. **엔진 버전.** 4.7.2로 생성함(`.godot-version`). 팀 확인 필요.
