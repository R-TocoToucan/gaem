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
const APPLY_STATUS: StringName = &"apply_status"
const REMOVE_STATUS: StringName = &"remove_status"
const DRAW_PENALTY_NEXT_ROUND: StringName = &"draw_penalty_next_round"
const ENERGY_PENALTY_NEXT_ROUND: StringName = &"energy_penalty_next_round"
## Ops that act on EffectSpec.status.
const STATUS_OPS: Array[StringName] = [APPLY_STATUS, REMOVE_STATUS]
## Internal: a status reached its paralysis threshold. Used by StatusTrigger, never by content.
const PARALYZE: StringName = &"paralyze"
## Internal: applies a broken part's results. Used by BreakTrigger, never by content.
const BREAK_APPLY: StringName = &"break_apply"
const OPS: Array[StringName] = [
	DAMAGE,
	SHIELD,
	HEAL,
	DRAW_NEXT_ROUND,
	DELAY,
	HASTE_NEXT_ROUND,
	SLOW_NEXT_ROUND,
	APPLY_STATUS,
	REMOVE_STATUS,
	DRAW_PENALTY_NEXT_ROUND,
	ENERGY_PENALTY_NEXT_ROUND
]

## op -> func(session, source, target, amount, ctx) -> Array[Dictionary]
var _ops: Dictionary[StringName, Callable] = {}
## op -> func(session, source, target, amount, status, ctx) -> Array[Dictionary]
var _status_ops: Dictionary[StringName, Callable] = {}


func _init() -> void:
	_ops[DAMAGE] = _damage
	_ops[SHIELD] = _shield
	_ops[HEAL] = _heal
	_ops[DRAW_NEXT_ROUND] = _draw_next_round
	_ops[DELAY] = _delay
	_ops[HASTE_NEXT_ROUND] = _haste
	_ops[SLOW_NEXT_ROUND] = _slow
	_ops[BREAK_APPLY] = _break_apply
	_ops[DRAW_PENALTY_NEXT_ROUND] = _draw_penalty_next_round
	_ops[ENERGY_PENALTY_NEXT_ROUND] = _energy_penalty_next_round
	_status_ops[APPLY_STATUS] = _apply_status
	_status_ops[REMOVE_STATUS] = _remove_status
	_status_ops[PARALYZE] = _paralyze


static func is_op(op: StringName) -> bool:
	return OPS.has(op)


## Applies one op to one target (the caller already skipped down targets).
func apply(
	op: StringName,
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	amount: int,
	status: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	if _status_ops.has(op):
		return _status_ops[op].call(session, source, target, amount, status, ctx)
	assert(_ops.has(op), "apply: unknown op '%s'" % op)
	return _ops[op].call(session, source, target, amount, ctx)


func _damage(
	session: CombatSession, source: Dictionary, target: Dictionary, amount: int, ctx: CommandContext
) -> Array[Dictionary]:
	var unit: Object = UnitRef.unit_state(session.state, target)
	var holder: Object = UnitRef.hp_holder(session.state, target)
	var scaled: int = _scaled_damage(session, source, target, amount)
	var blocked: int = mini(unit.shield, scaled)
	unit.shield -= blocked
	var dealt: int = mini(holder.hp, scaled - blocked)
	holder.hp -= dealt
	var results: Array[Dictionary] = []
	_emit(
		results,
		ctx,
		EventTypes.DAMAGE_DEALT,
		{"source": source, "target": target, "amount": dealt, "blocked": blocked}
	)
	if dealt > 0 and not UnitRef.is_ally(target):
		_stagger(session.state, target, dealt, results, ctx)
	if dealt > 0 and holder.hp == 0:
		_down(session.state, target, results, ctx)
	return results


## base x (100 + attacker bonuses - penalties) / 100, then x (100 + target vulnerability) / 100.
## Integer division, never below 0. Statuses and kits add their percentages here.
static func _scaled_damage(
	session: CombatSession, source: Dictionary, target: Dictionary, base: int
) -> int:
	var state: CombatState = session.state
	var bonus: int = 0
	if source.get("side") == UnitRef.ENEMY:
		bonus -= UnitRef.unit_state(state, source).modifier_percent(BreakSpec.WEAKEN)
	# Damage over time has no source, so no attacker percentages.
	if not source.is_empty():
		bonus += Statuses.outgoing_percent(session, source)
	var vulnerability: int = 0
	if not UnitRef.is_ally(target):
		for part: PartState in state.enemies[target["enemy"]].parts:
			vulnerability += part.modifier_percent(BreakSpec.EXPOSE)
	vulnerability += Statuses.incoming_percent(session, target)
	var out: int = base * maxi(0, 100 + bonus) / 100
	return out * maxi(0, 100 + vulnerability) / 100


func _stagger(
	state: CombatState,
	target: Dictionary,
	dealt: int,
	results: Array[Dictionary],
	ctx: CommandContext
) -> void:
	var part: PartState = UnitRef.unit_state(state, target)
	var lowered: int = mini(part.stagger, dealt)
	if lowered == 0:
		return
	part.stagger -= lowered
	_emit(
		results,
		ctx,
		EventTypes.PART_STAGGERED,
		{"target": target, "amount": lowered, "stagger_left": part.stagger}
	)
	if part.stagger == 0:
		_emit(results, ctx, EventTypes.PART_BROKEN, {"target": target})


## The enemy is out of HP: every one of its parts goes down.
func _down(
	state: CombatState, target: Dictionary, results: Array[Dictionary], ctx: CommandContext
) -> void:
	if UnitRef.is_ally(target):
		_emit(results, ctx, EventTypes.UNIT_DOWN, {"unit": target})
		return
	for i: int in state.enemies[target["enemy"]].parts.size():
		_emit(results, ctx, EventTypes.UNIT_DOWN, {"unit": UnitRef.enemy_part(target["enemy"], i)})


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
	var unit: Object = UnitRef.hp_holder(session.state, target)
	var healed: int = mini(amount, unit.max_hp - unit.hp)
	unit.hp += healed
	var results: Array[Dictionary] = []
	_emit(results, ctx, EventTypes.HEALED, {"target": target, "amount": healed})
	return results


func _break_apply(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	_amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	PartBreaks.apply(session, target, ctx)
	return []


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


func _draw_penalty_next_round(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not UnitRef.is_ally(target):
		return results
	UnitRef.unit_state(session.state, target).draw_penalty_next_round += amount
	_emit(results, ctx, EventTypes.DRAW_PENALTY_ADDED, {"target": target, "amount": amount})
	return results


func _energy_penalty_next_round(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not UnitRef.is_ally(target):
		return results
	UnitRef.unit_state(session.state, target).energy_penalty_next_round += amount
	_emit(results, ctx, EventTypes.ENERGY_PENALTY_ADDED, {"target": target, "amount": amount})
	return results


func _apply_status(
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	amount: int,
	status: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	return Statuses.apply(session, source, target, status, amount, ctx)


func _remove_status(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	status: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	return Statuses.remove(session, target, status, amount, ctx)


func _paralyze(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	_amount: int,
	status: StringName,
	_ctx: CommandContext
) -> Array[Dictionary]:
	Statuses.paralyze(session, target, status)
	return []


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
