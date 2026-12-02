class_name GameCommand
extends RefCounted
## A request from outside core ("I want to do this"). `slot` is the character slot that issued it.

var type: StringName
var slot: int
var payload: Dictionary


func _init(p_type: StringName, p_slot: int, p_payload: Dictionary) -> void:
	assert(
		PlainData.is_plain(p_payload),
		"command payload must be plain data (int/string/bool/array/dict)"
	)
	type = p_type
	slot = p_slot
	payload = p_payload


func to_dict() -> Dictionary:
	return {"type": String(type), "slot": slot, "payload": payload.duplicate(true)}


static func from_dict(d: Dictionary) -> GameCommand:
	return GameCommand.new(StringName(d["type"]), d["slot"], d["payload"].duplicate(true))
