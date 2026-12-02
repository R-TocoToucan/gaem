# Spec: command-event (M0-3)

> 상태: 구현 완료(PR 검토 대기). 상위 문서: spec/architecture.md v0.2. 선행: test-harness(완료). 규칙: docs/adr/ADR-001-core-determinism.md.

## 1. 목적

core와 바깥(입력·화면·네트워크·AI)이 주고받는 유일한 통로를 만든다.

- **명령(Command):** 바깥이 core에 "이걸 하고 싶다"고 요청하는 것. 예: 카드 사용, 라운드 종료.
- **이벤트(Event):** core가 "이런 일이 일어났다"고 알리는 것. 예: 피해 발생, 카드 뽑음.

core는 명령만 받고 이벤트만 낸다. 화면은 이벤트만 보고 연출한다. 그래서 같은 시드 + 같은 명령열이면 같은 이벤트열이 나오고, 이 명령열을 저장하면 리플레이·멀티 동기화·버그 재현이 된다.

## 2. 산출물 (`core/command/`)

### 2.1 명령

- 기반 클래스 `GameCommand`(RefCounted): `type: StringName`, `slot: int`(명령을 낸 캐릭터 슬롯), `payload: Dictionary`.
- `slot`은 아군 수를 고정하지 않기 위한 값. 누가 조작하는지(로컬·AI·원격)는 controller-slots가 정하고, 이 모듈은 숫자만 전달함.
- `to_dict() -> Dictionary` / `static from_dict(d) -> GameCommand`: 리플레이·네트워크 전송용.
- 명령 종류 이름은 `"영역.동작"` 형식의 고정 문자열(예: `&"debug.echo"`). 상수로 한 곳에 모음.

### 2.2 이벤트

- 기반 클래스 `GameEvent`(RefCounted): `type: StringName`, `seq: int`(로그 안 순번), `cmd_index: int`(이 이벤트를 만든 명령 번호), `payload: Dictionary`.
- `to_dict()` / `from_dict()`.
- payload에는 정수·문자열·불리언·배열·사전만 넣음(ADR-001: float 금지). 객체 참조를 넣지 않음. 화면은 ID로 대상을 찾음.

### 2.3 처리기

- `CommandProcessor`(RefCounted):
  - `register(type: StringName, handler: Callable)`: 명령 종류별 처리 함수 등록. 같은 종류 중복 등록은 assert 실패.
  - `submit(cmd: GameCommand)`: 대기열에 넣음.
  - `process_pending() -> int`: 대기열을 넣은 순서대로 처리하고 처리한 명령 수를 반환.
- 처리 함수 형식: `func(cmd: GameCommand, ctx: CommandContext) -> void`. 이벤트는 `ctx.emit_event(type, payload)`로 냄.
- **거절:** 처리 함수가 `ctx.reject(reason: StringName)`을 부르면 `&"command.rejected"` 이벤트 하나만 남음. 잘못된 입력(멀티에서 늦게 도착한 명령 등)은 정상 흐름이므로 assert가 아니라 거절로 처리함.
- **검사 먼저, 실행 나중:** 처리 함수는 상태를 바꾸기 전에 모든 조건을 검사하고, 거절은 이 검사 단계에서만 함. 이벤트를 하나라도 낸 뒤(= 상태를 바꾸기 시작한 뒤)에 `reject`를 부르면 assert 실패. 이벤트만 버리고 상태는 바뀐 채로 남는 불일치를 막기 위함.
- 등록되지 않은 종류의 명령도 거절(`&"unknown_command"`).
- 처리 중 새 명령이 들어오면(처리 함수나 구독자가 submit) 현재 명령이 끝난 뒤 순서대로 처리함. 처리 도중 끼어들지 않음.
- 명령 하나를 처리하는 동안 생긴 이벤트는 모아 두었다가, 그 명령이 끝나면 로그에 추가하고 구독자에게 순서대로 전달함. 구독자가 처리 도중의 반쯤 바뀐 상태를 보지 않게 하기 위함.

### 2.4 이벤트 구독

- `EventBus`(RefCounted): `subscribe(listener: Callable)`, `unsubscribe(listener: Callable)`.
- 구독자는 이벤트를 하나씩 `listener.call(event)`로 받음.
- 시그널이 아닌 Callable 목록으로 구현함(ADR-001: core에서 시그널 금지). 호출 순서는 구독 순서.
- 구독자(화면·디버그 도구)의 동작은 core 결과에 영향을 주지 않아야 함. 구독자가 core 상태를 직접 바꾸는 것은 금지, 바꾸려면 명령을 submit.

