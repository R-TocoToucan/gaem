class_name CharacterDef
extends ContentDef
## A playable character. Skills and passives are added by character-kit.

@export var speed_min: int = 0
@export var speed_max: int = 0
@export var max_hp: int = 0


func type_prefix() -> StringName:
	return &"character"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if speed_min > speed_max:
		problems.append("speed_min (%d) must be <= speed_max (%d)" % [speed_min, speed_max])
	if max_hp <= 0:
		problems.append("max_hp must be > 0 (is %d)" % max_hp)
	return problems
