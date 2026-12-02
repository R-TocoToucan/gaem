class_name CommandLog
extends RefCounted
## Every processed command in processing order, rejected ones included.
## Commands submitted while another command was being processed are marked derived: a handler
## re-creates them when the log is replayed, so replay input is external_to_array().

var _entries: Array[Dictionary] = []
var _derived: Array[bool] = []


func append(cmd: GameCommand, derived: bool) -> void:
	_entries.append(cmd.to_dict())
	_derived.append(derived)


func size() -> int:
	return _entries.size()


## All processed commands, in order.
func to_array() -> Array[Dictionary]:
	return _entries.duplicate(true)


## Only commands submitted from outside (not from a handler or listener). Feed these to replay.
func external_to_array() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in _entries.size():
		if not _derived[i]:
			out.append(_entries[i].duplicate(true))
	return out
