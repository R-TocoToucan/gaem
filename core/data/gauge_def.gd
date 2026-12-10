class_name GaugeDef
extends ContentDef
## A counter that rises and falls on events, with tiers and an event at its max (gauge).
## Every number is data; characters pick gauges by ID (CharacterDef.gauges).

const OWNER_CHARACTER: StringName = &"character"
const OWNER_BATTLEFIELD: StringName = &"battlefield"

@export var owner: StringName = OWNER_CHARACTER
## 0 = no max.
@export var max_value: int = 0
@export var gains: Array[GaugeGain] = []
@export var round_end_decay: int = 0
## Extra decay if the owner played at most `low_use_max_cards` cards this round; 0 = none.
@export var low_use_max_cards: int = 0
@export var low_use_decay: int = 0
## Ascending thresholds; tier N is reached at tiers[N - 1].
@export var tiers: Array[int] = []
@export var tier_effects: Array[GaugeModifier] = []
## Run when the value reaches max_value (their targets are resolved from the owner).
@export var on_max: Array[EffectSpec] = []
## Value after on_max.
@export var reset_to: int = 0


func type_prefix() -> StringName:
	return &"gauge"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if owner != OWNER_CHARACTER and owner != OWNER_BATTLEFIELD:
		problems.append("owner '%s' must be character or battlefield" % owner)
	if max_value < 0:
		problems.append("max_value must be >= 0 (is %d)" % max_value)
	if round_end_decay < 0 or low_use_max_cards < 0 or low_use_decay < 0:
		problems.append("decay values must be >= 0")
	if reset_to < 0 or (max_value > 0 and reset_to >= max_value):
		problems.append("reset_to (%d) must be 0..max_value-1" % reset_to)
	if not on_max.is_empty() and max_value == 0:
		problems.append("on_max needs a max_value")
	_validate_tiers(problems)
	for gain: GaugeGain in gains:
		if gain == null:
			problems.append("gains contains an empty entry")
			continue
		problems.append_array(gain.validate())
	for spec: EffectSpec in on_max:
		if spec == null:
			problems.append("on_max contains an empty entry")
			continue
		if not EffectLibrary.is_op(spec.op):
			problems.append("on_max op '%s' is unknown" % spec.op)
		if spec.amount < 0:
			problems.append("on_max amount must be >= 0 (is %d)" % spec.amount)
		if not EffectTargets.ALL.has(spec.target) or spec.target == EffectTargets.CHOSEN:
			problems.append(
				"on_max target '%s' must be self, all_enemies, or all_allies" % spec.target
			)
		var ref_issue: String = spec.ref_problem(registry)
		if not ref_issue.is_empty():
			problems.append("on_max: " + ref_issue)
	return problems


func _validate_tiers(problems: Array[String]) -> void:
	for i: int in tiers.size():
		if tiers[i] <= 0 or (i > 0 and tiers[i] <= tiers[i - 1]):
			problems.append("tiers must be positive and ascending")
			break
	if max_value > 0 and not tiers.is_empty() and tiers[tiers.size() - 1] > max_value:
		problems.append("tiers must not exceed max_value")
	for modifier: GaugeModifier in tier_effects:
		if modifier == null:
			problems.append("tier_effects contains an empty entry")
			continue
		problems.append_array(modifier.validate(tiers.size()))
