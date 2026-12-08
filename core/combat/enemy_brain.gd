class_name EnemyBrain
extends RefCounted
## Enemy behavior: each part cycles through its actions, one per round (enemy-ai).
## Intents are fixed at round start and visible to the player.


## Round start, after speeds are rolled: every living, enabled part picks its action and targets.
static func plan_round(session: CombatSession, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	for e: EnemyState in state.enemies:
		for i: int in e.parts.size():
			var part: PartState = e.parts[i]
			part.intent = {}
			if e.hp <= 0 or part.is_disabled():
				continue
			var actions: Array[EnemyActionSpec] = _cycle(session, e, i, part.permanently_broken)
			var index: int = part.cycle_index % actions.size()
			part.cycle_index += 1
			var unit: Dictionary = UnitRef.enemy_part(e.index, i)
			var targets: Array[Dictionary] = _targets(session, actions[index].target_rule, unit)
			part.intent = {"action": index, "broken": part.permanently_broken, "targets": targets}
			var effects: Array[Dictionary] = []
			for spec: EffectSpec in actions[index].effects:
				effects.append({"op": String(spec.op), "amount": spec.amount})
			ctx.emit_event(
				EventTypes.ENEMY_INTENT,
				{
					"unit": unit,
					"action": index,
					"targets": targets.duplicate(true),
					"effects": effects
				}
			)


## The action a part has planned (read by the UI); null when it has no intent.
static func intent_action(session: CombatSession, unit: Dictionary) -> EnemyActionSpec:
	var part: PartState = UnitRef.unit_state(session.state, unit)
	if part.intent.is_empty():
		return null
	var enemy: EnemyState = session.state.enemies[unit["enemy"]]
	return _cycle(session, enemy, unit["part"], part.intent["broken"])[part.intent["action"]]


## A part's turn: apply its intent through the pipeline, then check for win or loss.
static func act(session: CombatSession, unit: Dictionary, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var part: PartState = UnitRef.unit_state(state, unit)
	if part.intent.is_empty():
		return
	var enemy: EnemyState = state.enemies[unit["enemy"]]
	if enemy.cancel_next_action:
		enemy.cancel_next_action = false
		part.intent = {}
		ctx.emit_event(EventTypes.ENEMY_ACTION_CANCELED, {"unit": unit})
		return
	var index: int = part.intent["action"]
	var action: EnemyActionSpec = intent_action(session, unit)
	var taunter: Dictionary = _taunter_for(session, action.target_rule, unit)
	var targets: Array[Dictionary] = [taunter]
	if taunter.is_empty():
		targets = _live_targets(session, action.target_rule, unit, part.intent["targets"])
	var queue: Array[QueuedEffect] = []
	for spec: EffectSpec in action.effects:
		queue.append(QueuedEffect.new(spec, unit, targets))
	part.intent = {}
	ctx.emit_event(EventTypes.ENEMY_ACTED, {"unit": unit, "action": index})
	session.pipeline.run(session, queue, ctx)
	if not taunter.is_empty():
		Statuses.consume(session, unit, StatusDef.TAUNT, ctx)
	Statuses.end_action(session, unit, action.effects, ctx)
	TurnOrder.check_end(state, ctx)


## Planned targets that are still up; if none are left, the rule picks again.
static func _live_targets(
	session: CombatSession, rule: StringName, unit: Dictionary, planned: Array
) -> Array[Dictionary]:
	if EnemyActionSpec.GROUP_RULES.has(rule):
		return _targets(session, rule, unit)
	var alive: Array[Dictionary] = []
	for target: Dictionary in planned:
		if not UnitRef.is_down(session.state, target):
			alive.append(target)
	if alive.is_empty():
		return _targets(session, rule, unit)
	return alive


static func _targets(
	session: CombatSession, rule: StringName, unit: Dictionary
) -> Array[Dictionary]:
	var living: Array[Dictionary] = []
	for a: AllyState in session.state.allies:
		if a.hp > 0:
			living.append(UnitRef.ally(a.slot))
	var own: EnemyState = session.state.enemies[unit["enemy"]]
	var out: Array[Dictionary] = []
	var taunter: Dictionary = _taunter_for(session, rule, unit)
	if not taunter.is_empty():
		out.append(taunter)
		return out
	match rule:
		EnemyActionSpec.SELF:
			out.append(unit)
		EnemyActionSpec.ALL_ALLIES:
			out.append_array(living)
		EnemyActionSpec.LOWEST_HP_ALLY:
			var best: Dictionary = {}
			for ref: Dictionary in living:
				if (
					best.is_empty()
					or UnitRef.hp(session.state, ref) < UnitRef.hp(session.state, best)
				):
					best = ref
			if not best.is_empty():
				out.append(best)
		EnemyActionSpec.OTHER_ENEMY_LOWEST_HP:
			var weakest: EnemyState = null
			for other: EnemyState in session.state.enemies:
				if other != own and other.hp > 0 and (weakest == null or other.hp < weakest.hp):
					weakest = other
			if weakest != null:
				out.append(UnitRef.enemy_part(weakest.index, 0))
		EnemyActionSpec.ALL_OTHER_ENEMIES:
			for other: EnemyState in session.state.enemies:
				if other != own and other.hp > 0:
					out.append(UnitRef.enemy_part(other.index, 0))
		EnemyActionSpec.SAME_ENEMY_OTHER_PARTS:
			for i: int in own.parts.size():
				if i != unit["part"]:
					out.append(UnitRef.enemy_part(own.index, i))
		EnemyActionSpec.RANDOM_ALLY:
			if not living.is_empty():
				out.append(living[session.rng.stream(RngStreams.COMBAT).pick_index(living.size())])
	return out


## The part's action cycle: its broken cycle after a permanent break (if it has one).
static func _cycle(
	session: CombatSession, enemy: EnemyState, part_index: int, broken: bool
) -> Array[EnemyActionSpec]:
	var def: PartDef = (session.registry.get_def(enemy.enemy) as EnemyDef).parts[part_index]
	if broken and not def.broken_actions.is_empty():
		return def.broken_actions
	return def.actions


## The ally a taunted part must attack, if `rule` picks a single ally; else empty.
static func _taunter_for(session: CombatSession, rule: StringName, unit: Dictionary) -> Dictionary:
	if not EnemyActionSpec.SINGLE_ALLY_RULES.has(rule):
		return {}
	return Statuses.taunter(session, unit)
