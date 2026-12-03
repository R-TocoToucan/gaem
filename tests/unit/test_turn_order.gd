extends GutTest

var _registry: ContentRegistry


func before_all() -> void:
	_registry = CombatFixture.registry()


func _begun() -> CombatSession:
	var s: CombatSession = CombatFixture.session(_registry)
	CombatFixture.submit(s, CommandTypes.COMBAT_BEGIN)
	return s


func _events_of(s: CombatSession, type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in s.proc.event_log.size():
		if s.proc.event_log.at(i).type == type:
			out.append(s.proc.event_log.at(i))
	return out


func test_sort_breaks_every_tie_explicitly() -> void:
	var s: CombatSession = CombatFixture.session(_registry)
	var st: CombatState = s.state
	st.allies[0].speed = 5
	st.allies[1].speed = 5
	st.allies[2].speed = 3
	st.enemies[0].parts[0].speed = 5
	st.enemies[1].parts[0].speed = 3
	var units: Array[Dictionary] = [
		UnitRef.enemy_part(1, 0),
		UnitRef.ally(2),
		UnitRef.enemy_part(0, 0),
		UnitRef.ally(1),
		UnitRef.ally(0),
	]
	var order: Array[Dictionary] = TurnOrder.sort(st, units)
	assert_eq(
		order,
		[
			UnitRef.ally(0),
			UnitRef.ally(1),
			UnitRef.enemy_part(0, 0),
			UnitRef.ally(2),
			UnitRef.enemy_part(1, 0),
		]
	)


func test_sort_orders_parts_of_one_enemy_by_index() -> void:
	var s: CombatSession = CombatFixture.session(_registry)
	s.state.enemies[0].parts[0].speed = 4
	s.state.enemies[1].parts[0].speed = 4
	var order: Array[Dictionary] = TurnOrder.sort(
		s.state, [UnitRef.enemy_part(1, 0), UnitRef.enemy_part(0, 0)]
	)
	assert_eq(order[0], UnitRef.enemy_part(0, 0))


func test_begin_starts_round_one_and_asks_the_first_ally() -> void:
	var s: CombatSession = _begun()
	assert_eq(s.state.round, 1)
	assert_eq(s.state.phase, CombatState.PHASE_ACTIONS)
	var asked: Array[GameEvent] = _events_of(s, ControlEvents.DECISION_NEEDED)
	assert_eq(asked.size(), 1)
	assert_eq(asked[0].payload["slot"], s.state.current["slot"])
	for a: AllyState in s.state.allies:
		assert_eq(a.energy, s.rules.energy_per_round)
		assert_eq(a.deck.hand.size(), s.rules.start_hand, "round 1 uses the starting hand only")
	# Everyone ahead of the asked ally has already acted; allies win ties against enemies.
	var rolled: int = 0
	for a: AllyState in s.state.allies:
		rolled += 1 if a.speed >= a.speed_min and a.speed <= a.speed_max else 0
	assert_eq(rolled, 3)


func test_three_turn_ends_finish_the_round_and_start_round_two() -> void:
	var s: CombatSession = _begun()
	for a: AllyState in s.state.allies:
		a.shield = 10
	s.state.enemies[0].parts[0].shield = 7
	for i: int in 3:
		CombatFixture.end_current_turn(s)
	assert_eq(_events_of(s, EventTypes.ROUND_ENDED).size(), 1)
	assert_eq(s.state.round, 2)
	for a: AllyState in s.state.allies:
		assert_eq(a.energy, s.rules.energy_per_round)
		assert_eq(a.shield, 0)
		assert_eq(a.deck.hand.size(), s.rules.start_hand + s.rules.draw_per_round)
	assert_eq(s.state.enemies[0].parts[0].shield, 0)


func test_each_unit_acts_once_per_round() -> void:
	var s: CombatSession = _begun()
	for i: int in 3:
		CombatFixture.end_current_turn(s)
	var ended: Array[GameEvent] = _events_of(s, EventTypes.TURN_ENDED)
	assert_eq(ended.size(), 5, "3 allies + 2 enemy parts")
	var seen: Array[Dictionary] = []
	for e: GameEvent in ended:
		assert_false(seen.has(e.payload["unit"]))
		seen.append(e.payload["unit"])


func test_turn_end_from_the_wrong_slot_is_rejected() -> void:
	var s: CombatSession = _begun()
	var wrong: int = (s.state.current["slot"] + 1) % 3
	var before: String = s.state_hash()
	CombatFixture.submit(s, CommandTypes.TURN_END, wrong)
	var last: GameEvent = s.proc.event_log.at(s.proc.event_log.size() - 1)
	assert_eq(last.type, EventTypes.COMMAND_REJECTED)
	assert_eq(last.payload["reason"], "not_your_turn")
	assert_eq(s.state_hash(), before)


func test_turn_end_before_begin_is_rejected() -> void:
	var s: CombatSession = CombatFixture.session(_registry)
	CombatFixture.submit(s, CommandTypes.TURN_END, 0)
	assert_eq(s.proc.event_log.at(0).payload["reason"], "not_your_turn")


func test_all_enemy_parts_down_wins_on_the_next_turn_end() -> void:
	var s: CombatSession = _begun()
	for e: EnemyState in s.state.enemies:
		for p: PartState in e.parts:
			p.hp = 0
	CombatFixture.end_current_turn(s)
	assert_eq(s.state.phase, CombatState.PHASE_WON)
	assert_eq(_events_of(s, EventTypes.COMBAT_WON).size(), 1)
	CombatFixture.submit(s, CommandTypes.TURN_END, 0)
	var last: GameEvent = s.proc.event_log.at(s.proc.event_log.size() - 1)
	assert_eq(last.payload["reason"], "combat_over")


func test_all_allies_down_loses() -> void:
	var s: CombatSession = _begun()
	var slot: int = s.state.current["slot"]
	for a: AllyState in s.state.allies:
		a.hp = 0
	CombatFixture.submit(s, CommandTypes.TURN_END, slot)
	assert_eq(s.state.phase, CombatState.PHASE_LOST)


func test_down_ally_is_skipped() -> void:
	var s: CombatSession = _begun()
	var waiting: Dictionary = {}
	for unit: Dictionary in s.state.timeline:
		if UnitRef.is_ally(unit):
			waiting = unit
			break
	assert_false(waiting.is_empty(), "this seed leaves an ally waiting in round 1")
	UnitRef.unit_state(s.state, waiting).hp = 0
	var seen: int = s.proc.event_log.size()
	while s.state.round == 1:
		CombatFixture.end_current_turn(s)
	for i: int in range(seen, s.proc.event_log.size()):
		var e: GameEvent = s.proc.event_log.at(i)
		if e.type == EventTypes.TURN_STARTED:
			assert_ne(e.payload["unit"], waiting)


func test_set_speed_moves_a_unit_that_has_not_acted() -> void:
	var s: CombatSession = _begun()
	var waiting: Dictionary = {}
	for unit: Dictionary in s.state.timeline:
		if UnitRef.is_ally(unit):
			waiting = unit
			break
	assert_false(waiting.is_empty(), "this seed leaves an ally waiting in round 1")
	var ctx: CommandContext = CommandContext.new(0)
	TurnOrder.set_speed(s, waiting, 99, ctx)
	assert_eq(s.state.timeline[0], waiting)
	assert_eq(ctx.pending_events()[0]["type"], EventTypes.TIMELINE_CHANGED)
	TurnOrder.set_speed(s, waiting, 0, ctx)
	assert_eq(s.state.timeline[s.state.timeline.size() - 1], waiting)


func test_set_speed_on_a_unit_that_already_acted_changes_nothing_in_the_timeline() -> void:
	var s: CombatSession = _begun()
	var current: Dictionary = s.state.current
	var ctx: CommandContext = CommandContext.new(0)
	var before: Array[Dictionary] = s.state.timeline.duplicate(true)
	TurnOrder.set_speed(s, current, 50, ctx)
	assert_eq(s.state.timeline, before)
	assert_eq(ctx.pending_events().size(), 0)


func test_next_round_speed_mod_applies_once() -> void:
	var s: CombatSession = _begun()
	TurnOrder.add_next_round_speed(s, UnitRef.ally(0), 100)
	for i: int in 3:
		CombatFixture.end_current_turn(s)
	assert_gte(s.state.allies[0].speed, 100)
	assert_eq(s.state.allies[0].speed_mod_next_round, 0)
