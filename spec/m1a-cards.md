# Spec: effects, triggers, card play (M1a-3)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2 (effect-library, trigger-pipeline, card-resolution). Requires: M1a-2 turn-order. Rules: ADR-001, ADR-002, ADR-003.

## 1. Goal

Let an ally play cards on its turn: pay energy, pick a target, and apply the card's effects in a fixed order, with a trigger pipeline ready for keywords and statuses. After this, a combat can be played to a win or a loss with test cards (enemies still do nothing until M1a-4).

Card effects and numbers are open design, so tests are happy-path, except effect and trigger ordering, which is determinism and gets thorough tests.

## 2. Rules being modeled

- On its action, an ally may play any number of cards while energy allows, then ends its turn (`turn.end`).
- A played card goes to the discard pile.
- Shield absorbs damage first and is removed at round end (turn-order).
- Healing never exceeds max HP.
- Speed manipulation: push a unit back this round, or modify its speed next round (turn-order API).
- Draw bonuses apply to the next round only (turn-order applies `draw_bonus_next_round`).

## 3. Deliverables

### 3.1 Effect data (`core/combat/effects/`)

- `EffectSpec` (extends `Resource`, sub-resource inside a card): `op: StringName`, `amount: int`, `target: StringName`.
- `target` values: `&"chosen"` (the card's chosen target), `&"self"` (the playing ally), `&"all_enemies"` (every living enemy part), `&"all_allies"` (every living ally).
- `CardDef` gains `effects: Array[EffectSpec]` and `target_kind: StringName`: `&"none"`, `&"ally"`, `&"enemy"` (an enemy part). Validation: every `op` is known, `amount >= 0`, a `chosen` effect requires `target_kind` other than `none`.

### 3.2 Effect atoms (effect-library)

| `op` | Does | Result event |
| --- | --- | --- |
| `damage` | Subtract from shield first, then HP (min 0) | `damage.dealt {source, target, amount, blocked}`; `unit.down {unit}` if HP reaches 0 |
| `shield` | Add shield | `shield.gained {target, amount}` |
| `heal` | Add HP up to max | `healed {target, amount}` (actual amount) |
| `draw_next_round` | Add to the target ally's `draw_bonus_next_round` | `draw_bonus.added {target, amount}` |
| `delay` | This round's speed minus `amount` (min 0) via `TurnOrder.set_speed` | `timeline.changed` (from turn-order) if the target has not acted |
| `haste_next_round` / `slow_next_round` | `TurnOrder.add_next_round_speed` with `+amount` / `-amount` (`amount` stays ≥ 0) | `speed_mod.added {target, delta}` |

Atoms live in one `EffectLibrary` class with one function per op, registered in a dictionary by op name. No other code applies effects directly.

### 3.3 Trigger pipeline (ADR-003)

- `TriggerPipeline` per session: `register(trigger: Trigger)`, `unregister(id)`, `run(initial: Array[QueuedEffect], ctx)`.
- `Trigger` (RefCounted): `id: int` (registration order), `source: Dictionary` (unit ref), `priority: int`, `listens_to: StringName` (a result event type), `func react(event: Dictionary) -> Array[QueuedEffect]`.
- `QueuedEffect`: an `EffectSpec` plus its source unit and resolved targets.
- `run`: FIFO queue, ADR-003 ordering, 200-effect cap with `chain.capped`, down targets skipped.
- No real triggers ship in this work (keywords and statuses come in M1b). Tests use test triggers.

### 3.4 Card play (card-resolution)

Command `card.play`, payload `{instance: int, target: Dictionary}` (`target` empty when `target_kind` is `none`).

Checks, all before anything changes (reject reason in brackets):

1. Combat in `actions` phase [`combat_over`]
2. The current unit is the ally in `cmd.slot` [`not_your_turn`]
3. `instance` is in that ally's hand [`not_in_hand`]
4. Energy ≥ cost [`not_enough_energy`]
5. Target matches `target_kind` and is alive [`bad_target`]

Then: pay energy, move the card from hand to discard, emit `card.played {slot, instance, card, target}`, resolve the card's effects into `QueuedEffect`s, run the pipeline, then run turn-order's win/lose check. A win or loss mid-turn ends the combat immediately.

### 3.5 Test cards (replace the M1a-1 placeholders)

Still `test_` content, not design. Numbers are placeholders sized for HP 200.

| Card | Cost | Target | Effects |
| --- | --- | --- | --- |
| `test_strike` | 1 | enemy | damage 30 |
| `test_cleave` | 2 | none | damage 20 to all enemies |
| `test_guard` | 1 | none | shield 25 to self |
| `test_cover` | 1 | ally | shield 20 to chosen |
| `test_mend` | 2 | ally | heal 30 to chosen |
| `test_rally` | 1 | ally | draw_next_round 1 to chosen |
| `test_hinder` | 1 | enemy | delay 3 |
| `test_haste` | 1 | ally | haste_next_round 2 |

Each test character's 9-card deck uses a mix of these. Existing `test_<character>_<a|b|c>` cards are replaced; their IDs go to `data/retired_ids.txt` (ADR-002).

### 3.6 Tests

- `tests/unit/test_effect_pipeline.gd` (determinism, thorough):
  1. A card's effects run in listed order before any trigger reaction.
  2. Triggers sort by priority, then unit order, then registration order.
  3. A reaction to a reaction runs after all first-level reactions (breadth-first).
  4. A self-feeding trigger stops at 200 effects with `chain.capped`.
  5. An effect on a unit that went down earlier in the chain is skipped.
- `tests/unit/test_card_play.gd` (gameplay, happy path):
  1. `test_strike` on an enemy with shield: energy paid, card in discard, shield absorbs first, HP drops by the rest.
  2. Each reject reason in 3.4 with one case each.
  3. Killing the last enemy part with a card emits `combat.won` immediately.
- `tests/integration/test_combat_replay.gd`: extend the replay to include card plays.

## 4. Completion criteria

1. Tests in 3.6 pass.
2. Content gate passes with the new test cards; retired IDs listed.
3. `tools/lint.ps1` passes; CI passes on the PR.
4. ADR-003 marked "Accepted"; docs/MAP.md updated.

## 5. Out of scope

Keywords, statuses, equipment and relic triggers (M1b); attributes and environment effects (M1b); enemy actions (M1a-4); card upgrade (M2); UI (M1a-4).

## 6. Boundaries

- **Always:** effects only through `EffectLibrary`; all checks before mutation; numbers in data.
- **Ask first:** new effect ops beyond 3.2; changing ADR-003 ordering.
- **Never:** let an effect reject; apply damage or healing outside `EffectLibrary`.
