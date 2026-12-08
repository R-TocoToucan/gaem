class_name PartState
extends RefCounted
## One enemy part in a combat.

var part: StringName = &""
var stagger: int = 0
var max_stagger: int = 0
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
var broken: bool = false
var permanently_broken: bool = false
## Longest timed break still running; counts the round of the break itself.
var break_rounds_left: int = 0
## Rounds until stagger refills (same counting); 0 = none pending.
var recover_rounds_left: int = 0
## Next action to plan, wrapping over the active cycle.
var cycle_index: int = 0
## Active timed or lasting break results: {kind, percent, rounds_left} (0 = rest of combat).
var modifiers: Array[Dictionary] = []
## Status instances: {status: String, stacks: int} (see Statuses).
var statuses: Array[Dictionary] = []


func is_disabled() -> bool:
	for m: Dictionary in modifiers:
		if m["kind"] == String(BreakSpec.DISABLE):
			return true
	return false


## Sum of `percent` over active modifiers of `kind`.
func modifier_percent(kind: StringName) -> int:
	var total: int = 0
	for m: Dictionary in modifiers:
		if m["kind"] == String(kind):
			total += m["percent"]
	return total


func to_dict() -> Dictionary:
	return {
		"part": String(part),
		"stagger": stagger,
		"max_stagger": max_stagger,
		"shield": shield,
		"speed_min": speed_min,
		"speed_max": speed_max,
		"speed": speed,
		"speed_mod_next_round": speed_mod_next_round,
		"acted": acted,
		"intent": intent.duplicate(true),
		"broken": broken,
		"permanently_broken": permanently_broken,
		"break_rounds_left": break_rounds_left,
		"recover_rounds_left": recover_rounds_left,
		"cycle_index": cycle_index,
		"modifiers": modifiers.duplicate(true),
		"statuses": statuses.duplicate(true),
	}


func load_dict(d: Dictionary) -> void:
	part = StringName(d["part"])
	stagger = d["stagger"]
	max_stagger = d["max_stagger"]
	shield = d["shield"]
	speed_min = d["speed_min"]
	speed_max = d["speed_max"]
	speed = d["speed"]
	speed_mod_next_round = d["speed_mod_next_round"]
	acted = d["acted"]
	intent = d["intent"].duplicate(true)
	broken = d["broken"]
	permanently_broken = d["permanently_broken"]
	break_rounds_left = d["break_rounds_left"]
	recover_rounds_left = d["recover_rounds_left"]
	cycle_index = d["cycle_index"]
	modifiers.assign(d["modifiers"].duplicate(true))
	statuses.assign(d["statuses"].duplicate(true))
