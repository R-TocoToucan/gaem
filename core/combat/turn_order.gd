class_name TurnOrder
extends RefCounted
## Round loop (everything runs inside the command that triggered it; no timers or frame waits).


## Highest speed first; ties: allies before enemies, allies by slot, enemy parts by enemy then part.
static func sort(state: CombatState, units: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = units.duplicate(true)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return before(state, a, b))
	return out


## Round start: grants energy, rolls speeds, builds the timeline, draws (not in round 1).
static func start_round(session: CombatSession, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var rules: CombatRules = session.rules
	state.round += 1
	var stream: RngStream = session.rng.stream(RngStreams.COMBAT)
	var units: Array[Dictionary] = []
	for a: AllyState in state.allies:
		a.acted = false
		a.cards_played_round = 0
		if a.hp > 0:
			a.energy = maxi(
				0,
				rules.energy_per_round - a.energy_penalty_next_round - Banners.reserved(session, a)
			)
			a.energy_penalty_next_round = 0
			a.speed = _roll(stream, a.speed_min, a.speed_max, a.speed_mod_next_round)
			a.speed_mod_next_round = 0
			units.append(UnitRef.ally(a.slot))
	for e: EnemyState in state.enemies:
		for i: int in e.parts.size():
			var p: PartState = e.parts[i]
			p.acted = false
			if e.hp > 0 and not p.is_disabled():
				p.speed = _roll(stream, p.speed_min, p.speed_max, p.speed_mod_next_round)
				p.speed_mod_next_round = 0
				units.append(UnitRef.enemy_part(e.index, i))
	EnemyBrain.plan_round(session, ctx)
	state.timeline = sort(state, units)
	session.pipeline.announce(
		session,
		EventTypes.ROUND_STARTED,
		{"round": state.round, "timeline": state.timeline.duplicate(true)},
		ctx
	)
	if state.round > 1:
		var shuffle: RngStream = session.rng.stream(RngStreams.SHUFFLE)
		for a: AllyState in state.allies:
			if a.hp > 0:
				var count: int = maxi(
					0,
					(
						rules.draw_per_round
						+ a.draw_bonus_next_round
						- a.draw_penalty_next_round
						- Gauges.total(session, a, GaugeModifier.DRAW_PENALTY)
					)
				)
				a.draw_bonus_next_round = 0
				a.draw_penalty_next_round = 0
				DeckCycle.draw(a.deck, count, rules.hand_limit, shuffle, ctx, a.slot)


## Runs the timeline until an ally must decide or the combat ends.
static func advance(session: CombatSession, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	while true:
		if check_end(state, ctx):
			return
		if state.timeline.is_empty():
			if _end_round(session, ctx):
				return
			start_round(session, ctx)
			continue
		var unit: Dictionary = state.timeline.pop_front()
		if UnitRef.is_down(state, unit):
			continue
		state.current = unit
		ctx.emit_event(EventTypes.TURN_STARTED, {"unit": unit.duplicate(true)})
		if UnitRef.is_ally(unit):
			ctx.emit_event(ControlEvents.DECISION_NEEDED, {"slot": unit["slot"]})
			return
		EnemyBrain.act(session, unit, ctx)
		if state.phase != CombatState.PHASE_ACTIONS:
			return
		finish_turn(state, ctx)


## Marks the current unit as acted and clears it.
static func finish_turn(state: CombatState, ctx: CommandContext) -> void:
	UnitRef.unit_state(state, state.current).acted = true
	ctx.emit_event(EventTypes.TURN_ENDED, {"unit": state.current.duplicate(true)})
	state.current = {}


## Sets a unit's speed. If it has not acted yet, the timeline is re-sorted at once.
static func set_speed(
	session: CombatSession, unit: Dictionary, value: int, ctx: CommandContext
) -> void:
	var state: CombatState = session.state
	UnitRef.unit_state(state, unit).speed = maxi(0, value)
	if state.timeline.has(unit):
		state.timeline = sort(state, state.timeline)
		ctx.emit_event(EventTypes.TIMELINE_CHANGED, {"timeline": state.timeline.duplicate(true)})


static func add_next_round_speed(session: CombatSession, unit: Dictionary, delta: int) -> void:
	UnitRef.unit_state(session.state, unit).speed_mod_next_round += delta


static func _roll(stream: RngStream, low: int, high: int, mod: int) -> int:
	return maxi(0, stream.range_int(low, high) + mod)


## Strict order of two units (the rules of sort).
static func before(state: CombatState, a: Dictionary, b: Dictionary) -> bool:
	var speed_a: int = UnitRef.speed(state, a)
	var speed_b: int = UnitRef.speed(state, b)
	if speed_a != speed_b:
		return speed_a > speed_b
	var ally_a: bool = UnitRef.is_ally(a)
	if ally_a != UnitRef.is_ally(b):
		return ally_a
	if ally_a:
		return a["slot"] < b["slot"]
	if a["enemy"] != b["enemy"]:
		return a["enemy"] < b["enemy"]
	return a["part"] < b["part"]


## True (and the phase is set) when one side is out. Also called after a card play.
static func check_end(state: CombatState, ctx: CommandContext) -> bool:
	if state.phase == CombatState.PHASE_WON or state.phase == CombatState.PHASE_LOST:
		return true
	var enemies_up: bool = false
	for e: EnemyState in state.enemies:
		enemies_up = enemies_up or e.hp > 0
	var allies_up: bool = false
	for a: AllyState in state.allies:
		allies_up = allies_up or a.hp > 0
	if enemies_up and allies_up:
		return false
	state.current = {}
	state.timeline.clear()
	if not enemies_up:
		state.phase = CombatState.PHASE_WON
		ctx.emit_event(EventTypes.COMBAT_WON, {"round": state.round})
	else:
		state.phase = CombatState.PHASE_LOST
		ctx.emit_event(EventTypes.COMBAT_LOST, {"round": state.round})
	return true


## Damage over time first (triggers reacting to round end), then stack loss, leftover energy,
## and shields last. True if damage over time ended the combat.
static func _end_round(session: CombatSession, ctx: CommandContext) -> bool:
	var state: CombatState = session.state
	session.pipeline.announce(session, EventTypes.ROUND_ENDED, {"round": state.round}, ctx)
	if check_end(state, ctx):
		return true
	Statuses.end_round(session, ctx)
	for a: AllyState in state.allies:
		a.energy = 0
	for a: AllyState in state.allies:
		a.shield = 0
	for e: EnemyState in state.enemies:
		for p: PartState in e.parts:
			p.shield = 0
	PartBreaks.end_round(state, ctx)
	return false
