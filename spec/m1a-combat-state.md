# Spec: combat-state + deck-cycle (M1a-1)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2 (L1). Requires: all of M0. Rules: ADR-001, ADR-002, ADR-005.

## 1. Goal

Model one combat's state and each ally's deck cycle: who is fighting, their HP, shield, energy, and cards in deck, hand, and discard. No round flow yet (turn-order, M1a-2) and no card effects (M1a-3). By the end, a combat can be set up from data, the starting hands drawn, and the state saved, loaded, and hashed.

Design is still open in places, so every number below is data, not code (CLAUDE.md). Gameplay rules here get happy-path tests only, except saving and determinism, which are foundation.

## 2. Rules being modeled (from the design doc)

- Each ally has its own deck of 9 cards, its own HP, and its own energy.
- Hand is kept between rounds. Draw is 1 card per round by default; card effects can add draws to the next round only.
- When the draw pile is empty and a draw is needed, the discard pile is shuffled back in (a "refill"). Character passives may trigger on refill later (character-kit, M1b), so refill is an event.
- Energy does not carry over between rounds.
- Shield is removed at the end of the round (applied by turn-order).
- Enemies are made of parts; each part has its own HP and acts once per round. M1a uses single-part enemies; multi-part rules come with part-system (M1b).

## 3. Deliverables (`core/combat/`)

### 3.1 Rules data

`CombatRules` (extends `ContentDef`, prefix `rules`, a new definition type under ADR-002): `deck_size`, `start_hand`, `hand_limit`, `draw_per_round`, `energy_per_round`. One file, `data/rules/combat.tres` (`rules.combat`).

Placeholder values (design not final; change the data file, never code):

| Field | Value | Note |
| --- | --- | --- |
| `deck_size` | 9 | Design rule |
| `start_hand` | 4 | |
| `hand_limit` | 7 | Hand is kept, so it needs a cap. A draw at the cap is skipped |
| `draw_per_round` | 1 | Design value |
| `energy_per_round` | 5 | Tentative design value |

### 3.2 State

All plain classes (`RefCounted`), integers only, with `to_dict()` / `load_dict()`.

- `CombatState`: `allies: Array[AllyState]`, `enemies: Array[EnemyState]`, `round: int`, `next_card_instance: int`.
- `AllyState`: `slot: int`, `character: StringName`, `hp`, `max_hp`, `shield`, `energy`, `speed_min`, `speed_max`, `draw_bonus_next_round: int`, and `deck: DeckState`.
- `DeckState`: `draw_pile`, `hand`, `discard` as `Array[int]` of card instance IDs, plus `cards: Dictionary[int, StringName]` mapping instance ID → card ID.
- `EnemyState`: `index: int`, `enemy: StringName`, `parts: Array[PartState]`.
- `PartState`: `part: StringName`, `hp`, `max_hp`, `shield`, `speed_min`, `speed_max`.

Card instance IDs are unique within a combat, so two copies of the same card stay distinguishable in commands and events.

Party size and enemy count come from setup; nothing assumes 3.

### 3.3 Setup

`CombatSetup.create(registry: ContentRegistry, party: Array[Dictionary], enemies: Array[StringName], rules: CombatRules) -> CombatState`

- `party` entries: `{slot: int, character: StringName, deck: Array[StringName]}` (card IDs).
- Builds allies from `CharacterDef` (HP, speed range) and enemies from `EnemyDef` / `PartDef`.
- Asserts every ID exists and each deck has exactly `rules.deck_size` cards.

### 3.4 Deck cycle (`DeckCycle`, static functions on a `DeckState`)

| Function | Behavior and events |
| --- | --- |
| `draw(deck, count, rng_stream, ctx, slot)` | Draws one at a time. Empty draw pile → refill first (`deck.refilled {slot}`). Both piles empty → stop. Hand at the cap → skip (`card.draw_skipped {slot, reason: hand_full}`). Each draw emits `card.drawn {slot, instance, card}` |
| `refill(deck, rng_stream)` | Moves discard into the draw pile and shuffles it with the shuffle stream |
| `discard(deck, instance)` | Hand → discard |

The initial draw pile is shuffled once at setup with the shuffle stream.

### 3.5 Session and starting command

- `CombatSession` (implements `DebuggableSession`): owns the `RngService`, `CommandProcessor`, `ContentRegistry`, `CombatRules`, and `CombatState`; `state_hash()` hashes `state.to_dict()` plus the RNG state.
- Command `combat.begin` (no payload): draws `start_hand` cards for every ally in slot order and emits `combat.started {allies, enemies}` first. Rejected if the combat already began.
- `CombatSession.to_dict()` / `load_dict()` for saves; the combat save kind is `"combat"`, version 1.

### 3.6 Test content (`data/`, clearly temporary)

Placeholder content to exercise the systems. Not design content; IDs start with `test_` so they are easy to find and replace later.

- 3 characters, HP 200 each (tentative design value), speed ranges 2–6, 4–8, 1–5.
- 9 cards per character (any mix of 2–3 card IDs per character; effects come in M1a-3, so cards are only IDs and costs for now).
- 2 enemies, one part each: `test_grunt` (HP 150), `test_brute` (HP 300).

String-table keys for the test content are added with the combat UI (M1a-4).

### 3.7 Tests

- `tests/unit/test_combat_state.gd` (foundation part, thorough): setup from the test content builds the right allies and enemies; `to_dict` / `load_dict` round trip; same seed → same starting hands; save mid-combat (after `combat.begin`), load, and the state hash matches.
- `tests/unit/test_deck_cycle.gd` (gameplay, happy path): drawing past the draw pile triggers one refill and its event; a draw at the hand limit is skipped with its event.

## 4. Completion criteria

1. Tests in 3.7 pass.
2. `tools/lint.ps1` (including the core check) passes; the content gate (`test_content_data`) passes with the new data.
3. CI passes on the PR.
4. docs/MAP.md updated.

## 5. Out of scope

Round flow, speed rolls, end-of-round cleanup (turn-order); card effects, energy spending, playing cards (M1a-3); enemy actions (M1a-4); multi-part enemies (M1b); UI.

## 6. Boundaries

- **Always:** ADR-001; numbers in `CombatRules` or content data; party size from setup.
- **Ask first:** adding fields to `CharacterDef` / `CardDef` / `EnemyDef` beyond what this spec names; changing the save layout after it is merged.
- **Never:** hard-code start hand, hand limit, energy, HP, or deck size.

## 7. Work breakdown

1. `CombatRules` + data file
2. State classes with `to_dict` / `load_dict`
3. `CombatSetup` + test content
4. `DeckCycle` + tests
5. `CombatSession`, `combat.begin`, save/hash tests
6. MAP.md
