extends GutTest

const GOLEM: StringName = &"enemy.test_golem"

var _registry: ContentRegistry
var _s: CombatSession
var _ctx: CommandContext = CommandContext.new(0)


func before_each() -> void:
	_registry = CombatFixture.registry()
	_registry.add(_golem())
	_s = CombatFixture.session(_registry)
	_s.setup(CombatFixture.party(_registry, [0, 1, 2]), [GOLEM])
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)


func _break(kind: StringName, rounds: int = 0) -> BreakSpec:
	var spec: BreakSpec = BreakSpec.new()
	spec.kind = kind
	spec.rounds = rounds
	return spec


func _action(idle: bool) -> EnemyActionSpec:
	var action: EnemyActionSpec = EnemyActionSpec.new()
	action.target_rule = EnemyActionSpec.RANDOM_ALLY
	action.idle = idle
	if not idle:
		var hit: EffectSpec = EffectSpec.new()
		hit.op = EffectLibrary.DAMAGE
		hit.amount = 1
		action.effects = [hit]
	return action


## 100 HP, two parts of 60 stagger. Part 0 disables for 2 rounds; part 1 breaks permanently.
func _golem() -> EnemyDef:
	var def: EnemyDef = EnemyDef.new()
	def.id = GOLEM
	def.max_hp = 100
	var arm: PartDef = _part(&"part.test_golem_arm")
	arm.breaks = [_break(BreakSpec.DISABLE, 2)]
	var core: PartDef = _part(&"part.test_golem_core")
	core.breaks = [_break(BreakSpec.PERMANENT)]
	core.broken_actions = [_action(true)]
	def.parts = [arm, core]
	return def


func _part(id: StringName) -> PartDef:
	var part: PartDef = PartDef.new()
	part.id = id
	part.max_stagger = 60
	part.speed_min = 1
	part.speed_max = 2
	part.actions = [_action(false)]
	return part


func _hit(part: int, amount: int) -> void:
	var spec: EffectSpec = EffectSpec.new()
	spec.op = EffectLibrary.DAMAGE
	spec.amount = amount
	var targets: Array[Dictionary] = [UnitRef.enemy_part(0, part)]
	_s.pipeline.run(
		_s, [QueuedEffect.new(spec, UnitRef.ally(0), targets)] as Array[QueuedEffect], _ctx
	)


func _finish_round(round_number: int) -> void:
	while _s.state.round == round_number and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)


func _events_of(type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in _s.proc.event_log.size():
		if _s.proc.event_log.at(i).type == type:
			out.append(_s.proc.event_log.at(i))
	return out


func test_damage_lowers_shared_hp_and_that_parts_stagger() -> void:
	_hit(0, 20)
	var enemy: EnemyState = _s.state.enemies[0]
	assert_eq(enemy.hp, 80)
	assert_eq(enemy.parts[0].stagger, 40)
	assert_eq(enemy.parts[1].stagger, 60)
	assert_false(enemy.parts[0].broken)


func test_disable_break_skips_two_rounds_then_the_part_acts_again() -> void:
	_hit(0, 60)
	var arm: PartState = _s.state.enemies[0].parts[0]
	assert_true(arm.broken)
	assert_true(arm.intent.is_empty(), "a disabled part has no intent")
	assert_false(_s.state.timeline.has(UnitRef.enemy_part(0, 0)))
	_finish_round(1)
	assert_eq(_s.state.round, 2)
	assert_true(arm.intent.is_empty())
	_finish_round(2)
	assert_eq(_s.state.round, 3)
	assert_true(arm.intent.is_empty())
	_finish_round(3)
	assert_eq(_s.state.round, 4)
	assert_false(arm.intent.is_empty(), "acts again in round 4")
	assert_false(arm.broken)
	assert_eq(_events_of(EventTypes.PART_RECOVERED).size(), 1)


func test_permanent_break_switches_cycle_and_the_part_stays_targetable() -> void:
	_hit(1, 60)
	var core: PartState = _s.state.enemies[0].parts[1]
	assert_true(core.permanently_broken)
	_finish_round(1)
	assert_true(EnemyBrain.intent_action(_s, UnitRef.enemy_part(0, 1)).idle)
	assert_true(
		CardPlay.is_valid_target(_s.state, EffectTargets.KIND_ENEMY, UnitRef.enemy_part(0, 1))
	)
	var hp: int = _s.state.enemies[0].hp
	_hit(1, 10)
	assert_eq(_s.state.enemies[0].hp, hp - 10)
	assert_eq(core.stagger, 0)


func test_enemy_hp_zero_downs_every_part() -> void:
	_hit(0, 60)
	_hit(1, 60)
	_hit(1, 60)
	assert_eq(_s.state.enemies[0].hp, 0)
	var downs: int = 0
	for e: Dictionary in _ctx.pending_events():
		downs += 1 if e["type"] == EventTypes.UNIT_DOWN else 0
	assert_eq(downs, 2)
	for i: int in 2:
		assert_true(UnitRef.is_down(_s.state, UnitRef.enemy_part(0, i)))
