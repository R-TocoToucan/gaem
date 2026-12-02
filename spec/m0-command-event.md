# Spec: command-event (M0-3)

> Status: Done. Parent: spec/architecture.md v0.2. Requires: test-harness (done). Rules: docs/adr/ADR-001-core-determinism.md.

## 1. Goal

Build the only channel between core and the outside world (input, presentation, network, AI).

- **Command:** the outside asks core "I want to do this". E.g. play a card, end the round.
- **Event:** core announces "this happened". E.g. damage dealt, card drawn.

Core only takes commands and only emits events. Presentation only watches events. So the same seed + the same command sequence gives the same event sequence, and saving the command sequence gives replays, multiplayer sync, and bug reproduction.

## 2. Deliverables (`core/command/`)

### 2.1 Commands

- Base class `GameCommand` (RefCounted): `type: StringName`, `slot: int` (the character slot that issued it), `payload: Dictionary`.
- `slot` keeps the party size open. Who controls a slot (local, AI, remote) is decided by controller-slots; this module only carries the number.
- `to_dict() -> Dictionary` / `static from_dict(d) -> GameCommand`: for replay and network transfer.
- Command type names are fixed strings of the form `"area.action"` (e.g. `&"debug.echo"`), kept as constants in one place.

### 2.2 Events

- Base class `GameEvent` (RefCounted): `type: StringName`, `seq: int` (position in the log), `cmd_index: int` (the command that produced it), `payload: Dictionary`.
- `to_dict()` / `from_dict()`.
- Payloads hold only int, string, bool, array, and dictionary (ADR-001: no floats). No object references; presentation looks targets up by ID.

### 2.3 Processor

- `CommandProcessor` (RefCounted):
  - `register(type: StringName, handler: Callable)`: register a handler per command type. Registering the same type twice fails an assert.
  - `submit(cmd: GameCommand)`: enqueue.
  - `process_pending() -> int`: process the queue in submit order and return how many commands ran.
- Handler signature: `func(cmd: GameCommand, ctx: CommandContext) -> void`. Emit events with `ctx.emit_event(type, payload)`.
- **Rejection:** when a handler calls `ctx.reject(reason: StringName)`, only a single `&"command.rejected"` event remains. Invalid input (e.g. a command that arrived late in multiplayer) is a normal case, so it is a rejection, not an assert.
- **Validate first, then mutate:** a handler checks every condition before changing state, and rejects only during that check. Calling `reject` after emitting any event (i.e. after state started changing) fails an assert. This prevents dropping the events while the state they describe has already changed.
- Commands of an unregistered type are rejected too (`&"unknown_command"`).
- Commands submitted during processing (by a handler or a listener) run in order after the current command finishes. They never interrupt it.
- Events produced while processing one command are held, then appended to the log and delivered to listeners in order when that command finishes, so listeners never see half-changed state.

### 2.4 Event subscription

- `EventBus` (RefCounted): `subscribe(listener: Callable)`, `unsubscribe(listener: Callable)`.
- Listeners receive events one at a time via `listener.call(event)`.
- Implemented as a Callable list, not signals (ADR-001: no signals in core). Call order is subscription order.
- Listeners (presentation, debug tools) must not affect core results. Listeners never change core state directly; to change it, they submit a command.

### 2.5 Logs

- `CommandLog`: every processed command (rejected ones included), in order. `to_array() -> Array[Dictionary]`.
- `EventLog`: every logged event, in order. `seq` starts at 0 and increases by 1. `to_array()`.
- Feeding the same command sequence into a new processor must give the same event log (the basis of replay). Hash comparison is added by state-serialization.
- **Derived vs. external commands:** a command submitted by a handler is marked derived. On replay the handler creates it again, so it is left out of replay input. Commands from outside handlers (input, network, AI, listeners) are external and are always recorded. Replay feeds `external_to_array()` back in with no listeners attached.
- Log size limits and trimming are out of scope (a per-combat clearing policy is decided in M1a).

### 2.6 Test-only commands

- Real game commands start in M1a. This work registers only `&"debug.echo"` (emits its payload as an event) and `&"debug.fail"` (always rejects), inside test code, to check the flow. Not in game code.

### 2.7 Test tooling fix (follow-up from rng)

- `tools/test.ps1`: if any `.gd` file is newer than the class cache, or a declared `class_name` is missing from it, run `--import` once automatically. This removes test failures right after pulling a branch that adds new classes.

### 2.8 Tests (`tests/unit/test_command_event.gd`)

1. Submit 3 commands → check processing order, `cmd_index`, and event `seq` order.
2. A rejected command leaves exactly one `command.rejected` event.
3. An unregistered command is rejected with reason `unknown_command`.
4. A command submitted inside a handler runs after the current command finishes.
5. Listeners receive events in order after the command finishes, and stop receiving after unsubscribing.
6. Commands submitted by listeners follow the same rules.
7. Replay: feeding the same command log into a new processor gives the same event log (`to_array()` comparison).
8. `to_dict()` → `from_dict()` round trip keeps command and event contents identical.

## 3. Completion criteria

1. `tools/test.ps1 -File tests/unit/test_command_event.gd` passes.
2. With a new `class_name` added and `.godot/` left in place, `tools/test.ps1` passes with no manual import.
3. `tools/lint.ps1` (including the core check) passes.
4. CI passes on the PR.

## 4. Out of scope

Real game command and event types (M1a), controller hookup (controller-slots), save file format (state-serialization), event log UI (debug-tools), network transfer (M4).

## 5. Boundaries

- **Always:** follow ADR-001. Command and event type names as constants.
- **Ask first:** changing the ordering rules (2.3), changing allowed payload types.
- **Never:** use signals in core; let listeners modify core state directly.

## 6. Work breakdown

1. `GameCommand`, `GameEvent`, serialization + round-trip tests
2. `CommandProcessor`, `CommandContext`, rejection and queue rules + tests
3. `EventBus`, `CommandLog`, `EventLog` + subscription and replay tests
4. `tools/test.ps1` cache detection fix
5. Update MAP.md

## 7. Impact

- From M1a, every game action (play card, end turn, choose target) is a command handler and every result is an event.
- Presentation only subscribes to these events, so turning presentation off or speeding it up never changes results.
- The ordering rules (2.3) are a precondition for replay and multiplayer sync; changing them later breaks reproduction of existing records.
