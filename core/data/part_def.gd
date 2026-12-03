class_name PartDef
extends ContentDef
## One part of an enemy. Stored as a sub-resource inside the enemy's .tres.
## Disable rules are added by part-system.

@export var max_hp: int = 0
@export var speed_min: int = 0
@export var speed_max: int = 0
## Used in order, one per round, looping.
@export var actions: Array[EnemyActionSpec] = []


func type_prefix() -> StringName:
	return &"part"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if max_hp <= 0:
		problems.append("max_hp must be > 0 (is %d)" % max_hp)
	if speed_min > speed_max:
		problems.append("speed_min (%d) must be <= speed_max (%d)" % [speed_min, speed_max])
	if actions.is_empty():
		problems.append("actions must not be empty")
	for i: int in actions.size():
		if actions[i] == null:
			problems.append("actions[%d] is empty" % i)
			continue
		for problem: String in actions[i].validate():
			problems.append("actions[%d]: %s" % [i, problem])
	return problems
