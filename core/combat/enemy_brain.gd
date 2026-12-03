class_name EnemyBrain
extends RefCounted
## Enemy behavior: each part cycles through its actions, one per round (enemy-ai).
## Intents are fixed at round start and visible to the player.


## Round start, after speeds are rolled: every living part picks its action and targets.
static func plan_round(session: CombatSession, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	for e: EnemyState in state.enemies:
		for i: int in e.parts.size():
			var part: PartState = e.parts[i]
			part.intent = {}
			if part.hp <= 0:
				continue
			var actions: Array[EnemyActionSpec] = _def(session, e).parts[i].actions
			var index: int = (state.round - 1) % actions.size()
			var unit: Dictionary = UnitRef.enemy_part(e.index, i)
			var targets: Array[Dictionary] = _targets(session, actions[index].target_rule, unit)
			part.intent = {"action": index, "targets": targets}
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


## A part's turn: apply its intent through the pipeline, then check for win or loss.
static func act(session: CombatSession, unit: Dictionary, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var part: PartState = UnitRef.unit_state(state, unit)
	if part.intent.is_empty():
		return
	var index: int = part.intent["action"]
	var action: EnemyActionSpec = (
		_def(session, state.enemies[unit["enemy"]]).parts[unit["part"]].actions[index]
	)
	var targets: Array[Dictionary] = _live_targets(
		session, action.target_rule, unit, part.intent["targets"]
	)
	var queue: Array[QueuedEffect] = []
	for spec: EffectSpec in action.effects:
		queue.append(QueuedEffect.new(spec, unit, targets))
	part.intent = {}
	ctx.emit_event(EventTypes.ENEMY_ACTED, {"unit": unit, "action": index})
	session.pipeline.run(session, queue, ctx)
	TurnOrder.check_end(state, ctx)


## Planned targets that are still up; if none are left, the rule picks again.
static func _live_targets(
	session: CombatSession, rule: StringName, unit: Dictionary, planned: Array
) -> Array[Dictionary]:
	if rule == EnemyActionSpec.ALL_ALLIES:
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
	var out: Array[Dictionary] = []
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
		EnemyActionSpec.RANDOM_ALLY:
			if not living.is_empty():
				out.append(living[session.rng.stream(RngStreams.COMBAT).pick_index(living.size())])
	return out


static func _def(session: CombatSession, enemy: EnemyState) -> EnemyDef:
	return session.registry.get_def(enemy.enemy)
