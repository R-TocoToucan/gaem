class_name EnemyState
extends RefCounted
## One enemy in a combat. `index` is its position in the encounter.

var index: int = 0
var enemy: StringName = &""
## Shared by all parts; 0 = defeated (every part is down).
var hp: int = 0
var max_hp: int = 0
var parts: Array[PartState] = []


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for p: PartState in parts:
		list.append(p.to_dict())
	return {"index": index, "enemy": String(enemy), "hp": hp, "max_hp": max_hp, "parts": list}


func load_dict(d: Dictionary) -> void:
	index = d["index"]
	enemy = StringName(d["enemy"])
	hp = d["hp"]
	max_hp = d["max_hp"]
	parts.clear()
	for entry: Dictionary in d["parts"]:
		var p: PartState = PartState.new()
		p.load_dict(entry)
		parts.append(p)
