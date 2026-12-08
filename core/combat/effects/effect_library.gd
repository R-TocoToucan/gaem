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
## Internal: applies a broken part's results. Used by BreakTrigger, never by content.
const BREAK_APPLY: StringName = &"break_apply"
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
	_ops[BREAK_APPLY] = _break_apply


static func is_op(op: StringName) -> bool:
	return OPS.has(op)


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
	var holder: Object = UnitRef.hp_holder(session.state, target)
	var scaled: int = _scaled_damage(session.state, source, target, amount)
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
	state: CombatState, source: Dictionary, target: Dictionary, base: int
) -> int:
	var bonus: int = 0
	if source.get("side") == UnitRef.ENEMY:
		var attacker: PartState = UnitRef.unit_state(state, source)
		bonus = attacker.enrage_percent - attacker.modifier_percent(BreakSpec.WEAKEN)
	var vulnerability: int = 0
	if not UnitRef.is_ally(target):
		for part: PartState in state.enemies[target["enemy"]].parts:
			vulnerability += part.modifier_percent(BreakSpec.EXPOSE)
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
