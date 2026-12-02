# gaem

파티 기반(3인) 덱빌딩 로그라이크. Godot 4.7.x(`.godot-version`), 정적 타입 GDScript. 팀 전원 Windows.

## 위치 찾기

- 폴더·파일 위치는 `docs/MAP.md`로 찾는다. 저장소 전체를 탐색하지 않는다.
- 설계: `spec/architecture.md`(모듈 ID·의존·마일스톤), 모듈별 명세는 `spec/`.
- 기획 요약: `docs/design-summary.md`. 필요한 절만 읽는다.
- 기획 원본(노션 MCP): 기획안 v0.5 `41c1ef2cbd5681ff92ddc41a3d7291b0`, 전체 설계도 `4291ef2cbd5681ceb596c5c9964f0cb8`. 요약과 다르면 노션이 우선. 노션 수정은 사람 확인 후에만.

## 폴더 역할

- `core/` 게임 로직. 명령을 받아 이벤트를 낸다.
- `app/` 설정, 씬 전환, 입력·오디오·테마 연결.
- `presentation/` 연출·UI. core의 이벤트만 구독한다.
- `data/` 콘텐츠 데이터(.tres), 번역 표 `data/localization/strings.csv`.
- `tests/` unit/, integration/. `tools/` PowerShell 스크립트.

## 금지 규칙

- `core/`에서 Node, 시그널, 시간 API, float 로직 계산을 쓰지 않는다(목록은 ADR-001).
- `core/`는 `presentation/`, `app/`을 참조하지 않는다.
- 코드에 화면 문장이나 키를 직접 쓰지 않는다. 번역 키와 입력 행동 이름만 쓴다.
- 아군 수를 3으로 고정하지 않는다.
- 모든 선언과 반환에 타입을 단다(미지정은 오류로 설정됨).
- `assets/`, `.godot/`, `builds/`는 읽지 않는다.
- 미결 기획 사항은 코드에 박지 않고 설정값·데이터로 둔다.

## 작업 범위

- 작업 지시에 명시된 파일만 수정한다. 범위 밖 수정이 필요하면 먼저 묻는다.
- 새 애드온, LFS 대상 확장자, 렌더러 변경은 먼저 확인받는다.
- 폴더 역할을 바꾸면 `spec/m0-repo-setup.md`, 이 파일, `docs/MAP.md`를 함께 고친다.

## 테스트

- 파일 하나: `tools/test.ps1 -File tests/unit/test_x.gd`, 폴더: `-Dir tests/unit`, 전체: `tools/test.ps1`. 종료 코드 0이면 통과.
- 린트·서식: `tools/lint.ps1`(`-Fix`로 자동 정리). `GODOT` 환경 변수 필요.
- 수정 중에는 건드린 모듈의 테스트만 실행한다. 전체 테스트는 완료 시 1회.
- 같은 테스트를 이유 없이 반복하지 않는다.

## 커밋

- 짧은 기능 브랜치 → PR → CI 통과 후 병합. 커밋 메시지는 `type: 요약` 형식.
