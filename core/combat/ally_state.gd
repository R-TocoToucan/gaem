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
## This round's rolled speed.
var speed: int = 0
## Added to the next round's roll, then reset.
var speed_mod_next_round: int = 0
var acted: bool = false
## Extra draws granted by card effects; applies to the next round only.
var draw_bonus_next_round: int = 0
## Taken off the next round's draw and energy, then reset (never below 0).
var draw_penalty_next_round: int = 0
var energy_penalty_next_round: int = 0
## Status instances: {status: String, stacks: int} (see Statuses).
var statuses: Array[Dictionary] = []
## Gauge values by gauge ID (see Gauges); every gauge the character owns is present.
var gauges: Dictionary[String, int] = {}
var last_stand_uses: int = 0
var cards_played_round: int = 0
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
		"speed": speed,
		"speed_mod_next_round": speed_mod_next_round,
		"acted": acted,
		"draw_bonus_next_round": draw_bonus_next_round,
		"draw_penalty_next_round": draw_penalty_next_round,
		"energy_penalty_next_round": energy_penalty_next_round,
		"statuses": statuses.duplicate(true),
		"gauges": gauges.duplicate(),
		"last_stand_uses": last_stand_uses,
		"cards_played_round": cards_played_round,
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
	speed = d["speed"]
	speed_mod_next_round = d["speed_mod_next_round"]
	acted = d["acted"]
	draw_bonus_next_round = d["draw_bonus_next_round"]
	draw_penalty_next_round = d["draw_penalty_next_round"]
	energy_penalty_next_round = d["energy_penalty_next_round"]
	statuses.assign(d["statuses"].duplicate(true))
	gauges.clear()
	for id: String in d["gauges"]:
		gauges[id] = d["gauges"][id]
	last_stand_uses = d["last_stand_uses"]
	cards_played_round = d["cards_played_round"]
	deck.load_dict(d["deck"])
