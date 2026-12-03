class_name EffectLibrary
extends RefCounted
## The only code that changes HP, shield, speed, or draws through effects (ADR-003).
## Each op returns its result events as {type, payload} so triggers can react to them.

const DAMAGE: StringName = &"damage"
const SHIELD: StringName = &"shield"
const HEAL: StringName = &"heal"
const DRAW_NEXT_ROUND: StringName = &"draw_next_round"
const DELAY: StringName = &"delay"
const HASTE_NEXT_ROUND: StringName = &"haste_next_round"
const SLOW_NEXT_ROUND: StringName = &"slow_next_round"
const OPS: Array[StringName] = [
	DAMAGE, SHIELD, HEAL, DRAW_NEXT_ROUND, DELAY, HASTE_NEXT_ROUND, SLOW_NEXT_ROUND
]

## op -> func(session, source, target, amount, ctx) -> Array[Dictionary]
var _ops: Dictionary[StringName, Callable] = {}


func _init() -> void:
	_ops[DAMAGE] = _damage
	_ops[SHIELD] = _shield
	_ops[HEAL] = _heal
	_ops[DRAW_NEXT_ROUND] = _draw_next_round
	_ops[DELAY] = _delay
	_ops[HASTE_NEXT_ROUND] = _haste
	_ops[SLOW_NEXT_ROUND] = _slow


static func is_op(op: StringName) -> bool:
	return OPS.has(op)


func has_op(op: StringName) -> bool:
	return _ops.has(op)


## Applies one op to one target (the caller already skipped down targets).
func apply(
	op: StringName,
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	assert(_ops.has(op), "apply: unknown op '%s'" % op)
	return _ops[op].call(session, source, target, amount, ctx)


func _damage(
	session: CombatSession, source: Dictionary, target: Dictionary, amount: int, ctx: CommandContext
) -> Array[Dictionary]:
	var unit: Object = UnitRef.unit_state(session.state, target)
	var blocked: int = mini(unit.shield, amount)
	unit.shield -= blocked
	var dealt: int = mini(unit.hp, amount - blocked)
	unit.hp -= dealt
	var results: Array[Dictionary] = []
	_emit(
		results,
		ctx,
		EventTypes.DAMAGE_DEALT,
		{"source": source, "target": target, "amount": dealt, "blocked": blocked}
	)
	if dealt > 0 and unit.hp == 0:
		_emit(results, ctx, EventTypes.UNIT_DOWN, {"unit": target})
	return results


func _shield(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	UnitRef.unit_state(session.state, target).shield += amount
	var results: Array[Dictionary] = []
	_emit(results, ctx, EventTypes.SHIELD_GAINED, {"target": target, "amount": amount})
	return results


func _heal(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var unit: Object = UnitRef.unit_state(session.state, target)
	var healed: int = mini(amount, unit.max_hp - unit.hp)
	unit.hp += healed
	var results: Array[Dictionary] = []
	_emit(results, ctx, EventTypes.HEALED, {"target": target, "amount": healed})
	return results


func _draw_next_round(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not UnitRef.is_ally(target):
		return results
	UnitRef.unit_state(session.state, target).draw_bonus_next_round += amount
	_emit(results, ctx, EventTypes.DRAW_BONUS_ADDED, {"target": target, "amount": amount})
	return results


func _delay(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var state: CombatState = session.state
	var in_timeline: bool = state.timeline.has(target)
	TurnOrder.set_speed(session, target, UnitRef.speed(state, target) - amount, ctx)
	var results: Array[Dictionary] = []
	if in_timeline:
		results.append(
			{"type": EventTypes.TIMELINE_CHANGED, "payload": {"timeline": state.timeline}}
		)
	return results


func _haste(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	return _speed_mod(session, target, amount, ctx)


func _slow(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	return _speed_mod(session, target, -amount, ctx)


func _speed_mod(
	session: CombatSession, target: Dictionary, delta: int, ctx: CommandContext
) -> Array[Dictionary]:
	TurnOrder.add_next_round_speed(session, target, delta)
	var results: Array[Dictionary] = []
	_emit(results, ctx, EventTypes.SPEED_MOD_ADDED, {"target": target, "delta": delta})
	return results


## Emits the event and records it as a result for triggers.
func _emit(
	results: Array[Dictionary], ctx: CommandContext, type: StringName, payload: Dictionary
) -> void:
	ctx.emit_event(type, payload)
	results.append({"type": type, "payload": payload})
