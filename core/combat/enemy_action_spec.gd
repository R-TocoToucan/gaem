class_name EnemyActionSpec
extends Resource
## One enemy part action, stored as a sub-resource inside the part. Integers only.
## Effects take their target from `target_rule`, so their own `target` stays empty.

const RANDOM_ALLY: StringName = &"random_ally"
const LOWEST_HP_ALLY: StringName = &"lowest_hp_ally"
const ALL_ALLIES: StringName = &"all_allies"
const SELF: StringName = &"self"
const RULES: Array[StringName] = [RANDOM_ALLY, LOWEST_HP_ALLY, ALL_ALLIES, SELF]

@export var effects: Array[EffectSpec] = []
@export var target_rule: StringName = &""


func validate() -> Array[String]:
	var problems: Array[String] = []
	if not RULES.has(target_rule):
		problems.append("target_rule '%s' is unknown" % target_rule)
	if effects.is_empty():
		problems.append("an action needs at least one effect")
	for spec: EffectSpec in effects:
		if spec == null:
			problems.append("action contains an empty effect")
			continue
		if not EffectLibrary.is_op(spec.op):
			problems.append("effect op '%s' is unknown" % spec.op)
		if spec.amount < 0:
			problems.append("effect amount must be >= 0 (is %d)" % spec.amount)
		if spec.target != &"":
			(
				problems
				. append(
					(
						"effect target '%s' not allowed: enemy actions use target_rule ('chosen' is invalid)"
						% spec.target
					)
				)
			)
	return problems
