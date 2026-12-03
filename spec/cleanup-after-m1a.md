# Spec: cleanup after M1a

> Status: Draft, awaiting review. Scope: remove unused code and duplication found in a review of `main` after M1a. No game behavior changes.

## 1. Goal

M1a is the first milestone where the M0 foundation is used by real code, so this is the first point where "unused" can be judged. Apply the CLAUDE.md code-style rules to what exists: delete code nothing uses, and merge logic that exists twice.

## 2. Changes

### 2.1 Remove unused code

| Item | Why |
| --- | --- |
| `TriggerPipeline.unregister` | Not called anywhere, not even by tests. Statuses with durations (M1b) will add it back with tests |
| `ContentDef.desc_key` | Descriptions are generated from effect data (M1a-4), so per-content description keys are not used. Remove its test |
| `EffectLibrary.has_op` | Same job as the static `EffectLibrary.is_op`. Switch its one test to `is_op` |
| `SaveCodec.to_debug_json` | No console command or tool calls it. Remove it and its tests, and drop the "debug export" sentence from ADR-005 section 2 |

### 2.2 Merge duplicated logic

1. **Content ID shape check.** `Loc._is_content_id` (app) re-implements the ID pattern check from `ContentDef.id_problem`, and `Loc._value_text` builds a throwaway `ContentDef` only to derive a key.
   - Add `static func is_id(value: StringName) -> bool` and `static func name_key_of(id: StringName) -> String` to `ContentDef`.
   - `id_problem` uses `is_id` for the shape part; `name_key()` uses `name_key_of(id)`.
   - `Loc` calls the two static functions and loses its own check.
2. **Test encounter vs. test fixture.** `tests/support/combat_fixture.gd` rebuilds the same three characters and decks that `core/combat/test_encounter.gd` builds.
   - Give `TestEncounter` a `static func party(registry, slots: Array[int]) -> Array[Dictionary]` (characters cycle by slot, as the fixture does now) and have `create_session` use it.
   - `CombatFixture` calls `TestEncounter.party` and `TestEncounter.ENEMIES` instead of its own constants.
   - Deck order may change for fixture-built combats. Update tests only where they asserted a specific card that depended on the old order; property-based assertions must not change.

### 2.3 Keep (reviewed, still needed)

- `SlotTable.slots_of_player`: part of the controller-slots spec for multiplayer (M4), tested.
- `EventLog.load_array`: the test game saves and restores its logs (determinism test).
- `ContentRegistry.is_retired`: used by tests of the retired-ID rule.
- `AttributeDef`, `EquipmentDef`, `RelicDef`: content types for M1b, covered by the content gate.

## 3. Completion criteria

1. Every item in 2.1 and 2.2 done; nothing outside this list changed.
2. Full test suite passes; the replay and determinism tests pass unchanged.
3. `tools/lint.ps1` passes; CI passes on the PR.
4. F5 combat still starts and plays (quick check, no full playtest).

## 4. Boundaries

- **Never:** change game behavior, rename public APIs not listed here, or "improve" code outside this list in the same PR. Note other findings in the PR description instead.
