# 저장소 지도

> 폴더별 역할과 주요 파일 위치. 모듈이 추가되면 한 줄씩 덧붙임.

## 루트

| 경로 | 내용 |
| --- | --- |
| `project.godot` | Godot 프로젝트 설정. 메인 씬, 렌더러(Compatibility), GDScript 경고 |
| `.godot-version` | 팀 공통 Godot 버전 |
| `CLAUDE.md` | 에이전트 작업 규칙 |
| `.claude/settings.json` | 에이전트 읽기 금지 경로, `.gd` 저장 후 자동 서식 훅 |
| `.gutconfig.json`, `gdlintrc` | GUT 실행 설정, gdlint 설정 |
| `.github/workflows/` | CI(`ci.yml`: GUT 전체 + 린트) |
| `.mcp.json` | 프로젝트 공용 MCP 서버(노션) |
| `.vscode/` | VS Code 연동 설정(권장 확장, 디버그 실행) |

## 폴더

| 경로 | 역할 | 주요 파일 |
| --- | --- | --- |
| `core/` | 게임 로직(Node·시그널·시간 API 금지) | `core/rng/`(rng_stream, rng_service, rng_streams), `core/command/`(command_processor, command_context, game_command, game_event, event_bus, command_log, event_log) |
| `app/` | app-foundation | `app/main.tscn`(메인 씬) |
| `presentation/` | 연출·UI | — |
| `data/` | 콘텐츠 데이터, 번역 표 | `data/localization/strings.csv`(app-foundation에서 추가) |
| `assets/` | 최종 에셋(LFS). 에이전트 읽기 금지 | — |
| `tests/unit/`, `tests/integration/` | 테스트 | `tests/unit/test_sanity.gd`(표본) |
| `tools/` | PowerShell 스크립트 | `tools/test.ps1`, `tools/lint.ps1`, `tools/hooks/format-gd.ps1`, `tools/check-core.ps1`·`.sh`(core 금지 패턴 검사, 패턴은 `tools/core-forbidden.txt`) |
| `addons/gut/` | GUT 9.7.1 테스트 도구(수정 금지, LFS 제외) | — |
| `docs/` | 지도, 기획 요약, ADR | `docs/design-summary.md`, `docs/adr/` |
| `docs/research/` | 조사 자료(참고용) | `docs/research/unique-systems-survey.md`(덱빌딩 고유 시스템 조사) |
| `spec/` | 설계도·명세 | `spec/architecture.md`, `spec/capability-map.md`, `spec/m0-repo-setup.md` |
