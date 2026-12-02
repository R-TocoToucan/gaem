# Spec: rng (M0-3)

> 상태: 구현 완료(PR 검토 대기). 상위 문서: spec/architecture.md v0.2. 선행: test-harness(완료). 규칙: docs/adr/ADR-001-core-determinism.md.

## 1. 목적

런 시드 하나에서 용도별로 독립된 난수 스트림을 만들고, 그 상태를 저장·복원한다. 같은 시드면 어느 PC·엔진 패치에서든 같은 수열이 나와야 한다. 맵, 전투, 보상, 이벤트, 셔플이 서로의 난수를 소비하지 않게 분리해서, 한쪽 콘텐츠를 바꿔도 다른 쪽 결과가 흔들리지 않게 한다.

## 2. 산출물

### 2.1 알고리즘

- PCG32(64비트 상태, 32비트 출력, XSH-RR)를 GDScript 정수 연산으로 직접 구현함.
- Godot 내장 `RandomNumberGenerator`를 쓰지 않는 이유: 내부 알고리즘이 엔진 버전에 묶여 있어, 엔진 업데이트 후 저장 파일·리플레이 재현이 깨질 위험이 있음. 직접 구현하면 엔진과 무관하게 수열이 고정됨.
- 기준 수열로 검증: 초기 상태 42, 스트림 54일 때 첫 6개 출력 `0xa15c02b7 0x7b47f409 0xba1d3330 0x83d2f293 0xbfa4784b 0xcbed606e`(PCG 공식 예제와 동일, 사전 확인함).

### 2.2 스트림

- 스트림은 고정 정수 ID로 구분: 맵 1, 전투 2, 보상 3, 이벤트 4, 셔플 5.
- ID는 한번 정하면 바꾸지 않음. 새 용도는 다음 번호로 추가.
- 각 스트림은 같은 런 시드 + 자기 ID를 PCG 스트림 선택값으로 써서 초기화함. 스트림끼리 수열이 겹치지 않고, 생성 순서와 무관하게 같은 결과가 나옴.
- 연출용 난수는 이 모듈 대상이 아님(presentation에서 엔진 난수 사용).

### 2.3 API (`core/rng/`)

`RngStream` (RefCounted)

| 메서드 | 동작 |
| --- | --- |
| `next_u32() -> int` | 0 이상 2^32 미만 |
| `range_int(lo: int, hi: int) -> int` | lo 이상 hi 이하. 치우침 없는 거절 표본 추출 |
| `chance(num: int, den: int) -> bool` | num/den 확률 |
| `pick_index(size: int) -> int` | 0 이상 size 미만 |
| `weighted_index(weights: PackedInt64Array) -> int` | 정수 가중치 비례 선택. 가중치 0은 선택 안 됨 |
| `shuffle(items: Array) -> void` | 피셔–예이츠, 제자리 섞기 |
| `get_state() -> Dictionary` / `set_state(d: Dictionary) -> void` | 상태 저장·복원 |

`RngService` (RefCounted)

| 메서드 | 동작 |
| --- | --- |
| `_init(run_seed: int)` | 런 시드로 초기화 |
| `stream(id: int) -> RngStream` | 해당 스트림(처음 요청 시 생성) |
| `save_state() -> Dictionary` / `load_state(d: Dictionary) -> void` | 시드 + 생성된 모든 스트림 상태 |

- 잘못된 인자(lo > hi, size ≤ 0, den ≤ 0, 가중치 합 0, 음수 가중치)는 `assert`로 실패시킴. 조용히 넘기지 않음.
- 스트림 ID 상수는 `RngStreams` 같은 한 곳에 모음. 코드 곳곳에 숫자를 쓰지 않음.
- 저장 형식에 `version: 1` 필드 포함.

### 2.4 core 규칙 검사 도구 (ADR-001 5절)

- `tools/check-core.ps1`: `core/`의 금지 패턴(ADR-001 3절) 문자열 검사, 주석 줄과 `# core-allow:` 줄 제외. 위반 시 파일·줄 출력 후 종료 코드 1.
- CI에 같은 검사를 Bash로 추가.
- `tools/lint.ps1`에서도 호출해 로컬 린트 한 번으로 함께 확인.

### 2.5 테스트 (`tests/unit/test_rng.gd`)

1. 기준 수열(2.1) 일치.
2. 같은 시드 → 같은 수열, 다른 시드 → 다른 수열.
3. 스트림 독립성: 전투 스트림을 많이 뽑아도 보상 스트림 수열은 그대로.
4. 생성 순서 무관: 스트림을 3→1 순으로 만들든 1→3 순으로 만들든 각 수열 동일.
5. 저장·복원: 중간 상태를 저장하고 더 뽑은 뒤 복원하면 같은 값이 다시 나옴(서비스·스트림 둘 다).
6. `range_int` 경계값 포함, 범위 밖 값 없음(1만 회).
7. `weighted_index`: 가중치 0인 항목 미선택, 큰 표본에서 비율 근사(허용 오차 명시).
8. `shuffle`: 원소 집합 보존, 같은 시드면 같은 결과.
9. 잘못된 인자에 대한 실패 확인은 GUT에서 assert 검사가 어려우면 생략하고 주석으로 사유 기록.

## 3. 완료 기준

1. 2.5의 테스트가 `tools/test.ps1 -File tests/unit/test_rng.gd`로 통과.
2. `tools/check-core.ps1`이 현재 core에서 통과하고, 일부러 `randi()`를 넣으면 실패(확인 후 제거).
3. `tools/lint.ps1` 통과.
4. PR에서 CI(테스트·린트·core 검사) 통과.
5. ADR-001 상태를 "채택"으로 변경.

## 4. 범위 밖

시드 문자열 표시·입력 형식(UI 단계), 연출용 난수, 상태 직렬화 공통 틀(state-serialization), 리플레이 해시 테스트.

## 5. 작업 경계

- **항상:** ADR-001 준수, 정적 타입, 스트림 ID는 상수로.
- **먼저 확인:** 알고리즘 변경, 스트림 ID 변경·삭제, 금지 목록 변경.
- **금지:** 엔진 내장 난수 사용, float 사용.

## 6. 작업 분할(예정)

1. `RngStream`(PCG32) + 기준 수열 테스트
2. 정수 범위·가중치·셔플 + 테스트
3. `RngService`, 스트림 ID 상수, 저장·복원 + 테스트
4. `tools/check-core.ps1`, CI·lint 연결
5. MAP.md 반영, ADR-001 채택 처리

## 7. 영향

- 맵 생성, 셔플, 보상, 이벤트, 적 행동 등 난수를 쓰는 모든 로직이 이 API를 거침.
- 알고리즘이나 스트림 ID를 나중에 바꾸면 기존 저장 파일·리플레이·교대 노드 기록이 재현되지 않음. 그래서 지금 고정하고 변경을 "먼저 확인" 대상으로 둠.

## 8. 후속 과제

- **저장 형식의 정수 보존:** Godot의 JSON은 숫자를 실수로 읽음. 저장 데이터를 JSON으로 쓰면 상태값(64비트 정수)이 손상되고 형식 검사도 실패함. state-serialization에서 정수를 보존하는 저장 방식(`var_to_str`/`str_to_var`, 또는 정수를 문자열로 저장)을 정할 것.
