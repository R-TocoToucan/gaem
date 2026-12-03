class_name AllyState
extends RefCounted
## One party member in a combat.

var slot: int = 0
var character: StringName = &""
var hp: int = 0
var max_hp: int = 0
var shield: int = 0
var energy: int = 0
var speed_min: int = 0
var speed_max: int = 0
## Extra draws granted by card effects; applies to the next round only.
var draw_bonus_next_round: int = 0
var deck: DeckState = DeckState.new()


func to_dict() -> Dictionary:
	return {
		"slot": slot,
		"character": String(character),
		"hp": hp,
		"max_hp": max_hp,
		"shield": shield,
		"energy": energy,
		"speed_min": speed_min,
		"speed_max": speed_max,
		"draw_bonus_next_round": draw_bonus_next_round,
		"deck": deck.to_dict(),
	}


func load_dict(d: Dictionary) -> void:
	slot = d["slot"]
	character = StringName(d["character"])
	hp = d["hp"]
	max_hp = d["max_hp"]
	shield = d["shield"]
	energy = d["energy"]
	speed_min = d["speed_min"]
	speed_max = d["speed_max"]
	draw_bonus_next_round = d["draw_bonus_next_round"]
	deck.load_dict(d["deck"])
