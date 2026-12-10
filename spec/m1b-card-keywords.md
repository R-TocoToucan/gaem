# Spec: card keywords (M1b-1d)

> Status: Draft. Parent: spec/architecture.md v0.3 (card-resolution, effect-library). Requires: M1b-1c gauge. Rules: ADR-001, ADR-002, ADR-003.

## 1. Goal

Add the card-side mechanics the sample cards use. Keywords are card data, not character code. Happy-path tests only; numbers are data.

## 2. Effect data additions (`EffectSpec`)

| Field | Meaning |
| --- | --- |
| `hits` | Repeat the effect this many times (default 1). Each hit is a separate damage event, so per-hit bonuses apply per hit |
| `chain` | After the hits on the chosen target, this many extra hits on random living enemy parts (enemy-target RNG stream). Hitting a part already hit by this card deals `chain_repeat_percent`% (rules data, placeholder 50). Statuses in the same card apply on every hit |
| `recoil_percent` | After the effect, the source takes this % of the HP damage it dealt, flagged `recoil` |
| `condition` | Effect runs only if true (2.1) |
| `scale_by`, `scale_per` | Amount += value × `scale_per` (2.2) |
| `status`, `enemy` | Used by `apply_status` and `summon_enemy` |

### 2.1 Conditions

| `condition` | True when |
| --- | --- |
| `gauge_tier_at_least` (침식 N) | The playing ally's gauge (`condition_gauge`) is at tier N or higher when the card is played |
| `tier_crossed` (임계) | This card's own gauge gain crossed a tier upward |
| `target_has_status` | The chosen target has `condition_status` |
| `banner_count_at_least` | The ally has N banners installed |

### 2.2 Scaling

`gauge_value`, `consumed` (from `gauge_consume` in the same card), `banner_count`, `status_stacks` (on the chosen target).

## 3. Card data additions (`CardDef`)

| Field | Meaning |
| --- | --- |
| `gauge_gain_percent` | Default 100; 150 for the "gauge gain ×1.5" cards |
| `requires` | A play condition from 2.1 (e.g. 괴리 tier 3). Reject reason `requirement_not_met` |
| `persistent` | Played once; registers `card_triggers` for the rest of the combat, then leaves the deck cycle for this combat |
| `card_triggers` | List of `CardTriggerSpec {listens_to, condition, effects}` for persistent cards and banners |
| `banner` | Banner card (section 4) |

Keyword display (`keywords` field) stays a list of tokens for UI; rules come from the fields above.

## 4. Banners

- Playing a banner pays `cost` and installs it: the card stays in hand and takes a hand slot. Each installed banner reserves 1 energy per round (rules data).
- Passive: its `card_triggers` and `banner_modifiers` apply while installed.
- `banner_modifiers`: list of `BannerModifier {kind, value}` (value > 0), applied to the owner's whole party. `outgoing_flat`: +value on every hit an ally deals. `incoming_flat`: −value on every hit an ally takes. Several banners add up.
- Damage order, per hit (each hit, including `hits` and chain hits, is one damage event): (base + attacker `outgoing_flat`) × attacker % × target %, then − target `incoming_flat` (minimum 0), then shield. Recoil and damage over time (damage with no source) ignore the flat terms, as they ignore percentages.
- Active: from the next round, the owner may activate it by paying `active_cost`; its `active_effects` run and the card goes to discard.
- Deck validation: at most one copy of each banner card per deck.
- Commands: `card.play` installs; new `banner.activate {instance}` with the same checks as `card.play` plus `not_installed` and `installed_this_round`.

## 5. Tests

- Chain: chain 3 hits three random parts with the seeded stream; a repeat hit deals 50%.
- Recoil: 25% recoil damages the source and feeds 앙심 at half.
- 침식: effect runs at tier 2, not at tier 1. 임계: runs only when this card crossed a tier.
- `requires`: a tier-3 card is rejected at tier 2.
- Persistent: a round-end trigger fires every round after one play.
- Banner: install takes a slot and reserves energy; activation works next round, not this round.

## 6. Boundaries

- **Always:** keyword behavior from card data; RNG only from the seeded streams.
- **Ask first:** a new condition or scaling source.
- **Never:** character checks in card code.
