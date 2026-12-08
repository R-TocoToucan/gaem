# Spec: part-system (M1b-1a)

> Status: Draft. Parent: spec/architecture.md v0.3 (part-system). Requires: M1a. Rules: ADR-001, ADR-002, ADR-003, ADR-005.

## 1. Goal

Replace M1a's "each part has its own HP" with the design doc v0.5 model: one shared HP per enemy, a stagger value per part, and data-defined break results. Also add the enemy-action features the sample enemies need (targeting other enemies, idle actions, enrage).

Gameplay rules are open design: happy-path tests only. Save layout changes are foundation: round-trip test required.

## 2. Rules being modeled

- An enemy has no main body. It is a set of parts and has one HP pool.
- Damage to any part (after that part's shield) reduces the enemy's HP and the same part's stagger by the same amount.
- When a part's stagger reaches 0 the part breaks. Its break results are data and differ per enemy.
- A part is never removed from combat. Even a permanent break only weakens it: the part stays targetable and keeps acting.
- The sum of part stagger values is larger than the enemy's HP, so not every part can be broken; choosing which to break is the decision.
- Each part acts at least once per round (M1b: exactly `actions_per_round`, default 1).
- The enemy is defeated when its HP reaches 0. All its parts are then down.
- Break and recovery are shown on the timeline (presentation reads the events).

## 3. Deliverables

### 3.1 Data

- `EnemyDef` gains `max_hp: int` (shared HP).
- `PartDef`: `max_hp` is replaced by `max_stagger: int`. Adds `breaks: Array[BreakSpec]`, `broken_actions: Array[EnemyActionSpec]` (cycle used after a `permanent` break; empty = keep the normal cycle), `recover_after_rounds: int` (0 = never recovers), `actions_per_round: int` (default 1), `enrage_from_round: int` (0 = never) and `enrage_step_percent: int`.
- `BreakSpec` (Resource, sub-resource): `kind: StringName`, `rounds: int` (0 = rest of combat), `percent: int`.

| `kind` | Effect while active |
| --- | --- |
| `disable` | The part does not act and has no intent |
| `permanent` | Permanent break. The part switches to `broken_actions` for the rest of combat and never recovers. Still targetable |
| `weaken` | The part's outgoing damage −`percent`% |
| `expose` | Damage the whole enemy takes +`percent`% |
| `reset_cycle` | Instant: the part's action cycle restarts at the first action |

Validation: `max_hp > 0`; every `max_stagger > 0`; sum of `max_stagger` > `max_hp` for multi-part enemies (warning, not error, for single-part enemies); known `kind`; `percent >= 0`.

### 3.2 State

- `EnemyState` gains `hp`, `max_hp`, `enrage_percent` (current total).
- `PartState`: `hp` / `max_hp` become `stagger` / `max_stagger`; adds `broken: bool`, `permanently_broken: bool`, `break_rounds_left: int`, `cycle_index: int`, and the active break modifiers. Shield stays per part.
- A part is "down" only when its enemy's HP is 0. `UnitRef.is_down` changes accordingly.
- Save kind `"combat"` version 2 with a migration from version 1 (part HP → enemy HP as the sum, stagger = old part max HP).

### 3.3 Damage and break (effect-library)

- `damage` on an enemy part: shield first, then enemy HP and part stagger by the same amount. Result events: `damage.dealt` (unchanged payload), then `part.staggered {target, amount, stagger_left}`, then `part.broken {target}` when stagger reaches 0, then `unit.down` for every part when enemy HP reaches 0.
- Applying break results is a trigger on `part.broken` (ADR-003 ordering), not inline code, so statuses and kits can react in the same chain.
- Damage on an already broken part still reduces shared HP; stagger stays at 0.

### 3.4 Round flow (turn-order)

- Round end: `break_rounds_left` counts down; at 0 the timed break ends (`part.recovered {target}`), and if `recover_after_rounds` > 0 the stagger refills to max after that many rounds.
- Round start: enrage. From `enrage_from_round`, the part's `enrage_percent` grows by `enrage_step_percent` each round and multiplies its outgoing damage.
- Disabled parts are skipped in the timeline and have no intent. Permanently broken parts act with `broken_actions`.

### 3.5 Enemy actions (enemy-ai)

- `EnemyActionSpec` gains target rules: `other_enemy_lowest_hp` (another living enemy), `all_other_enemies`, `same_enemy_other_parts`.
- An action may be `idle: true` with no effects (shown as an intent with no effect).
- Effects in enemy actions may use the status ops from the status-system spec.
- Damage math order for every damage op (allies and enemies): base × (100 + attacker bonuses − attacker penalties) / 100, then × (100 + target vulnerability bonuses) / 100, integer division, minimum 0, then shield. The status-system and character-kit specs plug their percentages into these two hooks.

## 4. Tests

- `tests/unit/test_part_system.gd` (happy path): damage to a part lowers shared HP and that part's stagger; a part with `disable 2` breaks, skips two rounds, then acts again; a `permanent` break switches the part to its broken cycle and it can still be targeted; enemy HP 0 downs every part.
- `tests/unit/test_combat_state.gd`: extend the save round trip; version 1 save migrates.
- Replay and determinism tests pass with the updated test enemies.

## 5. Completion criteria

1. Tests pass; `tools/lint.ps1` passes; CI passes.
2. Existing test enemies converted to the new data shape (no new content in this spec).
3. docs/MAP.md updated.

## 6. Out of scope

Statuses (status-system), sample content, presentation of breaks beyond the existing text UI, multiple actions per round beyond the data field.

## 7. Boundaries

- **Always:** all numbers in data; break results only through the `part.broken` trigger.
- **Ask first:** changing the damage math order in 3.5.
- **Never:** hard-code part counts or break results per enemy in code.
