class_name GaugeModifier
extends Resource
## An effect of being in one gauge tier, stored as a sub-resource inside the gauge.

const OUTGOING_PERCENT: StringName = &"outgoing_percent"
const INCOMING_PERCENT: StringName = &"incoming_percent"
const ROUND_START_SELF_DAMAGE: StringName = &"round_start_self_damage"
const ROUND_END_PARTY_DAMAGE: StringName = &"round_end_party_damage"
const DRAW_PENALTY: StringName = &"draw_penalty"
## Kinds that use `percent`; every other kind uses `amount`.
const PERCENT_KINDS: Array[StringName] = [OUTGOING_PERCENT, INCOMING_PERCENT]
const KINDS: Array[StringName] = [
	OUTGOING_PERCENT,
	INCOMING_PERCENT,
	ROUND_START_SELF_DAMAGE,
	ROUND_END_PARTY_DAMAGE,
	DRAW_PENALTY
]

## The tier (1 = first threshold) in which the modifier is active; other tiers do not stack it.
@export var tier: int = 1
@export var kind: StringName = &""
@export var percent: int = 0
@export var amount: int = 0


func value() -> int:
	return percent if PERCENT_KINDS.has(kind) else amount


func validate(tier_count: int) -> Array[String]:
	var problems: Array[String] = []
	if not KINDS.has(kind):
		problems.append("modifier kind '%s' is unknown" % kind)
	if tier < 1 or tier > tier_count:
		problems.append("modifier tier %d must be 1..%d" % [tier, tier_count])
	if percent < 0 or amount < 0:
		problems.append("modifier percent and amount must be >= 0")
	return problems
