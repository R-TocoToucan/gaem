class_name CombatState
extends RefCounted
## Everything about one combat. Plain data only (ADR-001, ADR-005).

## Set by combat.begin; a combat begins once.
var began: bool = false
var round: int = 0
## Next unused card instance ID. Instance IDs are unique within a combat.
var next_card_instance: int = 1
var allies: Array[AllyState] = []
var enemies: Array[EnemyState] = []


func to_dict() -> Dictionary:
	var ally_list: Array[Dictionary] = []
	for a: AllyState in allies:
		ally_list.append(a.to_dict())
	var enemy_list: Array[Dictionary] = []
	for e: EnemyState in enemies:
		enemy_list.append(e.to_dict())
	return {
		"began": began,
		"round": round,
		"next_card_instance": next_card_instance,
		"allies": ally_list,
		"enemies": enemy_list,
	}


func load_dict(d: Dictionary) -> void:
	began = d["began"]
	round = d["round"]
	next_card_instance = d["next_card_instance"]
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
