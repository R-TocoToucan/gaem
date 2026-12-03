# ADR-005: Save format, versioning, and state hashing

- Status: Accepted
- Date: 2026-12-03
- Related: spec/architecture.md section 1 principle 5, ADR-001, ADR-002, spec/m0-state-serialization.md, spec/m0-rng.md section 8

## Context

Run saves, mid-run suspend, replays, and swap-node records all store core state. Three facts constrain the format (all verified on Godot 4.7.2):

- Godot's `JSON.parse_string` returns every number as a float. RNG state uses full 64-bit integers, which floats cannot hold exactly, so JSON round trips corrupt state.
- `var_to_bytes` / `bytes_to_var` round-trips `int` (full 64-bit), `String`, `StringName`, `bool`, `Array`, and `Dictionary` exactly. `bytes_to_var` refuses to build objects, so a save or a swap record from another player cannot inject code.
- `var_to_bytes` keeps dictionary insertion order, so the same data inserted in a different order gives different bytes.

Swap-node records will come from other players' machines (M4), so loading must be safe against crafted files.

## Decision

### 1. Plain data only

Every saveable piece of core state converts to and from plain data: `int`, `bool`, `String`, `StringName`, `Array`, and `Dictionary` with `String`/`StringName`/`int` keys, nested (the existing `PlainData` rule). No objects, no floats. Content is referenced by ID (ADR-002).

### 2. File format

- Binary: a fixed header followed by `var_to_bytes` of a plain-data envelope.
- Header: 4-byte magic `GAEM`, then the format version of the header itself (int). The envelope holds `kind` (e.g. `"run"`), `version` (int, per kind), `game_version` (string, informational), and `data`.
- Loading uses `bytes_to_var` only (never the `_with_objects` variants), then checks the result is plain data before use.
- Saves are not meant to be human-readable. A debug export to JSON exists for inspection only and is never read back.

### 3. Writing safely

Write to `<name>.tmp`, then replace the real file; keep the previous file as `<name>.bak`. A crash mid-write leaves either the old or the new save, never a broken one. Loading falls back to `.bak` if the main file fails validation.

### 4. Versioning and migration

- Each `kind` has a current version and a chain of migration functions, one per step (`v1 → v2`, `v2 → v3`, ...), applied in order on load.
- A save with a newer version than the game knows is refused with a clear error, never guessed at.
- Retired content IDs (ADR-002) are handled by migrations, not by silently dropping data.
- Settings are not part of this format (they stay in `ConfigFile`, see app-foundation).

### 5. State hash

- `StateHash` gives a SHA-256 hex string of plain data after canonicalization: dictionary keys sorted (as `String`) at every level, then `var_to_bytes`. Insertion order no longer matters; values and types still do (`1` and `"1"` hash differently).
- Uses Godot's `HashingContext`, which is deterministic. The built-in `hash()` stays forbidden in core (ADR-001).
- Replay checks compare hashes, not whole states.

## Consequences

- Exact integer round trips and safety against crafted files, at the cost of saves that cannot be opened in a text editor (the debug export covers inspection).
- Every saveable class needs `to_dict` / `from_dict`. The command and RNG modules already follow this shape.
- Migration code accumulates per version; it is the price of never breaking old saves.
