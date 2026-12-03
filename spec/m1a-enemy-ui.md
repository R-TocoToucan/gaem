# Spec: enemy actions + combat UI (M1a-4)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2 (enemy-ai, combat-ui). Requires: M1a-3 cards. Rules: ADR-001, ADR-002, ADR-003. Last M1a step.

## 1. Goal

Finish M1a: enemies announce and carry out actions, and a text-and-rectangles combat screen lets a person play one combat from start to win or loss. M1a's milestone check is playing it with F5.

Enemy behavior and screen layout are open design: enemy logic gets happy-path tests, the UI gets none (checked by playing).

## 2. Enemy actions (enemy-ai, `core/combat/`)

### 2.1 Data

- `EnemyActionSpec` (sub-resource): `effects: Array[EffectSpec]`, `target_rule: StringName`.
- `target_rule`: `&"random_ally"` (combat stream), `&"lowest_hp_ally"` (ties: lowest slot), `&"all_allies"`, `&"self"`.
- `PartDef` gains `actions: Array[EnemyActionSpec]` (at least one). The part uses them in order, one per round, looping (round 1 → action 0, round 2 → action 1, ...). Real patterns come later; a cycle is enough to prove the flow.
- Validation: actions not empty; ops known; `chosen` is not a valid effect target for enemies (they use `target_rule`).

### 2.2 Intent

- `PartState` gains `intent: Dictionary` = `{action: int, targets: Array[Dictionary]}`, saved with the state.
- `EnemyBrain.plan_round` (round start, after speeds): for each living part, pick the action for this round, resolve targets now, store the intent, and emit `enemy.intent {unit, action, targets, effects}`. Intents and targets are fully visible (design rule), so they are fixed at round start.
- If a planned target is down when the part acts, that target is dropped; with none left, a single-target action re-picks with the same rule at act time. `all_allies` just uses whoever is alive.

### 2.3 Acting

- `EnemyBrain.act(session, unit)`: turn the intent into `QueuedEffect`s with the part as source and run them through the `TriggerPipeline` (so triggers react to enemy damage too), emit `enemy.acted {unit, action}`, then turn-order's win/lose check.

### 2.4 Test enemies

| Enemy | Part HP | Actions (cycle) |
| --- | --- | --- |
| `test_grunt` | 150 | damage 25 random_ally → shield 20 self |
| `test_brute` | 300 | damage 40 lowest_hp_ally → damage 15 all_allies → shield 40 self |

Placeholder numbers, not design.

### 2.5 Tests (`tests/unit/test_enemy_ai.gd`, happy path)

1. At round start every living part has an intent and `enemy.intent` is emitted with resolved targets.
2. On its turn, a part applies its intent (an ally loses HP), and the next round uses the next action in the cycle.
- Extend `tests/integration/test_combat_replay.gd` so enemies act during the replayed rounds.

## 3. Combat screen (combat-ui, `presentation/combat/`)

### 3.1 Starting a combat

- Title → Start now opens the combat screen instead of the empty game screen (`Router` scene ID `combat`; the placeholder screen is removed).
- The screen creates a `CombatSession` with the three test characters vs `test_grunt` + `test_brute`, a random seed shown on screen, a `SlotTable` with all slots `local` for player 0, and a `ControllerHub`; then submits `combat.begin`.
- The debug overlay gets the session (`overlay.set_session(session, factory)`), so `seed`, `hash`, `events`, and replays work.

### 3.2 Layout (text and rectangles only)

- **Enemy row (top):** one panel per enemy part: name, HP / max, shield, and intent text (e.g. "40 피해 → 기사").
- **Timeline (middle):** units in action order this round, the acting unit highlighted; updates on `timeline.changed`.
- **Ally row:** one panel per ally: name, HP / max, shield, energy, and "down" when at 0 HP.
- **Hand (bottom):** the acting ally's hand as buttons: card name, cost, and effect text. Unaffordable cards are disabled.
- **End turn** button, round number, and a result banner on win or loss with a "back to title" button.

### 3.3 Input

- Click a card (or `card_1` … `card_9`) to select it. If it needs a target, click a valid unit panel (invalid ones are dimmed); `cancel` clears the selection. Cards with `target_kind = none` play on click.
- `end_turn` (button or key) submits `turn.end`.
- Every action goes through `hub.submit_local(cmd)` followed by `processor.process_pending()`. The screen never changes core state itself.

### 3.4 Updating

- The screen subscribes to the event bus and redraws affected panels. It may read the session state to draw, never write it.
- No animation in M1a: changes show instantly. Presentation and animation come in M1b.

### 3.5 Text

- All screen text through the string table: new `UI_COMBAT_*` keys, and names for the test characters, enemies, and cards.
- Card and intent effect text is generated from effect data with one key per op (e.g. `EFFECT_DAMAGE` = `{amount} 피해`, `EFFECT_SHIELD` = `보호막 {amount}`), joined in order. No per-card description strings, so text cannot drift from the numbers.

## 4. Completion criteria

1. Tests in 2.5 pass; full suite passes.
2. `tools/lint.ps1` passes; CI passes on the PR.
3. Manual (Windows, the M1a milestone check): F5 → Start → play a full combat with mouse and keys until a win or a loss, using every test card at least once; enemy intents show before they act; the timeline matches who acts; the result banner returns to title; `replay_save` then `replay_check` in the console reports a match.
4. docs/MAP.md and spec/architecture.md updated (M1a complete).

## 5. Out of scope

Animation, art, sound (M1b and later); parts with several actions or boss action counts (M1b); reward screen (M1b); map and runs (M2); gamepad.

## 6. Boundaries

- **Always:** UI submits commands only; text only through keys; numbers in data.
- **Ask first:** new effect ops or target rules; enemy logic beyond a fixed cycle.
- **Never:** game rules in presentation code.
