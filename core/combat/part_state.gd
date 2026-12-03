class_name PartState
extends RefCounted
## One enemy part in a combat.

var part: StringName = &""
var hp: int = 0
var max_hp: int = 0
var shield: int = 0
var speed_min: int = 0
var speed_max: int = 0
## This round's rolled speed.
var speed: int = 0
## Added to the next round's roll, then reset.
var speed_mod_next_round: int = 0
var acted: bool = false
## {action: int, targets: Array[Dictionary]} chosen at round start; empty when none.
var intent: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"part": String(part),
		"hp": hp,
		"max_hp": max_hp,
		"shield": shield,
		"speed_min": speed_min,
		"speed_max": speed_max,
		"speed": speed,
		"speed_mod_next_round": speed_mod_next_round,
		"acted": acted,
		"intent": intent.duplicate(true),
	}


func load_dict(d: Dictionary) -> void:
	part = StringName(d["part"])
	hp = d["hp"]
	max_hp = d["max_hp"]
	shield = d["shield"]
	speed_min = d["speed_min"]
	speed_max = d["speed_max"]
	speed = d["speed"]
	speed_mod_next_round = d["speed_mod_next_round"]
	acted = d["acted"]
	intent = d["intent"].duplicate(true)
