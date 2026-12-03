class_name CommandLog
extends RefCounted
## Every processed command in processing order, rejected ones included.
## Commands submitted by a handler are marked derived: the handler re-creates them when the log
## is replayed, so replay input is external_to_array(). Listener submissions are external.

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


## Commands not submitted by a handler (input, network, AI, listeners). Feed these to replay.
func external_to_array() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in _entries.size():
		if not _derived[i]:
			out.append(_entries[i].duplicate(true))
	return out


## Everything needed to restore the log, derived flags included (plain data).
func to_dict() -> Dictionary:
	return {"entries": to_array(), "derived": _derived.duplicate()}


func load_dict(d: Dictionary) -> void:
	_entries.clear()
	_derived.clear()
	for entry: Dictionary in d["entries"]:
		_entries.append(entry.duplicate(true))
	for flag: bool in d["derived"]:
		_derived.append(flag)
