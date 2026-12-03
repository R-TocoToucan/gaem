class_name EventLog
extends RefCounted
## Every event, in order. `seq` counts from 0.

var _events: Array[GameEvent] = []


func size() -> int:
	return _events.size()


func append(event: GameEvent) -> void:
	assert(event.seq == _events.size(), "event seq must equal its log position")
	_events.append(event)


func at(index: int) -> GameEvent:
	return _events[index]


func to_array() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for event: GameEvent in _events:
		out.append(event.to_dict())
	return out


## Replaces the log with events from to_array() output.
func load_array(arr: Array) -> void:
	_events.clear()
	for d: Dictionary in arr:
		_events.append(GameEvent.from_dict(d))
