# Spec: turn-order (M1a-2)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2 (L1). Requires: M1a-1 combat-state + deck-cycle. Rules: ADR-001.

## 1. Goal

Run the round loop of a combat: speed rolls and draws at round start, actors in speed order, end-of-round cleanup, and win/lose checks. Allies' turns wait for their controller (controller-slots); enemy turns run automatically. Card play comes in M1a-3 and enemy behavior in M1a-4; this spec leaves clean places for both.

Gameplay rules: happy-path tests, plus one replay test because this is the first module that drives a whole combat.

## 2. Rules being modeled (from the design doc)

- Speed is action priority, not action count. Each ally and each enemy part acts exactly once per round (bosses may vary later; not in M1a).
- Speed ranges differ per character and per part. Each round, each unit's speed is rolled in its range.
- Ties: allies before enemies.
- Round start: speed assignment and draw happen together, with nothing in between. Enemy intents and speeds are fully visible.
- On its action, an ally may play as many cards as its energy allows (M1a-3), then ends its action.
- Speed changes during a round move the unit on the timeline immediately (for units that have not acted yet).
- Round end: leftover energy is discarded; shields are removed last.

## 3. Deliverables (`core/combat/`)

### 3.1 Unit references

A unit is referred to by plain data so it can go in events and commands:

- Ally: `{side: "ally", slot: int}`
- Enemy part: `{side: "enemy", enemy: int, part: int}`

`UnitRef` holds the helpers (make, compare, read HP / speed from the state). A unit with HP 0 is "down" and is skipped.

### 3.2 State additions (to M1a-1 classes)

- `AllyState` energy starts at 0 (M1a-1); round start grants it.
- `AllyState` and `PartState`: `speed: int` (this round's rolled value), `speed_mod_next_round: int` (added to next round's roll, then reset; set by effects in M1a-3), `acted: bool`.
- `CombatState`: `phase: StringName` (`&"setup"`, `&"actions"`, `&"won"`, `&"lost"`), replacing M1a-1's `began` flag (`setup` = not begun; `combat.begin` still rejects with `already_begun` outside `setup`), `timeline: Array[Dictionary]` (unit refs still to act, in order), `current: Dictionary` (the unit acting now, empty if none).
- All included in `to_dict` / `load_dict`.

### 3.3 Order rules (`TurnOrder.sort`)

Sort units by:

1. speed, highest first
2. allies before enemies
3. allies by slot ascending; enemy parts by enemy index, then part index

Every tie-breaker is explicit, so the order is identical on every run (ADR-001 section 4).

### 3.4 Round flow (`TurnOrder`)

**Round start** (`round.started {round, timeline}`):

1. `round += 1`; every living ally's `energy = energy_per_round`; `acted = false` for all.
2. Roll each living unit's speed with the combat stream: `range_int(speed_min, speed_max) + speed_mod_next_round`, minimum 0; reset the mod.
3. Enemy intents are chosen here in M1a-4 (hook: `EnemyBrain.plan_round(session)`; in this spec a no-op).
4. Draw for each living ally in slot order: `draw_per_round + draw_bonus_next_round`, then reset the bonus. Round 1 skips this draw because the starting hand replaces it.
5. Build `timeline` with 3.3.

**Advance** (called after `combat.begin` and after each finished action):

- Check win/lose first: all enemy parts down → `phase = won`, `combat.won`; all allies down → `phase = lost`, `combat.lost`. Stop.
- Pop the next living unit from `timeline` into `current`, emit `turn.started {unit}`.
  - Ally: emit `control.decision_needed {slot}` and stop; the ally's commands continue the flow.
  - Enemy part: run `EnemyBrain.act(session, unit)` (no-op in this spec), mark acted, emit `turn.ended {unit}`, and advance again.
- If `timeline` is empty: round end, then round start, then advance.

**Round end** (`round.ended {round}`): every ally's `energy = 0`; then every ally's and part's `shield = 0`.

All of this runs inside the command that triggered it, so a whole enemy phase and the next round start happen as part of one ally's `turn.end` command, deterministically.

### 3.5 Commands

| Command | Payload | Behavior |
| --- | --- | --- |
| `combat.begin` (from M1a-1) | — | After the starting hands: round start (round 1), then advance |
| `turn.end` | — (uses `cmd.slot`) | Ends the current ally's action: mark acted, `turn.ended {unit}`, advance. Rejected (`not_your_turn`) unless the current unit is the ally in `cmd.slot`; rejected (`combat_over`) after win/lose |

### 3.6 Speed change API (used by effects in M1a-3)

- `TurnOrder.set_speed(session, unit, value)`: sets the unit's current speed; if the unit is still in `timeline`, re-sorts `timeline` with 3.3 and emits `timeline.changed {timeline}`. A unit that already acted is unaffected this round.
- `TurnOrder.add_next_round_speed(session, unit, delta)`: adds to `speed_mod_next_round`.

### 3.7 Tests

- `tests/unit/test_turn_order.gd` (happy path):
  1. Sorting with ties across speed, side, slot, and enemy/part index gives the documented order.
  2. A round with 3 test allies and 2 test enemies: after `combat.begin`, the first ally in the timeline gets `decision_needed`; three `turn.end` commands finish the round; round 2 starts with energy refilled, shields 0, and one card drawn per ally.
  3. `turn.end` from the wrong slot is rejected with `not_your_turn`.
  4. Setting all enemy part HP to 0 and ending the current turn emits `combat.won`.
  5. `set_speed` on a unit that has not acted moves it in the timeline and emits `timeline.changed`.
- `tests/integration/test_combat_replay.gd`: a few rounds of `turn.end` commands; replaying the external command log in a fresh session gives the same state hash.

## 4. Completion criteria

1. Tests in 3.7 pass.
2. `tools/lint.ps1` passes.
3. CI passes on the PR.
4. docs/MAP.md updated.

## 5. Out of scope

Playing cards and spending energy (M1a-3); enemy intents and actions (M1a-4, fills `EnemyBrain`); boss multi-actions, knockout and revive rules (M1b); UI.

## 6. Boundaries

- **Always:** explicit tie-breakers; everything inside commands (no timers, no frame waits).
- **Ask first:** changing the order rules (3.3) or the round-1 draw rule.
- **Never:** let a unit act twice in one round in M1a.

## 7. Open design notes

- **Round-1 draw:** the starting hand replaces round 1's draw (so 4 cards in hand at the first action, not 5). Easy to change; it is one condition.
- **Down allies:** an ally at 0 HP skips its turns. Knockout penalties and revives come with knockout (M1b).
