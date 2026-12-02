class_name CommandContext
extends RefCounted
## Handed to a command handler. Events emitted here are held until the command finishes.
##
## Handler rule: validate everything first, then change state. `reject` is only legal during
## validation, i.e. before any event is emitted. Rejecting after emitting would drop events while
## the state they describe has already changed, so it fails an assert.

var cmd_index: int

var _pending: Array[Dictionary] = []
var _rejected: bool = false
var _reject_reason: StringName = &""


func _init(p_cmd_index: int) -> void:
	cmd_index = p_cmd_index


func emit_event(type: StringName, payload: Dictionary = {}) -> void:
	assert(not _rejected, "emit_event after reject: a rejected command emits nothing else")
	assert(
		PlainData.is_plain(payload), "event payload must be plain data (int/string/bool/array/dict)"
	)
	_pending.append({"type": type, "payload": payload.duplicate(true)})


func reject(reason: StringName) -> void:
	assert(_pending.is_empty(), "reject after emit_event: validate before mutating state")
	assert(not _rejected, "reject called twice")
	_rejected = true
	_reject_reason = reason


func is_rejected() -> bool:
	return _rejected


func reject_reason() -> StringName:
	return _reject_reason


## Events emitted so far, as {type, payload} entries in order.
func pending_events() -> Array[Dictionary]:
	return _pending
