# Spec: gauge, character-kit, knockout (M1b-1c)

> Status: Draft. Parent: spec/architecture.md v0.3 (gauge, character-kit, knockout). Requires: M1b-1b status-system. Rules: ADR-001, ADR-002, ADR-003.

## 1. Goal

Character-specific rules turned out to be the same shape with different numbers: a counter that rises and falls on events, with tiers and an event at its max. Build one data-driven gauge, then express each sample character's rules as gauge data plus a few triggers. The attribute gauge (M1b-2) reuses the same gauge with the battlefield as owner.

Gameplay rules: happy-path tests. Gauges are saved state: round-trip test.

## 2. Gauge

`GaugeDef` (ContentDef, prefix `gauge`):

| Field | Meaning |
| --- | --- |
| `owner` | `character` or `battlefield` |
| `max` | 0 = no max |
| `gains` | List of `GaugeGain {event, amount, per, table, recoil_percent}` (see 2.1) |
| `round_end_decay` | Amount lost at round end |
| `low_use_bonus_decay` | `{max_cards: int, amount: int}`: extra decay if the owner played at most `max_cards` cards this round |
| `tiers` | Int thresholds, ascending |
| `tier_effects` | Per tier: list of `GaugeModifier` (2.2) |
| `on_max` | Effects run when the value reaches `max`, then the value resets to `reset_to` |
| `reset_to` | Value after `on_max` |

Value is reset to 0 at combat start (M1b; carrying across combats is M2).

### 2.1 Gains

| `event` | Amount |
| --- | --- |
| `card_played` | `table[cost]` (index by card cost, last entry for higher costs), × the card's `gauge_gain_percent` / 100 |
| `damage_blocked` | 1 per `per` points blocked by shield |
| `damage_taken_hp` | 1 per `per` points of HP lost |
| `damage_taken_total` | HP lost + blocked; damage from the owner's own recoil counts `recoil_percent`% |

Events: `gauge.changed {owner, gauge, value, delta}`, `gauge.tier_crossed {owner, gauge, tier}` (upward only), `gauge.maxed`.

### 2.2 Tier modifiers

`GaugeModifier {kind, percent, amount}`: `outgoing_percent`, `incoming_percent`, `round_start_self_damage`, `round_end_party_damage`, `draw_penalty`. They plug into the same hooks as statuses (part-system 3.5).

## 3. Character kits (data on `CharacterDef`)

`CharacterDef` gains `gauges: Array[StringName]` and `last_stand: {gauge, min_tier, uses_per_combat}` (optional).

| Sample character | Kit |
| --- | --- |
| Chain dealer | No gauge |
| Taunt deal-tank (앙심) | Gauge: `damage_taken_total`, recoil counts 50%; no max, no tiers, no decay; consumed by cards |
| Imagination psychic (괴리) | Gauge below; last stand at tier 3, once per combat |

괴리 gauge (placeholders): max 100; `card_played` table 0, 0, 18, 30, 45; `damage_blocked` per 10; `damage_taken_hp` per 5; decay 8, +10 if at most 2 cards played; tiers 15, 35, 70; tier effects: tier 1 outgoing +10% / incoming +10%, tier 2 +25% / +20% and round start self damage 10, tier 3 +50% / +30%, round end party damage 10, draw −1; `on_max`: damage 30 to every living unit (allies and enemies), then `summon_enemy` the doppelganger; `reset_to` 0.

## 4. New ops

| `op` | Does |
| --- | --- |
| `gauge_add` / `gauge_reduce` | Raise or lower the playing ally's gauge (`EffectSpec.gauge`). Amounts stay ≥ 0 |
| `gauge_consume` | Removes up to `amount` (0 = all) and stores the removed value for the next effect in the same card (`scale_by: consumed`) |
| `summon_enemy` | Adds a new enemy (`EffectSpec.enemy`) at the end of the enemy list; it acts from the next round. Event `enemy.summoned` |

## 5. Knockout

- HP 0 → down immediately (exists). Down allies are skipped, cannot be targeted, and their gauges stop changing.
- Last stand: a trigger on lethal damage, before `unit.down`. If the gauge is at `min_tier` or higher and uses remain, HP stays at 1 and `last_stand.used {slot}` is emitted.
- All allies down → `combat.lost` (exists). In-combat revive: not in M1b (no sample card uses it).

## 6. Tests

- `tests/unit/test_gauge.gd`: 2-cost card adds 18; 1-cost adds 0; blocked and HP damage use their rates; round-end decay with and without the low-use bonus; crossing 35 emits one `tier_crossed`; reaching 100 runs `on_max`, summons, resets.
- 앙심: recoil counts half.
- Last stand: lethal hit at tier 3 leaves HP 1 once; the second one downs the ally.
- Save round trip includes gauge values and last-stand uses.

## 7. Boundaries

- **Always:** gauge numbers in data; tier and max effects through triggers.
- **Ask first:** a gauge feature no sample character uses.
- **Never:** a character-specific class or `if character == ...` in code.
