# Spec: debug-tools (M0-5)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2. Requires: command-event, state-serialization, rng (done). Last M0 module.

## 1. Goal

Give developers three tools that make the deterministic core useful while building M1a and later:

1. **Event log viewer:** see what core just did, in order.
2. **Replay files:** save "seed + external commands" from any session and re-run it exactly, to reproduce a bug.
3. **Developer console:** type commands to inspect state or trigger debug actions.

There is no real game session yet, so the tools work against small interfaces any session can provide. M1a plugs combat into them.

## 2. Deliverables

### 2.1 Session interface (`core/debug/debuggable_session.gd`)

What a session exposes to the tools. Core-side, ADR-001 applies.

`DebuggableSession` (RefCounted, base class):

| Member | Purpose |
| --- | --- |
| `func run_seed() -> int` | The seed the session started with |
| `func processor() -> CommandProcessor` | For logs, the event bus, and submitting debug commands |
| `func state_hash() -> String` | `StateHash` of the session's state |

The test game (`tests/support/counter_game.gd`) implements it, so all tools are tested without combat.

### 2.2 Replay files (`core/debug/replay_file.gd`)

`ReplayFile` (RefCounted, static functions):

| Function | Behavior |
| --- | --- |
| `to_bytes(session) -> PackedByteArray` | `SaveCodec` envelope, kind `"replay"`, version 1, data `{seed, commands: external_to_array(), final_hash}` |
| `from_bytes(bytes) -> SaveResult` | Decode and check the shape |
| `replay(result, factory: Callable) -> Dictionary` | `factory(seed) -> DebuggableSession` builds a fresh session; feed the commands; return `{ok, final_hash, matches}` where `matches` compares to the recorded hash |

- Files are written with `SaveStore` under `user://replays/`.
- `matches = false` is the signal that determinism broke: same input, different result.

### 2.3 Developer console (`presentation/debug/`)

- A console overlay scene with an input line and an output area, toggled by the new input action `debug_console` (default key: backquote `` ` ``).
- Commands are registered by name: `DebugConsole.register(name: String, help: String, handler: Callable)`. Handler signature `func(args: PackedStringArray) -> String` (the string is printed).
- Built-in commands:

| Command | Does |
| --- | --- |
| `help` | Lists commands |
| `seed` | Prints the session seed |
| `hash` | Prints the current state hash |
| `events [n]` | Prints the last n events (default 20) as `seq type payload` |
| `replay_save <name>` | Writes `user://replays/<name>.replay` |
| `replay_check <name>` | Re-runs a replay file and prints whether the hash matches |

- Console commands never change core state directly. A console command that should change the game submits a `GameCommand` through the session's processor (like any other input). Gameplay debug commands (give card, set HP) are added by their modules from M1a.

### 2.4 Event log viewer

- Part of the console overlay: a second tab or panel listing events live as they are logged (subscribes to the bus), newest at the bottom, capped at the last 200 lines, with a text filter on event type.

### 2.5 Debug-only and language rules

- The overlay is created only when `OS.is_debug_build()` is true (editor runs and debug exports). Release exports never create it.
- Debug UI is not player-facing, so it uses plain English literals instead of string-table keys. This is the only exception to the "no literal text" rule, and it applies only under `presentation/debug/`.

### 2.6 Wiring

- `Router` (app-foundation) gets one call to attach the overlay above the current screen in debug builds.
- The empty game screen has no session yet, so the console runs with "no session" and session-dependent commands print `no session`. M1a gives the combat screen a session.

### 2.7 Tests

Per CLAUDE.md: foundation logic tested, UI not tested.

- `tests/unit/test_replay_file.gd`: round trip through bytes; replaying the test game's file gives `matches = true`; tampering with one command gives `matches = false`; a non-replay save is rejected.
- `tests/unit/test_debug_console.gd`: argument splitting, unknown command message, `help` lists registered commands, `events 2` returns the last two events. (Test the console's command logic class, not the scene.)

## 3. Completion criteria

1. Tests in 2.7 pass.
2. Manual (Windows): F5 → backquote opens the console; `help` works; `seed` prints `no session`; backquote closes it.
3. `tools/lint.ps1` passes.
4. CI passes on the PR.
5. docs/MAP.md updated; spec/architecture.md M0 marked complete.

## 4. Out of scope

Gameplay debug commands (M1a and later), visual state inspectors, performance overlays, network debugging, recording video.

## 5. Boundaries

- **Always:** console changes to game state go through commands; debug UI only in debug builds.
- **Ask first:** any debug command that bypasses the command processor.
- **Never:** literal English text outside `presentation/debug/`.

## 6. Work breakdown

1. `DebuggableSession`, counter game adopts it
2. `ReplayFile` + tests
3. Console command logic + tests
4. Console and event-log overlay scene, `debug_console` action, `Router` hookup
5. MAP.md, architecture M0 complete; manual check

## 7. Impact

- From M1a on, every bug report can come with a replay file that reproduces it exactly.
- `replay_check` is a quick manual determinism check alongside the CI test.
- Each module can expose its own debug commands without touching the console.
