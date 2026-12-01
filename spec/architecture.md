# 전체 설계도 v0.2

> 기획안 v0.4 기준. 게임 전체를 모듈 단위로 나누고, 의존 관계와 마일스톤 배치를 정리한 문서임. 모듈 ID는 이후 명세·계획·이슈에서 그대로 사용함.
> v0.1 검토 결과(7절)와 앱 기반 우선 배치 결정을 반영함.

## 1. 설계 원칙

1. **로직과 연출 분리.** 게임 로직(core)은 연출(presentation) 노드를 참조하지 않음. 로직은 명령을 받아 이벤트를 내보내고, 연출은 이벤트만 구독함.
2. **결정론.** 같은 시드와 같은 명령열이면 같은 결과. 로직 계산은 정수 기반, 순회 순서가 보장된 자료구조만 사용. 로직 계층은 노드 트리·시그널·시간 API를 사용하지 않음(규칙 파일과 린트로 강제). CI에 리플레이 해시 테스트를 상시 포함.
3. **데이터 주도.** 카드·적·장비·유물·이벤트·노드 세트·스테이지 기믹은 데이터로 정의. 미결정 기획 사항(카드 중복, 교체 시점, 패널티 수치, 상태 효과 목록, 속성 발동 효과 등)은 코드가 아니라 설정값·데이터로 둠. 기획 확정을 기다리며 개발이 멈추지 않게 함.
4. **N인 구조.** 아군 수를 3으로 고정하지 않음. 캐릭터 슬롯마다 조작 주체(로컬/AI/원격)를 지정.
5. **저장 형식 버전 관리.** 모든 저장 데이터에 버전 필드. 콘텐츠 ID는 한번 부여하면 변경하지 않음.
6. **단일 통로.** 화면 문장, 입력, 음량, UI 스타일, 설정값은 각각 정해진 한 곳(번역 표, 입력 행동 목록, 오디오 버스, 테마, 설정 파일)을 거쳐서만 사용함. 코드에 문장이나 키를 직접 쓰지 않음.

## 2. 계층 구조

```
[L5 플랫폼·출시]   options-ui, translation, platform-steam, build-release
[L4 멀티·레이드]   net-session, backend-services, raid-mode, deck-archive
[L3 메타·콘텐츠]   meta-progression, content-pipeline, balance-sim, audio
[L2 런]            run-state, map-gen, node-handlers, loadout, reward, event-system, stage-gimmick,
                   trace-records, knockout-penalty, run-presentation
[L1 전투]          combat-state, turn-order, deck-cycle, effect-library, trigger-pipeline, card-resolution,
                   status-system, item-effects, character-kit, knockout, part-system, attribute-gauge,
                   environment-effects, enemy-ai, combat-presentation, combat-ui
[L0 기반]          repo-setup, test-harness, app-foundation, rng, data-defs, command-event,
                   state-serialization, controller-slots, debug-tools
```

의존은 위 계층에서 아래 계층으로만 향함. 같은 계층 안의 의존은 아래 표에 명시.

## 3. 모듈 목록

### L0 기반 (M0)

| 모듈 ID | 책임 | 의존 |
|---|---|---|
| repo-setup | Godot 프로젝트, 폴더 구조, .gitignore/.gitattributes(LFS), CLAUDE.md, docs/MAP.md | 없음 |
| test-harness | GUT, 헤드리스 테스트 명령(PowerShell, 파일 단위·전체), GitHub Actions CI(Linux, LFS 미수신) | repo-setup |
| app-foundation | 앱 공통 틀. 세부는 3.1 참조 | test-harness |
| rng | 시드 하나에서 용도별 난수 스트림 생성, 상태 저장·복원 | test-harness |
| data-defs | 콘텐츠 데이터 형식 기반 클래스, 고정 ID 체계, 레지스트리·로더, 검증 | test-harness |
| command-event | 명령 큐, 이벤트 정의·버스, 이벤트 로그 | test-harness |
| state-serialization | 상태 직렬화 기반, 버전 필드·마이그레이션 훅, 리플레이 해시 | rng, data-defs |
| controller-slots | 조작 주체 인터페이스(로컬/AI/원격 자리) | command-event |
| debug-tools | 이벤트 로그 뷰어, 시드 재실행, 개발 콘솔 | command-event, state-serialization, rng |

