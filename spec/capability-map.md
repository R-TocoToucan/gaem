# Capability Map: M0 개발 기반 (Draft, 검토 대기)

| Module id | 책임 | 의존 |
|---|---|---|
| repo-setup | Godot 프로젝트 생성, 폴더 구조(core/data/presentation/tests/docs), .gitignore, .gitattributes(LFS), CLAUDE.md, docs/MAP.md | — |
| test-harness | GUT 설치, 헤드리스 테스트 실행 명령(파일 단위/전체, Windows PowerShell 스크립트), GitHub Actions CI(Linux, LFS 미수신) | repo-setup |
| rng | 시드 하나에서 용도별 난수 스트림(맵, 전투, 보상, 이벤트, 셔플) 생성, 스트림 상태 저장·복원 | test-harness |
| data-defs | 카드·적·부위·장비·유물·속성 데이터 형식(Resource), 고정 ID 체계, 레지스트리·로더, 검증 | test-harness |
| command-event | 명령 큐, 이벤트 정의·버스, 이벤트 로그 | test-harness |
| state-serialization | 전투·런 상태 직렬화(저장·불러오기), 버전 필드 | rng, data-defs |
| controller-slots | 캐릭터 슬롯별 조작 주체 인터페이스(로컬/AI/원격 자리) | command-event |
| debug-tools | 이벤트 로그 뷰어, 시드 지정 재실행, 개발용 명령 콘솔 | command-event, state-serialization, rng |

Build order: repo-setup → test-harness → rng, data-defs, command-event(병렬 가능) → state-serialization, controller-slots → debug-tools

범위 밖(M1 이후): 전투 규칙, 속도 큐, 부위·속성 로직, UI, 맵 생성, 에셋 파이프라인, 멀티 네트워크

작업 환경: 팀 전원 Windows. 로컬 명령은 PowerShell 스크립트(.ps1)로 제공하고, CI는 Linux 헤드리스로 실행.
