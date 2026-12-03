# Spec: state-serialization (M0-4)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2. Requires: rng, data-defs, command-event (done). Rules: ADR-001, ADR-002, ADR-005.

## 1. Goal

Give core one way to save, load, version, and fingerprint its state, and prove that the core so far is deterministic end to end: running a game, or saving mid-game and loading, or replaying its commands, all reach the same final state. Real game state (combat, run) does not exist yet; this module provides the frame and proves it on a small test game.

## 2. Deliverables (`core/save/`)

### 2.1 Plain-data rule

- Move `PlainData` from `core/command/` to `core/common/` and use it everywhere (commands, events, saves). Behavior unchanged.

### 2.2 `StateHash`

- `static func of(value: Variant) -> String`: SHA-256 hex of the canonicalized plain data (ADR-005 section 5). Asserts the value is plain data.

### 2.3 `SaveCodec`

| Method | Behavior |
| --- | --- |
| `encode(kind: String, version: int, data: Dictionary) -> PackedByteArray` | Header + envelope bytes (ADR-005 section 2). Asserts `data` is plain |
| `decode(bytes: PackedByteArray) -> SaveResult` | Checks magic, header version, envelope shape, plain data. Never asserts on bad input; returns an error instead |
| `to_debug_json(bytes: PackedByteArray) -> String` | Readable dump for inspection only |

`SaveResult` (RefCounted): `ok: bool`, `error: StringName` (e.g. `&"bad_magic"`, `&"not_plain"`, `&"newer_version"`), `kind`, `version`, `data`.

### 2.4 `Migrations`

- `register(kind: String, from_version: int, step: Callable)`: `step(data: Dictionary) -> Dictionary` upgrades one version.
- `current_version(kind: String) -> int`: highest registered target, or 1 if none.
- `upgrade(result: SaveResult) -> SaveResult`: applies steps in order up to the current version; a missing step or a newer-than-current version gives an error result.
- No real migrations yet; tests register sample ones.

### 2.5 `SaveStore` (file I/O)

- `write(path: String, bytes: PackedByteArray) -> Error`: `.tmp` → replace, previous file kept as `.bak` (ADR-005 section 3).
- `read(path: String) -> SaveResult`: decode + upgrade; if that fails and `.bak` exists, try `.bak` and mark the result `from_backup = true`.
- File I/O lives only here. Codec, migrations, and hashing never touch files.
- Saves go under `user://saves/`; exact file names come with the run save (M2).

### 2.6 Determinism check on a test game

A tiny game in test code only (`tests/support/counter_game.gd`), built from the real modules: an `RngService`, a `CommandProcessor`, and a state of a few integers. Commands: `add` (adds a random amount from the combat stream), `shuffle` (shuffles an int array with the shuffle stream). Its `to_dict` / `from_dict` cover its integers, the RNG state, and both logs.

### 2.7 Tests

Foundation module, so thorough testing applies (CLAUDE.md).

- `tests/unit/test_state_hash.gd`: same data in different key order → same hash; different value or type (`1` vs `"1"`, `String` vs `StringName`) → different hash; nested dictionaries canonicalized; non-plain input asserts.
- `tests/unit/test_save_codec.gd`: round trip keeps 64-bit ints (including the RNG reference state) and `StringName` exactly; bad magic, truncated bytes, non-plain payload, and a crafted object payload all return error results, never crash.
- `tests/unit/test_migrations.gd`: v1 → v3 through two steps; missing step → error; newer version → `newer_version` error.
- `tests/unit/test_save_store.gd` (temp folder): write then read; second write leaves `.bak` with the first content; corrupt main file falls back to `.bak`.
- `tests/integration/test_determinism.gd` (the CI replay-hash gate from ADR-001 section 5):
  1. Run the test game for N commands → hash A.
  2. Run it for N/2, save to bytes, load into a fresh game, run the rest → hash B.
  3. Feed the first run's `external_to_array()` into a fresh game → hash C.
  4. A == B == C.

## 3. Completion criteria

1. All tests in 2.7 pass.
2. The determinism test fails if the test game is changed to use `randi()` instead of its stream (check once, then revert).
3. `tools/lint.ps1` (including the core check) passes.
4. CI passes on the PR.
5. ADR-005 status changed to "Accepted"; spec/m0-rng.md section 8 follow-up marked resolved; docs/MAP.md updated.

## 4. Out of scope

Real run and combat state (M1a, M2), save slots and UI, cloud saves (platform-steam), swap-node record format (trace-records), compression and encryption.

## 5. Boundaries

- **Always:** plain data only; file I/O only in `SaveStore`; `bytes_to_var` only (never the `_with_objects` variants).
- **Ask first:** changing the header or envelope fields, adding compression.
- **Never:** JSON for anything that is read back; floats in saved data.

## 6. Work breakdown

1. Move `PlainData` to `core/common/`
2. `StateHash` + tests
3. `SaveCodec`, `SaveResult` + tests
4. `Migrations` + tests
5. `SaveStore` + tests
6. Test game + determinism test
7. ADR-005 accepted, rng follow-up resolved, MAP.md

## 7. Impact

- Every later saveable state (combat, run, meta, swap records) implements `to_dict` / `from_dict` and goes through this codec.
- The determinism test becomes the guard for ADR-001: any later change that breaks determinism in the modules it covers fails CI immediately. Each later milestone extends the test game or replaces it with real state.
