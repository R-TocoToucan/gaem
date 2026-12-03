# Spec: controller-slots (M0-4)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2. Requires: command-event (done). Rules: ADR-001.

## 1. Goal

Decide who acts for each character slot (the local player, an AI, or a remote player) without the rest of core caring. Core asks "slot N must decide"; the slot's controller answers with a command. Single player, co-op, one player running several characters, and bots then all use the same path.

## 2. Deliverables (`core/control/`)

### 2.1 Slot table

`SlotTable` (RefCounted):

| Member | Behavior |
| --- | --- |
| `set_slot(slot: int, kind: StringName, player: int) -> void` | `kind` is `&"local"`, `&"ai"`, or `&"remote"`. `player` is the controlling player's number (0 in single player) |
| `kind_of(slot) -> StringName`, `player_of(slot) -> int` | Assert the slot exists |
| `slots() -> Array[int]` | All slots, ascending |
| `slots_of_player(player: int) -> Array[int]` | Slots one player controls (one player may hold several) |
| `to_dict()` / `load_dict(d)` | Plain data; part of run state later |

- Any number of slots. Nothing assumes 3.
- Kind names are constants in one place (`ControllerKinds`).

### 2.2 Decisions

- Core announces a pending decision with the event `&"control.decision_needed"`, payload `{slot: int}`. Turn order (M1a) emits it; in this work only tests do.
- `ControllerHub` (RefCounted) subscribes to the processor's event bus, and for each `decision_needed` calls the slot's controller.

### 2.3 Controllers

Base `Controller` (RefCounted): `func on_decision_needed(slot: int, hub: ControllerHub) -> void`.

| Controller | Behavior on a decision |
| --- | --- |
| `LocalController` | Adds the slot to `hub.awaiting_local()`. The UI reads that list and later calls `hub.submit_local(cmd)` |
| `AiController` | Calls its `decide(slot) -> GameCommand` and submits the result right away. This work ships only a test AI; real bot logic comes with balance-sim and raids |
| `RemoteController` | Does nothing; the network layer (M4) calls `hub.submit_remote(player, cmd)` when a command arrives |

### 2.4 Authority check

- `hub.submit_local(cmd)` accepts the command only if `cmd.slot` is a `local` slot of the local player; `hub.submit_remote(player, cmd)` only if that player controls `cmd.slot` and the slot is `remote`. AI submissions are always for the AI's own slot.
- A command that fails the check is not submitted to the processor and the call returns `false`. (It never reaches core, so it does not appear in the command log.)
- Accepted commands go to the processor as ordinary external commands, so they are recorded and replay without any controllers attached (command-event spec 2.5).

### 2.5 Determinism note

AI decisions are recorded as commands, so replays never re-run the AI. The AI still must not use engine RNG (ADR-001) so that balance simulation (M3) is reproducible. If an AI needs randomness, it gets a new RNG stream ID; adding that stream is an "ask first" change under the rng spec and is not part of this work.

### 2.6 Tests

Foundation module, thorough.

- `tests/unit/test_controller_slots.gd`:
  1. Slot table with 5 slots: kinds, players, `slots_of_player` for a player holding two slots; `to_dict` / `load_dict` round trip.
  2. A `decision_needed` for an AI slot makes the test AI submit a command that the processor runs.
  3. A `decision_needed` for a local slot puts it in `awaiting_local()`; `submit_local` for it is accepted and removes it from the list.
  4. `submit_local` for an AI or remote slot, or another player's slot, returns `false` and nothing is logged.
  5. `submit_remote` accepted only for the right player and a remote slot.
  6. Replay: the external command log from a mixed local/AI/remote run, fed into a fresh processor with no hub, gives the same event log.

## 3. Completion criteria

1. Tests in 2.6 pass.
2. `tools/lint.ps1` (including the core check) passes.
3. CI passes on the PR.
4. docs/MAP.md updated.

## 4. Out of scope

Turn order (M1a), real bot AI, network transport and lobby (M4), the combat UI that reads `awaiting_local()` (combat-ui, M1a).

## 5. Boundaries

- **Always:** follow ADR-001; never assume a slot count.
- **Ask first:** new controller kinds, a new RNG stream for AI.
- **Never:** let a controller change core state directly; everything goes through commands.

## 6. Work breakdown

1. `SlotTable`, `ControllerKinds` + tests
2. `Controller`, `LocalController`, `AiController`, `RemoteController`, `ControllerHub` + routing and authority tests
3. Replay test, MAP.md

## 7. Impact

- Turn order (M1a) only emits `decision_needed`; it never knows whether a person, a bot, or a remote player answers.
- Co-op (M4) plugs in by filling `RemoteController` and the network calls; no combat code changes.
- Raids with fewer players than characters set several slots to one player or to AI.
