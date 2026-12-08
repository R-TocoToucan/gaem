class_name EnemyState
extends RefCounted
## One enemy in a combat. `index` is its position in the encounter.

var index: int = 0
var enemy: StringName = &""
## Shared by all parts; 0 = defeated (every part is down).
var hp: int = 0
var max_hp: int = 0
var parts: Array[PartState] = []
## Statuses held by the whole enemy rather than one part (paralysis).
var statuses: Array[Dictionary] = []
## Set by paralysis: the next part action that would run is cancelled instead.
var cancel_next_action: bool = false


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for p: PartState in parts:
		list.append(p.to_dict())
	return {
		"index": index,
		"enemy": String(enemy),
		"hp": hp,
		"max_hp": max_hp,
		"parts": list,
		"statuses": statuses.duplicate(true),
		"cancel_next_action": cancel_next_action,
	}


func load_dict(d: Dictionary) -> void:
	index = d["index"]
	enemy = StringName(d["enemy"])
	hp = d["hp"]
	max_hp = d["max_hp"]
	statuses.assign(d["statuses"].duplicate(true))
	cancel_next_action = d["cancel_next_action"]
	parts.clear()
	for entry: Dictionary in d["parts"]:
		var p: PartState = PartState.new()
		p.load_dict(entry)
		parts.append(p)
