class_name TriggerPipeline
extends RefCounted
## One FIFO effect queue per command, breadth-first reactions, 200-effect cap (ADR-003).

const MAX_EFFECTS: int = 200

var library: EffectLibrary = EffectLibrary.new()

var _triggers: Array[Trigger] = []
var _next_id: int = 1


func register(trigger: Trigger) -> void:
	trigger.id = _next_id
	_next_id += 1
	_triggers.append(trigger)


func unregister(id: int) -> void:
	for i: int in _triggers.size():
		if _triggers[i].id == id:
			_triggers.remove_at(i)
			return


## Runs `initial` and every reaction to it. Effects never reject: they apply or skip.
func run(session: CombatSession, initial: Array[QueuedEffect], ctx: CommandContext) -> void:
	_drain(session, initial.duplicate(), ctx)


## Emits an event that no effect produced (like round end) and runs the reactions to it.
func announce(
	session: CombatSession, type: StringName, payload: Dictionary, ctx: CommandContext
) -> void:
	ctx.emit_event(type, payload)
	var results: Array[Dictionary] = [{"type": type, "payload": payload}]
	_drain(session, _reactions(session.state, results), ctx)


func _drain(session: CombatSession, queue: Array[QueuedEffect], ctx: CommandContext) -> void:
	var executed: int = 0
	while not queue.is_empty():
		if executed >= MAX_EFFECTS:
			ctx.emit_event(EventTypes.CHAIN_CAPPED, {"count": executed})
			return
		var queued: QueuedEffect = queue.pop_front()
		executed += 1
		var results: Array[Dictionary] = []
		if not EffectConditions.holds(
			session.state, session.registry, session.play, queued.spec.condition, queued.source
		):
			continue
		if EffectLibrary.is_targetless(queued.spec.op):
			results.append_array(library.apply(queued.spec, session, queued.source, {}, ctx))
		else:
			for target: Dictionary in queued.targets:
				if not target.is_empty() and UnitRef.is_down(session.state, target):
					continue
				results.append_array(
					library.apply(queued.spec, session, queued.source, target, ctx)
				)
		queue.append_array(_reactions(session.state, results))


## Reactions to `results`: priority (high first), then unit order, then registration order.
func _reactions(state: CombatState, results: Array[Dictionary]) -> Array[QueuedEffect]:
	var hits: Array[Dictionary] = []
	for i: int in results.size():
		for trigger: Trigger in _triggers:
			if trigger.listens_to == results[i]["type"]:
				hits.append({"trigger": trigger, "event": results[i], "index": i})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _hit_before(state, a, b))
	var out: Array[QueuedEffect] = []
	for hit: Dictionary in hits:
		out.append_array(hit["trigger"].react(hit["event"]))
	return out


func _hit_before(state: CombatState, a: Dictionary, b: Dictionary) -> bool:
	var ta: Trigger = a["trigger"]
	var tb: Trigger = b["trigger"]
	if ta.priority != tb.priority:
		return ta.priority > tb.priority
	if ta.source != tb.source:
		# A battlefield trigger (no source) reacts before the units'.
		if ta.source.is_empty() or tb.source.is_empty():
			return ta.source.is_empty()
		return TurnOrder.before(state, ta.source, tb.source)
	if ta.id != tb.id:
		return ta.id < tb.id
	return a["index"] < b["index"]