#### 3.1 app-foundation 세부

틀만 만들고, 눈에 보이는 옵션 화면이나 실제 번역은 만들지 않음.

| 항목 | 틀로 만드는 것 | 나중으로 미루는 것 |
|---|---|---|
| 해상도 | 기준 해상도, 화면 늘림 방식, 창 모드를 프로젝트 설정에 지정 | 해상도 선택 메뉴 |
| 오디오 | 전체·배경음·효과음·UI음 버스, 버스별 음량을 설정 파일과 연결 | 음량 슬라이더 |
| 입력 | 행동 이름 목록(확인, 취소, 카드 선택 등)과 기본 키. 코드는 행동 이름만 검사 | 키 재설정, 패드 대응 |
| 문자열 | 번역 표(CSV, 첫 열 키 + 언어별 열, 한국어만 채움), 키 이름 규칙, 3.2의 문장 조립 규칙 | 실제 번역 |
| UI 테마 | 기본 글꼴·크기·색상을 담은 Theme 리소스 | 화면별 세부 디자인 |
| 설정 저장 | 설정 파일 저장·불러오기, 기본값, 버전 필드. 런 저장과 파일 위치·형식 분리 | 옵션 화면 |
| 씬 전환 | 타이틀 → 빈 게임 화면 → 타이틀 최소 흐름, 일시정지 | 로딩 연출, 실제 메뉴 |

#### 3.2 문장 조립 규칙

1. 화면 문장은 모두 번역 표의 키로 참조함. 코드에 문장을 직접 쓰지 않음.
2. 수치나 이름이 들어가는 자리는 문자열을 이어 붙이지 않고 이름 붙은 자리 표시자를 씀(예: `{damage}`, `{target}`). 언어별로 자리 표시자의 위치가 달라도 됨.
3. 상황에 따라 바뀌는 이름(카드명, 적, 상태 효과, 장비, 속성 등)은 자리 표시자에 해당 콘텐츠의 키를 넣어 참조하고, 표시할 때 현재 언어의 이름으로 바꿔 끼움. 이름 번역은 그 콘텐츠의 키 한 곳에서만 관리함.
4. 항상 같은 문장은 그대로 번역함.
5. 한국어 조사(을/를, 이/가, 은/는, 으로/로)는 끼워 넣는 이름의 받침에 따라 자동으로 고르는 처리를 둠(예: `{target:을}`).
6. 키 이름 규칙: `분류_대상_용도` 형식, 대문자와 밑줄(예: `CARD_STRIKE_NAME`, `CARD_STRIKE_DESC`, `UI_CONFIRM`).

### L1 전투 (M1a, M1b)

| 모듈 ID | 책임 | 의존 | 마일스톤 |
|---|---|---|---|
| combat-state | 전투 상태 모델: 아군·적·부위, 체력·보호막, 덱·손패·버린 더미, 에너지 | data-defs, state-serialization | M1a |
| turn-order | 라운드 흐름(속도 배분·드로우 → 행동 → 종료), 속도순 행동 큐, 동속 아군 우선, 보스 행동 수 | combat-state, command-event, rng | M1a |
| deck-cycle | 9장 덱, 라운드당 드로우, 손패 보존, 리필, 드로우 증가 예약 | combat-state, rng | M1a |
| effect-library | 효과 원자: 피해, 보호막, 드로우, 상태 부여, 속도 조작, 회복 등 | combat-state | M1a |
| trigger-pipeline | 이벤트 발생 → 등록된 트리거 수집 → 우선순위 정렬 → 효과 큐 실행, 연쇄 종료 조건 | effect-library, command-event | M1a |
| card-resolution | 카드 사용 검증(비용·대상), 효과 실행, 키워드 트리거 등록 | trigger-pipeline, turn-order, deck-cycle | M1a |
| enemy-ai | 적 행동 결정과 의도 공개, 부위별 패턴 | turn-order, effect-library | M1a |
| combat-ui | 손패, 대상 선택, 속도 순서 타임라인, 적 의도 표시(M1a는 글자·사각형 수준) | controller-slots, app-foundation | M1a |
| status-system | 상태 효과의 스택·지속·트리거 골격(구체 목록은 데이터로 추가) | trigger-pipeline | M1b |
| item-effects | 장비·유물의 규칙 변경 효과를 트리거로 등록 | trigger-pipeline | M1b |
| character-kit | 캐릭터 전용 스킬·패시브, 발동 조건(덱 리필 등)을 설정값으로 | trigger-pipeline | M1b |
| knockout | 전투불능 판정(체력 0 즉시), 전투 중 부활 | combat-state, trigger-pipeline | M1b |
| part-system | 적 부위: 개별 체력, 무력화(스턴형 포함), 부위별 행동 | combat-state, turn-order | M1b |
| attribute-gauge | 전장 전체 속성치 누적, 임계치 도달 시 임시 추가 효과 발동 | trigger-pipeline | M1b |
| environment-effects | 랜덤 환경 효과 발생·적용(속성 발동과 공존) | trigger-pipeline, rng | M1b |
| combat-presentation | 이벤트 → 애니메이션·이펙트·효과음·히트스톱, 배속·연출 생략 | command-event(이벤트 구독만), app-foundation | M1b |

