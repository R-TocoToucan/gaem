# Spec: rng (M0-3)

> Status: Done. Parent: spec/architecture.md v0.2. Requires: test-harness (done). Rules: docs/adr/ADR-001-core-determinism.md.

## 1. Goal

From one run seed, create independent RNG streams per purpose, and save and restore their state. The same seed must give the same sequence on any PC and any engine patch. Map, combat, reward, event, and shuffle never consume each other's randomness, so changing content on one side never shifts results on another.

## 2. Deliverables

### 2.1 Algorithm

- PCG32 (64-bit state, 32-bit output, XSH-RR), implemented directly with GDScript integer arithmetic.
- Why not Godot's `RandomNumberGenerator`: its algorithm is tied to the engine version, so an engine update could break save and replay reproduction. A direct implementation fixes the sequence independent of the engine.
- Reference check: with initial state 42 and stream 54, the first 6 outputs are `0xa15c02b7 0x7b47f409 0xba1d3330 0x83d2f293 0xbfa4784b 0xcbed606e` (matches the official PCG example; verified beforehand).

### 2.2 Streams

- Streams have fixed integer IDs: map 1, combat 2, reward 3, event 4, shuffle 5.
- An ID never changes once assigned. New purposes take the next number.
- Each stream is seeded with the run seed and uses its own ID as the PCG stream selector. Streams never overlap, and creation order does not affect results.
- Presentation randomness is out of scope (presentation uses the engine RNG).

### 2.3 API (`core/rng/`)

`RngStream` (RefCounted)

| Method | Behavior |
| --- | --- |
| `next_u32() -> int` | 0 ≤ result < 2^32 |
| `range_int(lo: int, hi: int) -> int` | lo ≤ result ≤ hi. Unbiased rejection sampling |
| `chance(num: int, den: int) -> bool` | True with probability num/den |
| `pick_index(size: int) -> int` | 0 ≤ result < size |
| `weighted_index(weights: PackedInt64Array) -> int` | Pick in proportion to integer weights. Zero weights are never picked |
| `shuffle(items: Array) -> void` | Fisher–Yates, in place |
| `get_state() -> Dictionary` / `set_state(d: Dictionary) -> void` | Save and restore state |

`RngService` (RefCounted)

| Method | Behavior |
| --- | --- |
| `_init(run_seed: int)` | Initialize with the run seed |
| `stream(id: int) -> RngStream` | The stream for that ID (created on first request) |
| `save_state() -> Dictionary` / `load_state(d: Dictionary) -> void` | Seed + state of every created stream |

- Invalid arguments (lo > hi, size ≤ 0, den ≤ 0, zero total weight, negative weight) fail an `assert`. Never pass silently.
- Stream ID constants live in one place (`RngStreams`). No bare numbers scattered in code.
- The save format includes a `version: 1` field.

### 2.4 Core rule checker (ADR-001 section 5)

- `tools/check-core.ps1`: string scan of `core/` for the forbidden patterns (ADR-001 section 3), skipping comment lines and lines with `# core-allow:`. On a hit, print file and line, exit 1.
- Add the same check to CI in Bash.
- Call it from `tools/lint.ps1` so one local lint run covers it.

### 2.5 Tests (`tests/unit/test_rng.gd`)

1. Matches the reference sequence (2.1).
2. Same seed → same sequence; different seed → different sequence.
3. Stream independence: drawing a lot from combat leaves the reward sequence unchanged.
4. Creation order does not matter: creating streams 3→1 or 1→3 gives the same sequences.
5. Save/restore: save mid-sequence, draw more, restore, and the same values come out again (service and stream).
6. `range_int` includes both bounds and never leaves the range (10,000 draws).
7. `weighted_index`: zero-weight items never picked; ratios approximate weights on a large sample (tolerance stated).
8. `shuffle`: preserves the element set; same seed gives the same result.
9. Failure on invalid arguments: skip if GUT cannot check asserts, and record why in a comment.

## 3. Completion criteria

1. The tests in 2.5 pass with `tools/test.ps1 -File tests/unit/test_rng.gd`.
2. `tools/check-core.ps1` passes on the current core and fails when `randi()` is added (remove it afterwards).
3. `tools/lint.ps1` passes.
4. CI (tests, lint, core check) passes on the PR.
5. ADR-001 status changed to "Accepted".

## 4. Out of scope

Seed string display and input format (UI stage), presentation randomness, the shared serialization framework (state-serialization), replay-hash test.

## 5. Boundaries

- **Always:** follow ADR-001, static typing, stream IDs as constants.
- **Ask first:** changing the algorithm, changing or removing a stream ID, changing the forbidden list.
- **Never:** use the engine's built-in RNG, use floats.

## 6. Work breakdown

1. `RngStream` (PCG32) + reference-sequence test
2. Integer range, weights, shuffle + tests
3. `RngService`, stream ID constants, save/restore + tests
4. `tools/check-core.ps1`, CI and lint hookup
5. Update MAP.md, mark ADR-001 accepted

## 7. Impact

- Every piece of logic that uses randomness (map generation, shuffling, rewards, events, enemy actions) goes through this API.
- Changing the algorithm or stream IDs later breaks reproduction of existing saves, replays, and swap-node records. That is why they are fixed now and changes are "ask first".

## 8. Follow-ups

- **Preserving integers in saves (resolved by ADR-005 / state-serialization: binary `var_to_bytes` format):** Godot's JSON parses numbers as floats. Writing save data as JSON corrupts state values (64-bit integers) and fails type checks. state-serialization must choose an integer-preserving format (`var_to_str`/`str_to_var`, or integers stored as strings).
