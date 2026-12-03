class_name PartState
extends RefCounted
## One enemy part in a combat.

var part: StringName = &""
var hp: int = 0
var max_hp: int = 0
var shield: int = 0
var speed_min: int = 0
var speed_max: int = 0


func to_dict() -> Dictionary:
	return {
		"part": String(part),
		"hp": hp,
		"max_hp": max_hp,
		"shield": shield,
		"speed_min": speed_min,
		"speed_max": speed_max,
	}


func load_dict(d: Dictionary) -> void:
	part = StringName(d["part"])
	hp = d["hp"]
	max_hp = d["max_hp"]
	shield = d["shield"]
	speed_min = d["speed_min"]
	speed_max = d["speed_max"]
