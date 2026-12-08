class_name StatusTrigger
extends Trigger
## The event-driven part of a status instance: registered when the status is first applied to its
## holder, unregistered when the instance goes. Passive statuses need none (see Statuses).

var _state: CombatState
var _def: StatusDef


func _init(state: CombatState, holder: Dictionary, def: StatusDef) -> void:
	_state = state
	_def = def
	source = holder
	listens_to = (
		EventTypes.ROUND_ENDED
		if def.behavior == StatusDef.DAMAGE_OVER_TIME
		else EventTypes.STATUS_APPLIED
	)


func react(event: Dictionary) -> Array[QueuedEffect]:
	var spec: EffectSpec = EffectSpec.new()
	var held: int = Statuses.stacks(_state, source, _def)
	if _def.behavior == StatusDef.DAMAGE_OVER_TIME:
		if held <= 0:
			return []
		spec.op = EffectLibrary.DAMAGE
		spec.amount = Statuses.dot_amount(_state, source, _def)
		# No attacker: damage-over-time ignores outgoing percentages.
		return [QueuedEffect.new(spec, {}, [source] as Array[Dictionary])]
	var payload: Dictionary = event["payload"]
	if (
		payload["status"] != String(_def.id)
		or Statuses.holder_ref(payload["target"], _def) != source
	):
		return []
	var step: int = Statuses.step(_state, source, _def)
	if held < _def.thresholds[step]:
		return []
	spec.op = EffectLibrary.PARALYZE
	spec.status = _def.id
	return [QueuedEffect.new(spec, source, [source] as Array[Dictionary])]
