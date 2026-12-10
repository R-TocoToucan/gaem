# Spec: sample content and encounter data (M1b-1e)

> Status: Draft. Parent: spec/architecture.md v0.3 (M1b-1). Requires: M1b-1a to 1d. Rules: ADR-002.

## 1. Goal

Replace the `test_` placeholders with the sample characters and enemies, and stop hard-coding encounters in code. Sample content is temporary design, not final; numbers are placeholders and are never tested (CLAUDE.md).

The sample content (characters, cards, gauges, statuses, enemies, encounters) is listed in `docs/sample-content.md`. Its section 9 lists cards deferred because they need mechanics that do not exist yet; do not add them.

## 2. Encounter data

- `EncounterDef` (ContentDef, prefix `encounter`): `characters: Array[StringName]`, `enemies: Array[StringName]`. Validation: every ID exists and has the right type.
- Move party and deck building from `TestEncounter` into a helper that takes an `EncounterDef`. Decks are each character's `starter_deck` (new `CharacterDef` field, card IDs, length = `deck_size`).
- The combat screen starts the encounter `encounter.sample_default`; the debug console can start any encounter by ID.
- Delete `core/combat/test_encounter.gd`.

## 3. Tests use fixtures

- Tests must not depend on `data/` content. Put the minimal characters, cards, enemies, and encounter they need in `tests/fixtures/data/` and point `combat_fixture.gd`, `test_card_play.gd`, and `test_combat_state.gd` at them.
- Replay and determinism tests use the fixture encounter.

## 4. Sample content (`data/`)

IDs use the `sample_` prefix.

- 3 characters, each with a 9-card starter deck and a reward pool (`reward_pool: Array[StringName]` on `CharacterDef`, used by the M1b-2 reward screen): chain dealer, taunt deal-tank, imagination psychic.
- 7 enemies: `sample_gray_hound`, `sample_gray_hound_alpha`, `sample_fort_shieldbearer`, `sample_fort_archer`, `sample_twinhead_spider` (2 parts), `sample_ancient_golem` (4 parts), and `sample_psychic_doppelganger` (summoned by the psychic's max event).
- Encounters: `sample_hounds`, `sample_fort`, `sample_spider`, `sample_golem`, and `sample_default`.
- String-table keys for every new name and status.

## 5. Cleanup

Delete `data/{characters,cards,enemies}/test_*`, add their IDs to `data/retired_ids.txt`, update docs/MAP.md.

## 6. Completion criteria

1. Full test suite passes on fixtures; content gate passes on the sample content.
2. Each sample encounter starts from the debug console and plays to a win or loss (quick manual check).
3. Lint and CI pass.

## 7. Boundaries

- **Never:** tests on sample numbers; encounter IDs in code other than the default encounter ID constant.