### L2 런 (M2)

| 모듈 ID | 책임 | 의존 |
|---|---|---|
| run-state | 런 상태: 파티, 덱·보관함, 장비·유물, 체력, 진행 위치 | combat-state, state-serialization |
| map-gen | 막당 노드 세트 3개 + 보스, 세트 후보 약 4개 생성, 필수 노드 보장 | rng, data-defs |
| node-handlers | 전투·상점·이벤트·휴식·정찰·보물·교대 노드 처리 | run-state, map-gen |
| loadout | 덱·보관함·장비 교체 규칙과 UI, 교체 시점 설정값 | run-state |
| reward | 전투 보상: 카드(캐릭터별 선택), 장비(파티 공용 1개 선택). M1b에서는 run-state 대역으로 화면만 구동 | run-state, rng |
| event-system | 이벤트 데이터 형식(선택지형·파티 조건형·카드 제출형), 결과 적용, 멀티 선택권 | run-state, data-defs |
| stage-gimmick | 스테이지 단위 기믹 정의와 전투 적용 | data-defs, combat-state |
| trace-records | 교대 노드 기록 생성·저장·대여 풀(로컬 우선, 서버는 L4) | run-state, state-serialization |
| knockout-penalty | 전투 후 자동 부활과 패널티(최대 체력 감소, 낮은 체력, 기본 능력 봉인), 해제 조건 | run-state, knockout |
| run-presentation | 맵·세트 선택·노드 화면, 런 HUD | run-state(이벤트 구독), app-foundation |

### L3 메타·콘텐츠 (M3)

| 모듈 ID | 책임 | 의존 |
|---|---|---|
| meta-progression | 해금(장비·카드·스테이지·캐릭터), 해금 조건 판정, 프로필 저장 | run-state, state-serialization |
| content-pipeline | 스프레드시트 → CSV → Godot 리소스 변환, 데이터 검증 | data-defs |
| balance-sim | AI 조작 주체로 헤드리스 대량 시뮬레이션, 지표 집계(CI 전용) | controller-slots, run-state |
| audio | 효과음·음악 재생, 이벤트 연동(버스 구성은 app-foundation) | command-event(이벤트 구독), app-foundation |

### L4 멀티·레이드 (M4, M5)

| 모듈 ID | 책임 | 의존 |
|---|---|---|
| net-session | 협동 세션: 로비, 명령 동기화(ADR-004), 재접속, 비동기 검증 | controller-slots, command-event, state-serialization |
| backend-services | 교대 노드 기록 저장·조회(ADR-006), 필요 시 레이드 매칭 | trace-records |
| deck-archive | 런 종료 덱 저장(덱 9장 + 보관함 + 장비) | run-state |
| raid-mode | 레이드 규칙별 편성, N인 보스전, 강화 비적용 규칙 | deck-archive, L1 전체 |

### L5 플랫폼·출시 (M6)

