class_name EnemyActionSpec
extends Resource
## One enemy part action, stored as a sub-resource inside the part. Integers only.
## Effects take their target from `target_rule`, so their own `target` stays empty.

const RANDOM_ALLY: StringName = &"random_ally"
const LOWEST_HP_ALLY: StringName = &"lowest_hp_ally"
const ALL_ALLIES: StringName = &"all_allies"
const SELF: StringName = &"self"
const OTHER_ENEMY_LOWEST_HP: StringName = &"other_enemy_lowest_hp"
const ALL_OTHER_ENEMIES: StringName = &"all_other_enemies"
const SAME_ENEMY_OTHER_PARTS: StringName = &"same_enemy_other_parts"
## Rules that name a whole group, so they are recomputed when the part acts.
const GROUP_RULES: Array[StringName] = [ALL_ALLIES, ALL_OTHER_ENEMIES, SAME_ENEMY_OTHER_PARTS]
## Rules that pick one ally, so a taunt can decide the target.
const SINGLE_ALLY_RULES: Array[StringName] = [RANDOM_ALLY, LOWEST_HP_ALLY]
const RULES: Array[StringName] = [
	RANDOM_ALLY,
	LOWEST_HP_ALLY,
	ALL_ALLIES,
	SELF,
	OTHER_ENEMY_LOWEST_HP,
	ALL_OTHER_ENEMIES,
	SAME_ENEMY_OTHER_PARTS
]

@export var effects: Array[EffectSpec] = []
@export var target_rule: StringName = &""
## An idle action does nothing; it is still shown as an intent.
@export var idle: bool = false


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = []
	if not RULES.has(target_rule):
		problems.append("target_rule '%s' is unknown" % target_rule)
	if idle and not effects.is_empty():
		problems.append("an idle action must have no effects")
	if not idle and effects.is_empty():
		problems.append("an action needs at least one effect")
	for spec: EffectSpec in effects:
		if spec == null:
			problems.append("action contains an empty effect")
			continue
		if not EffectLibrary.is_op(spec.op):
			problems.append("effect op '%s' is unknown" % spec.op)
		if spec.amount < 0:
			problems.append("effect amount must be >= 0 (is %d)" % spec.amount)
		var status_issue: String = spec.status_problem(registry)
		if not status_issue.is_empty():
			problems.append(status_issue)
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
