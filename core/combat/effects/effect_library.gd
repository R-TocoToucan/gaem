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
const GAUGE_ADD: StringName = &"gauge_add"
const GAUGE_REDUCE: StringName = &"gauge_reduce"
const GAUGE_CONSUME: StringName = &"gauge_consume"
const SUMMON_ENEMY: StringName = &"summon_enemy"
## Ops that act on EffectSpec.gauge.
const GAUGE_OPS: Array[StringName] = [GAUGE_ADD, GAUGE_REDUCE, GAUGE_CONSUME]
## Internal: a gauge reached its max and goes to its reset value. Used by GaugeTrigger.
const GAUGE_RESET: StringName = &"gauge_reset"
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
	ENERGY_PENALTY_NEXT_ROUND,
	GAUGE_ADD,
	GAUGE_REDUCE,
	GAUGE_CONSUME,
	SUMMON_ENEMY
]

## op -> func(session, source, target, amount, ctx) -> Array[Dictionary]
var _ops: Dictionary[StringName, Callable] = {}
## Ops that also need an ID from the spec (status, gauge, or enemy).
## op -> func(session, source, target, amount, ref, ctx) -> Array[Dictionary]
var _ref_ops: Dictionary[StringName, Callable] = {}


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
	_ref_ops[APPLY_STATUS] = _apply_status
	_ref_ops[REMOVE_STATUS] = _remove_status
	_ref_ops[PARALYZE] = _paralyze
	_ref_ops[GAUGE_ADD] = Gauges.add
	_ref_ops[GAUGE_REDUCE] = Gauges.reduce
	_ref_ops[GAUGE_CONSUME] = Gauges.consume
	_ref_ops[GAUGE_RESET] = Gauges.reset
	_ref_ops[SUMMON_ENEMY] = _summon_enemy


static func is_op(op: StringName) -> bool:
	return OPS.has(op)


## True for ops that act on the battlefield, not on a unit: they run once and ignore the targets.
static func is_targetless(op: StringName) -> bool:
	return op == SUMMON_ENEMY


## Applies one spec to one target (the caller already skipped down targets): its hits, then the
## chain hits of the card, then recoil.
func apply(
	spec: EffectSpec,
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	ctx: CommandContext
) -> Array[Dictionary]:
	var amount: int = EffectConditions.scaled_amount(session, spec, source)
	var results: Array[Dictionary] = []
	for i: int in spec.hits:
		results.append_array(_apply_once(spec, session, source, target, amount, ctx))
	if spec.target == EffectTargets.CHOSEN:
		_chain(spec, session, source, amount, ctx, results)
	if spec.recoil_percent > 0:
		_recoil(spec, session, source, ctx, results)
	return results


## The card's chain hits: more damage on the rolled parts, and its statuses on every one of them.
func _chain(
	spec: EffectSpec,
	session: CombatSession,
	source: Dictionary,
	amount: int,
	ctx: CommandContext,
	results: Array[Dictionary]
) -> void:
	if spec.chain == 0 and spec.op != APPLY_STATUS:
		return
	for hit: Dictionary in session.play.chain_hits:
		if UnitRef.is_down(session.state, hit["target"]):
			continue
		var part_amount: int = amount
		if spec.chain > 0 and hit["repeat"]:
			part_amount = amount * session.rules.chain_repeat_percent / 100
		results.append_array(_apply_once(spec, session, source, hit["target"], part_amount, ctx))


## The source takes a share of the HP damage `results` hold (the effect's own hits).
func _recoil(
	spec: EffectSpec,
	session: CombatSession,
	source: Dictionary,
	ctx: CommandContext,
	results: Array[Dictionary]
) -> void:
	var dealt: int = 0
	for result: Dictionary in results:
		if result["type"] == EventTypes.DAMAGE_DEALT:
			dealt += result["payload"]["amount"]
	var share: int = dealt * spec.recoil_percent / 100
	if share > 0 and not UnitRef.is_down(session.state, source):
		results.append_array(_hit(session, source, source, share, true, ctx))


