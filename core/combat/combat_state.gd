class_name CombatState
extends RefCounted
## Everything about one combat. Plain data only (ADR-001, ADR-005).

const PHASE_SETUP: StringName = &"setup"
const PHASE_ACTIONS: StringName = &"actions"
const PHASE_WON: StringName = &"won"
const PHASE_LOST: StringName = &"lost"

## setup = not begun; combat.begin moves to actions; won / lost end the combat.
var phase: StringName = PHASE_SETUP
var round: int = 0
## Next unused card instance ID. Instance IDs are unique within a combat.
var next_card_instance: int = 1
## Battlefield gauge values {gauge ID: value}; a gauge with no entry is at 0.
var field_gauges: Dictionary = {}
var allies: Array[AllyState] = []
var enemies: Array[EnemyState] = []
## Unit refs (see UnitRef) still to act this round, in order.
var timeline: Array[Dictionary] = []
## The unit acting now; empty if none.
var current: Dictionary = {}


func to_dict() -> Dictionary:
	var ally_list: Array[Dictionary] = []
	for a: AllyState in allies:
		ally_list.append(a.to_dict())
	var enemy_list: Array[Dictionary] = []
	for e: EnemyState in enemies:
		enemy_list.append(e.to_dict())
	return {
		"phase": String(phase),
		"round": round,
		"next_card_instance": next_card_instance,
		"field_gauges": field_gauges.duplicate(),
		"allies": ally_list,
		"enemies": enemy_list,
		"timeline": timeline.duplicate(true),
		"current": current.duplicate(true),
	}


func load_dict(d: Dictionary) -> void:
	phase = StringName(d["phase"])
	round = d["round"]
	next_card_instance = d["next_card_instance"]
	field_gauges = d["field_gauges"].duplicate()
	allies.clear()
	for entry: Dictionary in d["allies"]:
		var a: AllyState = AllyState.new()
		a.load_dict(entry)
		allies.append(a)
	enemies.clear()
	for entry: Dictionary in d["enemies"]:
		var e: EnemyState = EnemyState.new()
		e.load_dict(entry)
		enemies.append(e)
	timeline.assign(d["timeline"].duplicate(true))
	current = d["current"].duplicate(true)
