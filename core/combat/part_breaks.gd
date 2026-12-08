class_name PartBreaks
extends RefCounted
## What a break does and how it wears off (part-system). All numbers come from the part's data.
## Timed results count the round of the break itself, so "disable 2" skips the next two rounds.


## Applies every BreakSpec of the part (called by the part.broken trigger via the library).
static func apply(session: CombatSession, target: Dictionary, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var part: PartState = UnitRef.unit_state(state, target)
	var def: PartDef = _def(session, target)
	part.broken = true
	for spec: BreakSpec in def.breaks:
		match spec.kind:
			BreakSpec.PERMANENT:
				part.permanently_broken = true
				if not def.broken_actions.is_empty():
					part.cycle_index = 0
			BreakSpec.RESET_CYCLE:
				part.cycle_index = 0
			_:
				part.modifiers.append(
					{
						"kind": String(spec.kind),
						"percent": spec.percent,
						"rounds_left": spec.rounds + 1 if spec.rounds > 0 else 0
					}
				)
	if def.recover_after_rounds > 0 and not part.permanently_broken:
		part.recover_rounds_left = def.recover_after_rounds + 1
	_refresh_rounds_left(part)
	if part.is_disabled():
		part.intent = {}
		if state.timeline.has(target):
			state.timeline.erase(target)
			ctx.emit_event(
				EventTypes.TIMELINE_CHANGED, {"timeline": state.timeline.duplicate(true)}
			)


## Round start: enrage grows each round from `enrage_from_round`.
static func start_round(session: CombatSession) -> void:
	for e: EnemyState in session.state.enemies:
		for i: int in e.parts.size():
			var def: PartDef = _def(session, UnitRef.enemy_part(e.index, i))
			if def.enrage_from_round > 0 and session.state.round >= def.enrage_from_round:
				e.parts[i].enrage_percent += def.enrage_step_percent


## Round end: timed results count down; a part whose results are all over recovers.
static func end_round(state: CombatState, ctx: CommandContext) -> void:
	for e: EnemyState in state.enemies:
		for i: int in e.parts.size():
			var part: PartState = e.parts[i]
			var kept: Array[Dictionary] = []
			for m: Dictionary in part.modifiers:
				if m["rounds_left"] > 0:
					m["rounds_left"] -= 1
					if m["rounds_left"] == 0:
						continue
				kept.append(m)
			part.modifiers = kept
			_refresh_rounds_left(part)
			if part.recover_rounds_left > 0:
				part.recover_rounds_left -= 1
				if part.recover_rounds_left == 0:
					part.stagger = part.max_stagger
			if part.broken and not part.permanently_broken and part.modifiers.is_empty():
				part.broken = false
				ctx.emit_event(
					EventTypes.PART_RECOVERED, {"target": UnitRef.enemy_part(e.index, i)}
				)


static func _refresh_rounds_left(part: PartState) -> void:
	part.break_rounds_left = 0
	for m: Dictionary in part.modifiers:
		part.break_rounds_left = maxi(part.break_rounds_left, m["rounds_left"])


static func _def(session: CombatSession, unit: Dictionary) -> PartDef:
	var enemy: EnemyDef = session.registry.get_def(session.state.enemies[unit["enemy"]].enemy)
	return enemy.parts[unit["part"]]
