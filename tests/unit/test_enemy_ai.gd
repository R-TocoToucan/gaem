extends GutTest

var _registry: ContentRegistry
var _s: CombatSession


func before_all() -> void:
	_registry = CombatFixture.registry()


func before_each() -> void:
	_s = CombatFixture.session(_registry)
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)


func _events_of(type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in _s.proc.event_log.size():
		if _s.proc.event_log.at(i).type == type:
			out.append(_s.proc.event_log.at(i))
	return out


func _ally_hp_total() -> int:
	var total: int = 0
	for a: AllyState in _s.state.allies:
		total += a.hp
	return total


func _finish_round(round_number: int) -> void:
	while _s.state.round == round_number and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)


func test_every_living_part_has_a_visible_intent_at_round_start() -> void:
	var intents: Array[GameEvent] = _events_of(EventTypes.ENEMY_INTENT)
	assert_eq(intents.size(), 2)
	for e: EnemyState in _s.state.enemies:
		var intent: Dictionary = e.parts[0].intent
		assert_eq(intent["action"], 0)
		assert_eq(intent["targets"].size(), 1)
	var brute: GameEvent = intents[1]
	assert_eq(brute.payload["effects"], [{"op": "damage", "amount": 40}])
	assert_eq(brute.payload["targets"].size(), 1, "lowest_hp_ally resolves to one ally now")
	var grunt: Dictionary = intents[0].payload["targets"][0]
	assert_eq(grunt["side"], UnitRef.ALLY)


func test_lowest_hp_ally_rule_picks_the_lowest_with_ties_to_lowest_slot() -> void:
	_s.state.allies[2].hp = 50
	var targets: Array[Dictionary] = EnemyBrain._targets(
		_s, EnemyActionSpec.LOWEST_HP_ALLY, UnitRef.enemy_part(1, 0)
	)
	assert_eq(targets, [UnitRef.ally(2)])
	_s.state.allies[1].hp = 50
	targets = EnemyBrain._targets(_s, EnemyActionSpec.LOWEST_HP_ALLY, UnitRef.enemy_part(1, 0))
	assert_eq(targets, [UnitRef.ally(1)])


func test_parts_act_on_their_turn_and_the_next_round_uses_the_next_action() -> void:
	var hp_before: int = _ally_hp_total()
	_finish_round(1)
	assert_lt(_ally_hp_total(), hp_before, "round 1: both enemies deal damage")
	assert_eq(_events_of(EventTypes.ENEMY_ACTED).size(), 2)
	for e: EnemyState in _s.state.enemies:
		assert_eq(e.parts[0].intent["action"], 1, "round 2 uses action 1")
	_finish_round(2)
	var round_two: Array[GameEvent] = _events_of(EventTypes.ENEMY_ACTED).slice(2, 4)
	for e: GameEvent in round_two:
		assert_eq(e.payload["action"], 1)
	assert_eq(_s.state.enemies[0].parts[0].intent["action"], 0, "grunt has 2 actions and loops")
	assert_eq(_s.state.enemies[1].parts[0].intent["action"], 2, "brute is on its third action")


func test_all_allies_action_hits_everyone_alive() -> void:
	_finish_round(1)
	_s.state.allies[0].hp = 0
	var before: Array[int] = [_s.state.allies[1].hp, _s.state.allies[2].hp]
	# Round 2: the brute's action 1 is damage 15 to all allies.
	var intent: Dictionary = _s.state.enemies[1].parts[0].intent
	assert_eq(intent["action"], 1)
	while _s.state.round == 2 and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)
	assert_eq(_s.state.allies[0].hp, 0)
	assert_lte(_s.state.allies[1].hp, before[0] - 15)
	assert_lte(_s.state.allies[2].hp, before[1] - 15)


func test_a_downed_planned_target_is_replaced_when_the_part_acts() -> void:
	var victim: int = _s.state.enemies[1].parts[0].intent["targets"][0]["slot"]
	_s.state.allies[victim].hp = 0
	var survivors_hp: int = _ally_hp_total()
	_finish_round(1)
	assert_eq(_s.state.allies[victim].hp, 0)
	assert_lt(_ally_hp_total(), survivors_hp, "the brute hit someone else")


func test_enemy_damage_can_end_the_combat() -> void:
	_s.state.allies[0].hp = 0
	_s.state.allies[1].hp = 0
	_s.state.allies[2].hp = 1
	_finish_round(1)
	assert_eq(_s.state.phase, CombatState.PHASE_LOST)
	assert_eq(_events_of(EventTypes.COMBAT_LOST).size(), 1, "reported once")


func test_part_with_no_actions_is_invalid_content() -> void:
	var part: PartDef = PartDef.new()
	part.id = &"part.x"
	part.max_stagger = 1
	assert_true(part.validate(_registry).size() > 0)
	var action: EnemyActionSpec = EnemyActionSpec.new()
	var effect: EffectSpec = EffectSpec.new()
	effect.op = &"damage"
	effect.target = EffectTargets.CHOSEN
	action.effects = [effect]
	action.target_rule = EnemyActionSpec.SELF
	var problems: Array[String] = action.validate()
	assert_eq(problems.size(), 1)
	assert_string_contains(problems[0], "chosen")