### 2.5 기록

- `CommandLog`: 처리된 명령(거절 포함)을 순서대로 보관. `to_array() -> Array[Dictionary]`.
- `EventLog`: 로그에 추가된 모든 이벤트를 순서대로 보관. `seq`는 0부터 1씩 증가. `to_array()`.
- 같은 명령열을 새 처리기에 다시 넣으면 같은 이벤트 로그가 나와야 함(리플레이의 기반). 해시 비교는 state-serialization에서 추가.
- **파생 명령과 외부 명령:** 처리 함수가 submit한 명령은 "파생"으로 표시함. 리플레이 때 처리 함수가 다시 만들어 내므로 리플레이 입력에서 뺌. 처리 함수 밖(입력·네트워크·AI·구독자)에서 들어온 명령은 "외부"이며 모두 기록함. 리플레이는 `external_to_array()`를 구독자 없이 다시 넣어서 함.
- 로그 크기 제한·잘라내기는 이번 범위 밖(전투 단위로 비우는 정책은 M1a에서 결정).

### 2.6 테스트용 명령

- 실제 게임 명령은 M1a부터 추가함. 이번에는 처리 흐름 검증용 `&"debug.echo"`(payload를 그대로 이벤트로 냄)와 `&"debug.fail"`(항상 거절)만 테스트 코드 안에 등록함. 게임 코드에는 넣지 않음.

### 2.7 테스트 도구 보완 (rng 작업에서 나온 과제)

- `tools/test.ps1`: 클래스 캐시 파일보다 새로 수정된 `.gd` 파일이 있거나 캐시에 없는 `class_name`이 있으면 자동으로 `--import`를 한 번 실행. 새 클래스가 추가된 브랜치를 받은 직후 테스트가 실패하는 문제를 없애기 위함.

### 2.8 테스트 (`tests/unit/test_command_event.gd`)

1. 명령 3개를 submit → 처리 순서·`cmd_index`·이벤트 `seq` 순서 확인.
2. 거절된 명령은 `command.rejected` 이벤트 1개만 남음.
3. 등록되지 않은 명령은 `unknown_command` 사유로 거절.
4. 처리 함수 안에서 submit한 명령은 현재 명령이 끝난 뒤 처리됨.
5. 구독자는 명령이 끝난 뒤 이벤트를 순서대로 받음. 구독 해제 후에는 받지 않음.
6. 구독자가 submit한 명령도 같은 규칙으로 처리됨.
7. 리플레이: 같은 명령 로그를 새 처리기에 넣으면 이벤트 로그가 같음(`to_array()` 비교).
8. `to_dict()` → `from_dict()` 왕복 시 명령·이벤트 내용 동일.

## 3. 완료 기준

1. `tools/test.ps1 -File tests/unit/test_command_event.gd` 통과.
2. 새 `class_name`이 추가된 상태에서 `.godot/`을 지우지 않고 `tools/test.ps1`을 실행해도 수동 import 없이 통과.
3. `tools/lint.ps1`(core 검사 포함) 통과.
4. PR에서 CI 통과.

## 4. 범위 밖

실제 게임 명령·이벤트 종류(M1a), 조작 주체 연결(controller-slots), 저장 파일 형식(state-serialization), 이벤트 로그 화면(debug-tools), 네트워크 전송(M4).

## 5. 작업 경계

- **항상:** ADR-001 준수. 명령·이벤트 종류 이름은 상수로.
- **먼저 확인:** 처리 순서 규칙(2.3) 변경, payload 허용 타입 변경.
- **금지:** core에서 시그널 사용, 구독자가 core 상태를 직접 수정.

## 6. 작업 분할(예정)

1. `GameCommand`, `GameEvent`, 직렬화 + 왕복 테스트
2. `CommandProcessor`, `CommandContext`, 거절·대기열 규칙 + 테스트
3. `EventBus`, `CommandLog`, `EventLog` + 구독·리플레이 테스트
4. `tools/test.ps1` 캐시 감지 보완
5. MAP.md 반영

## 7. 영향

- M1a부터 모든 게임 동작(카드 사용, 턴 종료, 대상 선택)이 명령 처리 함수로, 모든 결과가 이벤트로 구현됨.
- 화면(presentation)은 이 모듈의 이벤트만 구독하므로, 연출을 끄거나 배속해도 결과가 같음.
- 처리 순서 규칙(2.3)은 리플레이·멀티 동기화의 전제라서, 나중에 바꾸면 기존 기록이 재현되지 않음.
