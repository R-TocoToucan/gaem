class_name CombatPlayback
extends Node
## The playback queue (combat-presentation, section 2). Core events are appended as they arrive;
## beats then run one after another. Core state is already final, so `*_lag` tell the screen how
## much of each shown number the queued events have not yet taken off.

signal beat_started(beat: Dictionary)
## After every event, so the screen redraws the numbers that event moved.
signal event_finished
signal drained

## Playback speed multiplier (x1, x2, x4).
var speed: int = 1

var _session: CombatSession
var _config: PresentationConfig
var _queue: Array[GameEvent] = []
var _current: GameEvent = null
var _left: float = 0.0


## Key of a unit ref for dictionaries.
static func unit_key(ref: Dictionary) -> String:
	if UnitRef.is_ally(ref):
		return "a%d" % ref["slot"]
	return "e%d_%d" % [ref["enemy"], ref["part"]]


## Key of whoever holds the unit's HP (an enemy's parts share it).
static func hp_key(ref: Dictionary) -> String:
	if UnitRef.is_ally(ref):
		return "a%d" % ref["slot"]
	return "e%d" % ref["enemy"]


func setup(session: CombatSession, config: PresentationConfig) -> void:
	_session = session
	_config = config
	clear()


func clear() -> void:
	_queue.clear()
	_current = null
	_left = 0.0


func enqueue(event: GameEvent) -> void:
	_queue.append(event)


func busy() -> bool:
	return _current != null or not _queue.is_empty()


## Drops everything still queued; the screen then redraws the final state.
func skip() -> void:
	if busy():
		clear()
		drained.emit()


func hp_lag(ref: Dictionary) -> int:
	var key: String = hp_key(ref)
	var lag: int = 0
	for event: GameEvent in _pending():
		var p: Dictionary = event.payload
		if event.type == EventTypes.DAMAGE_DEALT and hp_key(p["target"]) == key:
			lag += p["amount"]
		elif event.type == EventTypes.HEALED and hp_key(p["target"]) == key:
			lag -= p["amount"]
	return lag


func shield_lag(ref: Dictionary) -> int:
	var key: String = unit_key(ref)
	var lag: int = 0
	for event: GameEvent in _pending():
		var p: Dictionary = event.payload
		if event.type == EventTypes.DAMAGE_DEALT and unit_key(p["target"]) == key:
			lag += p["blocked"]
		elif event.type == EventTypes.SHIELD_GAINED and unit_key(p["target"]) == key:
			lag -= p["amount"]
	return lag


func stagger_lag(ref: Dictionary) -> int:
	var key: String = unit_key(ref)
	var lag: int = 0
	for event: GameEvent in _pending():
		if event.type == EventTypes.PART_STAGGERED and unit_key(event.payload["target"]) == key:
			lag += event.payload["amount"]
	return lag


func _process(delta: float) -> void:
	var budget: float = delta * speed
	while true:
		if _current == null:
			if _queue.is_empty():
				return
			_current = _queue.pop_front()
			var beat: Dictionary = CombatBeats.beat(_session, _config, _current)
			_left = _duration(beat)
			if not beat.is_empty():
				beat_started.emit(beat)
		if _left > budget:
			_left -= budget
			return
		budget -= _left
		_current = null
		event_finished.emit()
		if _queue.is_empty():
			drained.emit()


func _duration(beat: Dictionary) -> float:
	if beat.is_empty():
		return 0.0
	return _config.beat_seconds + (_config.hitstop_seconds if beat["hitstop"] else 0.0)


func _pending() -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	if _current != null:
		out.append(_current)
	out.append_array(_queue)
	return out
