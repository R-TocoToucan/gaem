class_name SlotTable
extends RefCounted
## Which controller kind and which player stand behind each character slot. Any number of slots.

## slot -> {"kind": StringName, "player": int}
var _slots: Dictionary[int, Dictionary] = {}


func set_slot(slot: int, kind: StringName, player: int) -> void:
	assert(slot >= 0, "set_slot: slot must be >= 0")
	assert(ControllerKinds.is_valid(kind), "set_slot: unknown kind '%s'" % kind)
	assert(player >= 0, "set_slot: player must be >= 0")
	_slots[slot] = {"kind": kind, "player": player}


func has_slot(slot: int) -> bool:
	return _slots.has(slot)


func kind_of(slot: int) -> StringName:
	assert(_slots.has(slot), "kind_of: unknown slot %d" % slot)
	return _slots[slot]["kind"]


func player_of(slot: int) -> int:
	assert(_slots.has(slot), "player_of: unknown slot %d" % slot)
	return _slots[slot]["player"]


## All slots, ascending.
func slots() -> Array[int]:
	var out: Array[int] = []
	out.assign(_slots.keys())
	out.sort()
	return out


## Slots one player controls, ascending.
func slots_of_player(player: int) -> Array[int]:
	var out: Array[int] = []
	for slot: int in slots():
		if _slots[slot]["player"] == player:
			out.append(slot)
	return out


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for slot: int in slots():
		var entry: Dictionary = _slots[slot]
		list.append({"slot": slot, "kind": String(entry["kind"]), "player": entry["player"]})
	return {"slots": list}


func load_dict(d: Dictionary) -> void:
	_slots.clear()
	for entry: Dictionary in d["slots"]:
		set_slot(entry["slot"], StringName(entry["kind"]), entry["player"])