func _apply_once(
	spec: EffectSpec,
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	if _ref_ops.has(spec.op):
		var ref: StringName = spec.status
		if GAUGE_OPS.has(spec.op) or spec.op == GAUGE_RESET:
			ref = spec.gauge
		elif spec.op == SUMMON_ENEMY:
			ref = spec.enemy
		return _ref_ops[spec.op].call(session, source, target, amount, ref, ctx)
	assert(_ops.has(spec.op), "apply: unknown op '%s'" % spec.op)
	return _ops[spec.op].call(session, source, target, amount, ctx)


func _damage(
	session: CombatSession, source: Dictionary, target: Dictionary, amount: int, ctx: CommandContext
) -> Array[Dictionary]:
	var scaled: int = _scaled_damage(session, source, target, amount)
	# Damage with no source (damage over time, gauge effects) ignores flat banner terms.
	if not source.is_empty() and UnitRef.is_ally(target):
		scaled = maxi(0, scaled - Banners.flat(session, BannerModifier.INCOMING_FLAT))
	return _hit(session, source, target, scaled, false, ctx)


## Lands `scaled` damage. Recoil is the source's own damage, flagged so gauges count it as recoil.
func _hit(
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	scaled: int,
	recoil: bool,
	ctx: CommandContext
) -> Array[Dictionary]:
	var unit: Object = UnitRef.unit_state(session.state, target)
	var holder: Object = UnitRef.hp_holder(session.state, target)
	var blocked: int = mini(unit.shield, scaled)
	unit.shield -= blocked
	var dealt: int = mini(holder.hp, scaled - blocked)
	# Before the HP drops, so a lethal hit that is survived never produces unit.down.
	var survived: bool = (
		dealt > 0
		and dealt == holder.hp
		and UnitRef.is_ally(target)
		and Gauges.use_last_stand(session, unit)
	)
	if survived:
		dealt -= 1
	holder.hp -= dealt
	var results: Array[Dictionary] = []
	var payload: Dictionary = {
		"source": source, "target": target, "amount": dealt, "blocked": blocked
	}
	if recoil:
		payload["recoil"] = true
	record(results, ctx, EventTypes.DAMAGE_DEALT, payload)
	if survived:
		record(results, ctx, EventTypes.LAST_STAND_USED, {"slot": target["slot"]})
	if dealt > 0 and not UnitRef.is_ally(target):
		_stagger(session.state, target, dealt, results, ctx)
	if dealt > 0 and holder.hp == 0:
		_down(session.state, target, results, ctx)
	return results


## (base + attacker flat) x (100 + attacker bonuses - penalties) / 100, then
## x (100 + target vulnerability) / 100. Integer division, never below 0. Statuses and kits add
## their percentages here; the caller takes off the target's flat reduction.
static func _scaled_damage(
	session: CombatSession, source: Dictionary, target: Dictionary, base: int
) -> int:
	var state: CombatState = session.state
	var bonus: int = Gauges.percent(session, source, GaugeModifier.OUTGOING_PERCENT)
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
	vulnerability += Gauges.percent(session, target, GaugeModifier.INCOMING_PERCENT)
	if not source.is_empty() and UnitRef.is_ally(source):
		base += Banners.flat(session, BannerModifier.OUTGOING_FLAT)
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
	record(
		results,
		ctx,
		EventTypes.PART_STAGGERED,
		{"target": target, "amount": lowered, "stagger_left": part.stagger}
	)
	if part.stagger == 0:
		record(results, ctx, EventTypes.PART_BROKEN, {"target": target})


## The enemy is out of HP: every one of its parts goes down.
func _down(
	state: CombatState, target: Dictionary, results: Array[Dictionary], ctx: CommandContext
) -> void:
	if UnitRef.is_ally(target):
		record(results, ctx, EventTypes.UNIT_DOWN, {"unit": target})
		return
	for i: int in state.enemies[target["enemy"]].parts.size():
		record(results, ctx, EventTypes.UNIT_DOWN, {"unit": UnitRef.enemy_part(target["enemy"], i)})


func _shield(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	UnitRef.unit_state(session.state, target).shield += amount
	var results: Array[Dictionary] = []
	record(results, ctx, EventTypes.SHIELD_GAINED, {"target": target, "amount": amount})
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
	record(results, ctx, EventTypes.HEALED, {"target": target, "amount": healed})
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
	record(results, ctx, EventTypes.DRAW_BONUS_ADDED, {"target": target, "amount": amount})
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
	record(results, ctx, EventTypes.DRAW_PENALTY_ADDED, {"target": target, "amount": amount})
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
	record(results, ctx, EventTypes.ENERGY_PENALTY_ADDED, {"target": target, "amount": amount})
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


func _summon_enemy(
	session: CombatSession,
	_source: Dictionary,
	_target: Dictionary,
	_amount: int,
	enemy: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	var state: CombatState = session.state
	# Not in this round's timeline and without an intent, so it acts from the next round.
	state.enemies.append(CombatSetup.make_enemy(session.registry, state.enemies.size(), enemy))
	var results: Array[Dictionary] = []
	record(
		results,
		ctx,
		EventTypes.ENEMY_SUMMONED,
		{"enemy": String(enemy), "index": state.enemies.size() - 1}
	)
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
	record(results, ctx, EventTypes.SPEED_MOD_ADDED, {"target": target, "delta": delta})
	return results


## Emits the event and records it as a result for triggers.
static func record(
	results: Array[Dictionary], ctx: CommandContext, type: StringName, payload: Dictionary
) -> void:
	ctx.emit_event(type, payload)
	results.append({"type": type, "payload": payload})
