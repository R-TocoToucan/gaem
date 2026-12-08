# Spec: status-system (M1b-1b)

> Status: Draft. Parent: spec/architecture.md v0.3 (status-system). Requires: M1b-1a part-system. Rules: ADR-001, ADR-002, ADR-003.

## 1. Goal

Add statuses as data with a small set of behaviors, enough for the sample content. The design doc still marks statuses as open, so the list is data and every number is a placeholder.

Gameplay rules: happy-path tests. Stacking and expiry order affect determinism: one ordering test.

## 2. Status model

`StatusDef` (ContentDef, prefix `status`, new type under ADR-002):

| Field | Meaning |
| --- | --- |
| `behavior` | One of the behaviors in 3.1 |
| `holder` | `unit` (an ally or a part) or `enemy` (the whole enemy, for statuses that must not reset per part) |
| `stacking` | `add` (stacks add up to `max_stacks`) or `refresh` (keep the larger value) |
| `max_stacks` | Cap; 0 = no cap |
| `stack_role` | What stacks mean (below) |
| `expiry` | `round_end` (lose 1 stack per round end), `consumed` (removed when its behavior fires), `combat` (until combat end) |
| `percent`, `amount` | Behavior numbers |
| `thresholds` | Int list, for `paralysis` only |

`stack_role`:

| Role | Effect | Stacks fall |
| --- | --- | --- |
| `power` | value × stacks | per `expiry` |
| `rounds` | value (flat) | lose 1 at each holder round end; removed at 0 |
| `uses` | value (flat) | lose 1 each time the behavior fires; removed at 0 |

"value" is `percent` or `amount`. `rounds` requires `expiry: round_end` and `uses` requires `expiry: consumed` (validated). `uses` is only for `next_attack_percent` and `taunt`; `paralysis` is always `power`.

Status instances live on `AllyState`, `PartState`, or `EnemyState` as `{status: StringName, stacks: int}` lists, saved with the state.

### 2.1 Ops (effect-library)

| `op` | Does |
| --- | --- |
| `apply_status` | `EffectSpec` gains `status: StringName`; adds `amount` stacks. Event `status.applied {target, status, stacks}` |
| `remove_status` | Removes `amount` stacks (all if 0). Event `status.removed` |
| `draw_penalty_next_round` | Next round's draw −`amount` (min 0) |
| `energy_penalty_next_round` | Next round's energy −`amount` (min 0) |

## 3. Behaviors

### 3.1 List

| `behavior` | Fires | Effect |
| --- | --- | --- |
| `damage_over_time` | Holder's round end | Damage `amount` × stacks (shield applies). Used by 지속 피해 and 감전 |
| `outgoing_percent` | Holder deals damage | −`percent` per stack (약화) or + (공격 버프, 지휘, 포효) by sign of `percent` |
| `incoming_percent` | Holder takes damage | +`percent` (취약) |
| `next_attack_percent` | Holder's next damage-dealing action | ±`percent` × stacks on that action, then consumed. Used by 다음 공격 피해 감소 and 조준 |
| `taunt` | An enemy part chooses a single-ally target | It must choose the holder (the taunter is stored in the status). `consumed` after that action, or `round_end` |
| `paralysis` | Stacks reach the current threshold | Cancel the holder enemy's next action (any part), reset stacks to 0, move to the next threshold; after the last, keep the last. Holder: `enemy` |

Percentages from every source add up, then apply in the two hooks defined in part-system 3.5.

### 3.2 Ordering

- Round-end order: damage over time first (in unit order), then stack loss, then shields removed (turn-order).
- Statuses are triggers registered on apply and unregistered on removal (re-add `TriggerPipeline.unregister` with tests).

## 4. Sample statuses (data, placeholders)

| ID | behavior | Numbers (role) |
| --- | --- | --- |
| `status.shock` (감전) | damage_over_time | `power`: 4 per stack, `add`, max 5, `combat` |
| `status.paralysis` (마비) | paralysis | `power`: thresholds 3, 5, 7, holder `enemy` |
| `status.weak` (약화) | outgoing_percent | `rounds`: −25 flat, `round_end` |
| `status.vulnerable` (취약) | incoming_percent | `rounds`: +25 flat, `round_end` |
| `status.poison` (지속 피해) | damage_over_time | `rounds`: 7 flat (placeholder), `round_end` |
| `status.suppress` (다음 공격 피해 감소) | next_attack_percent | `power`: −10 per stack (cards apply 1–6 stacks), `consumed` |
| `status.aim` (조준) | next_attack_percent | `uses`: +50 flat, `consumed` |
| `status.empower` (공격 버프) | outgoing_percent | `rounds`: +10 flat, `round_end` |
| `status.taunt` (도발) | taunt | `rounds`: `round_end` (a `uses` taunt is consumed after one forced attack) |

Speed changes use the existing ops (`delay`, `slow_next_round`, `haste_next_round`); no status needed.

## 5. Tests

- `tests/unit/test_status_system.gd` (happy path): 감전 deals damage at round end; 취약 raises damage taken; 다음 공격 피해 감소 is used up by one attack; 도발 forces a single-target enemy attack; 마비 cancels at 3, then needs 5.
- `tests/unit/test_status_system.gd` (stack_role): weak with 2 stacks (`rounds`) gives −25% for two rounds, then is removed.
- Ordering: two damage-over-time statuses on two units resolve in unit order before shields are removed.

## 6. Completion criteria

Tests pass; content gate passes with the new status type; lint and CI pass; MAP.md updated.

## 7. Boundaries

- **Always:** numbers in data; behaviors only through triggers.
- **Ask first:** adding a behavior not in 3.1.
- **Never:** probability-based status effects (design rule).
