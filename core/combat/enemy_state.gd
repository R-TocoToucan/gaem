class_name EnemyState
extends RefCounted
## One enemy in a combat. `index` is its position in the encounter.

var index: int = 0
var enemy: StringName = &""
var parts: Array[PartState] = []


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for p: PartState in parts:
		list.append(p.to_dict())
	return {"index": index, "enemy": String(enemy), "parts": list}


func load_dict(d: Dictionary) -> void:
	index = d["index"]
	enemy = StringName(d["enemy"])
	parts.clear()
	for entry: Dictionary in d["parts"]:
		var p: PartState = PartState.new()
		p.load_dict(entry)
		parts.append(p)