| 모듈 ID | 책임 | 의존 |
|---|---|---|
| options-ui | 옵션 화면: 해상도·음량·키 재설정·접근성(연출 배속·생략 포함) | app-foundation |
| translation | 추가 언어 번역 작업과 검수 | app-foundation |
| platform-steam | 업적, 클라우드 저장, Steam 네트워킹 연동 | net-session, meta-progression |
| build-release | Windows 빌드 내보내기, 버전 태깅, 배포 절차 | test-harness |

## 4. 마일스톤

| 마일스톤 | 목표(플레이 가능한 결과물) | 포함 모듈 |
|---|---|---|
| M0 | 테스트가 돌고, 타이틀에서 빈 게임 화면으로 오가는 기반 | L0 전체 |
| M1a | 글자와 사각형만으로 전투 1회가 끝까지 돌아감 | L1 중 M1a 표기 모듈 |
| M1b | 부위·속성치·상태 효과·연출·보상 화면을 갖춘 전투. 아군 3명 × 9장, 적 2종(하나는 부위 2개), 속성치 1종 | L1 중 M1b 표기 모듈, reward(대역) |
| M2 | 1막 런(노드 세트 3개 + 보스), 중간 저장 | L2 전체 |
| M3 | 전체 런, 메타 해금, 콘텐츠 파이프라인, 밸런스 시뮬레이션 | L3 전체 |
| M4 | 협동 멀티 런(최대 3인), 교대 노드 기록 공유 | net-session, backend-services |
| M5 | 레이드 시제품 | deck-archive, raid-mode |
| M6 | 출시 준비 | L5 전체 |

### M0 구현 순서

1. repo-setup
2. test-harness
3. app-foundation ∥ (rng, data-defs, command-event) — 화면·환경 쪽과 로직 쪽은 서로 의존하지 않으므로 두 사람이 나눠 병행 가능
4. state-serialization, controller-slots
5. debug-tools

## 5. 주요 기술 결정 (ADR 작성 대상)

| 번호 | 결정 사항 | 결정 시점 |
|---|---|---|
| ADR-001 | 로직 수치는 정수 기반, float 금지 범위, 로직 계층 금지 API 목록 | M0 |
| ADR-002 | 데이터 형식: .tres 기본, CSV 변환 도입 시점 | M0 |
| ADR-003 | 트리거 처리 순서와 연쇄 종료 조건(trigger-pipeline 명세로 확정) | M1a 착수 전 |
| ADR-004 | 멀티 동기화 방식(락스텝 / 호스트 중계)과 네트워크 계층(Steam / ENet) | M1a 종료 전(명령 형식에 영향) |
| ADR-005 | 저장 형식과 마이그레이션 정책 | M2 착수 전 |
| ADR-006 | 교대 노드 기록 저장소: 자체 서버 / Steam 리더보드 UGC 첨부 | M3 |

## 6. 기획 측 확인 필요

- 지원 언어 범위와 입력 장치(마우스 전용 / 패드 지원). 틀은 M0에서 갖추므로 결정이 늦어도 피해는 작지만, combat-ui 설계 전(M1a 중)에 정하는 것이 좋음.

## 7. 변경 이력

- **v0.2 (2026-12-01)**
  - app-foundation을 L0에 신설(해상도·오디오 버스·입력 행동·번역 표·UI 테마·설정 저장·씬 전환의 틀). 기존 settings-input은 options-ui로, localization은 translation으로 축소해 L5에 남김.
  - 문장 조립 규칙(3.2) 추가.
  - trigger-pipeline 신설로 card-resolution ↔ status-system 순환 제거. ADR-003을 이 모듈 명세로 확정.
  - reward를 L2로 이동(M1b는 대역 사용).
  - 누락 모듈 추가: trigger-pipeline, item-effects, character-kit, knockout(L1 판정), knockout-penalty(L2 패널티). app-shell은 app-foundation에 통합.
  - 결정론 대책을 설계 원칙에 포함(금지 API, 리플레이 해시 테스트).
  - M1을 M1a/M1b로 분할.
  - ADR-004 결정 시점을 M1a 종료 전으로, ADR-006에 Steam 리더보드 UGC 방안 추가.
- **v0.1 (2026-12-01)** 초안.
