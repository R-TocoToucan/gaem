# Spec: attribute-gauge skeleton (M1b-2a)

> Status: Draft. Parent: spec/architecture.md v0.3 (attribute-gauge). Requires: M1b-1. Rules: ADR-001, ADR-002, ADR-005.

## 1. Goal

A thin placeholder so the battlefield-owned gauge path exists and can be seen in play. **The real attribute design is different and not decided.** Keep this as small as possible so it is cheap to replace: no attribute-specific code, no extra options.

Happy-path tests only. Saves: round-trip and migration test.

## 2. Model

- An attribute points to a battlefield-owned gauge. `AttributeDef.gauge_max` is replaced by `AttributeDef.gauge: StringName` (a `GaugeDef` with `owner = battlefield`).
- `GaugeGain` gains `attribute: StringName`. For `card_played` on a battlefield gauge, only cards whose `CardDef.attribute` matches count; the amount comes from the existing cost table. Any ally's card counts.
- Battlefield gauge values live in `CombatState.field_gauges` (`{gauge ID: value}`), saved. Combat save goes to the next version with a migration (empty dictionary).
- Active battlefield gauges: every `AttributeDef` in the registry, sorted by ID (no per-encounter setup yet).
- Tiers, decay and `on_max` work as for character gauges. `on_max` effects have no owner (`source` empty), so they use no attacker modifiers. Only gains from `card_played` apply to battlefield gauges (no damage gains).
- UI: the combat screen top bar shows each battlefield gauge as `name value/max` (string-table key per attribute).

## 3. Placeholder content

| ID | Data |
| --- | --- |
| `attribute.sample_lightning` (번개) | gauge `gauge.sample_lightning_field` |
| `gauge.sample_lightning_field` | owner battlefield, max 100, `card_played` table [20, 20, 20, 20, 20] filtered to `attribute.sample_lightning`, no decay, no tiers, `on_max`: damage 25 to all enemies, `reset_to` 0 |

Tag these storm cards with `attribute.sample_lightning`: static_bolt, high_voltage, arc, thunderfall, jolt, current_net, chain_lightning, chain_spasm.

## 4. Tests

- `tests/unit/test_gauge.gd`: a matching attribute card raises the battlefield gauge, a non-matching card does not; at max, `on_max` runs once and the gauge resets.
- `tests/unit/test_combat_state.gd`: save round trip with a field gauge value; previous-version migration.
Use fixture data, not `data/`.

## 5. Boundaries

- **Never:** code that names an attribute; attribute rules beyond this spec.
- **Ask first:** anything that makes this harder to remove later.
