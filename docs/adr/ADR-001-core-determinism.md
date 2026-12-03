# ADR-001: Determinism rules for the core layer

- Status: Accepted
- Date: 2026-12-02
- Related: spec/architecture.md section 1 principle 2 (determinism), spec/m0-rng.md

## Context

Multiplayer sync, replays, swap-node records, and balance simulation all assume "same seed + same command sequence = same result". This must hold regardless of PC, OS, run count, or presentation speed. The usual ways to break it are floating-point error, the engine's global RNG, time/frame dependence, and node-tree or signal ordering.

## Decision

### 1. Scope

Every script under `core/`. `app/` and `presentation/` are exempt (they may use presentation RNG, time, and floats freely).

### 2. Numbers

- Logic values are `int` only. Express ratios as integer numerator/denominator or as per-mille (1/1000) integers.
- Use integer division and state the rounding mode (floor by default) in the function's comment.
- Do not use `float`, `Vector2`, `Vector3`, or other float-based types in logic state or calculations.
- 64-bit integer multiplication wraps around as two's complement (verified on Godot 4.7.2). Rely on wraparound only where intended, such as RNG.
- `>>` on negative values sign-extends. For a logical shift, mask after shifting.

### 3. Forbidden APIs (inside core)

| Category | Forbidden | Use instead |
| --- | --- | --- |
| Nodes and scenes | Extending or instantiating `Node` and subclasses, `get_tree()`, `SceneTree` | `RefCounted`-based classes |
| Signals | `signal` declarations, `connect`, `emit_signal` | Events from the command-event module |
| Global RNG | `randi`, `randf`, `randi_range`, `randf_range`, `randomize`, `seed`, `RandomNumberGenerator` | Streams from the rng module |
| Time | `Time`, `OS.get_ticks_*`, `OS.get_unix_time*`, `Engine.get_frames_*`, `_process`, `_physics_process`, `await` | Progress by round and by command |
| Non-deterministic hashing | `hash()`, sorting or branching on object IDs (`get_instance_id`) | Compare fixed IDs |
| Floats | `float` declarations, float-literal arithmetic | Integers |

### 4. Data structures

- Where iteration order affects results, use only `Array` or insertion-ordered `Dictionary`. When sorting is needed, sort by fixed ID.
- Every sort specifies its tie-breakers (for example: speed → ally first → slot number).
- Never sort `StringName` values directly: their `<` compares internal pointers, not text, so the order changes between runs. Convert to `String` (or sort by an integer key) first.

### 5. Enforcement

- `tools/check-core.ps1` (Windows) and a CI step scan `core/` for forbidden patterns. Any hit fails.
- Comment lines are skipped. For a false positive, append `# core-allow: <reason>` to the line and have it reviewed in the PR.
- The replay-hash test is added to CI by state-serialization.

## Consequences

- Core code cannot use Godot conveniences (signals, timers, built-in RNG), so it is somewhat longer.
- In exchange, all of core is testable headless without nodes, and identical input gives identical results everywhere.
- Introducing these rules later would mean re-reviewing all existing logic, so they were fixed before the first core module (rng).
