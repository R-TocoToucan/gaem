class_name GameEvent
extends RefCounted
## Something that happened ("damage dealt"). `seq` is its position in the event log,
## `cmd_index` the index of the command that caused it. Payload refers to things by ID, never by object.

var type: StringName
var seq: int
var cmd_index: int
var payload: Dictionary


func _init(p_type: StringName, p_seq: int, p_cmd_index: int, p_payload: Dictionary) -> void:
	assert(
		PlainData.is_plain(p_payload),
		"event payload must be plain data (int/string/bool/array/dict)"
	)
	type = p_type
	seq = p_seq
	cmd_index = p_cmd_index
	payload = p_payload


func to_dict() -> Dictionary:
	return {
		"type": String(type), "seq": seq, "cmd_index": cmd_index, "payload": payload.duplicate(true)
	}


static func from_dict(d: Dictionary) -> GameEvent:
	return GameEvent.new(
		StringName(d["type"]), d["seq"], d["cmd_index"], d["payload"].duplicate(true)
	)
