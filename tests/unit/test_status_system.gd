extends GutTest
## Statuses here are fixtures; the data/ statuses are placeholders and not tested.

const GOLEM: StringName = &"enemy.test_golem"

var _registry: ContentRegistry
var _s: CombatSession
var _ctx: CommandContext


func before_each() -> void:
	_ctx = CommandContext.new(0)
	_registry = CombatFixture.registry()
	_registry.add(_golem())
	_registry.add(_status(&"status.fx_shock", StatusDef.DAMAGE_OVER_TIME, {"amount": 4}))
	_registry.add(_status(&"status.fx_vulnerable", StatusDef.INCOMING_PERCENT, {"percent": 25}))
	_registry.add(
		_status(
			&"status.fx_weak",
			StatusDef.OUTGOING_PERCENT,
			{
				"percent": -25,
				"stack_role": StatusDef.ROLE_ROUNDS,
				"expiry": StatusDef.EXPIRY_ROUND_END
			}
		)
	)
	_registry.add(
		_status(
			&"status.fx_suppress",
			StatusDef.NEXT_ATTACK_PERCENT,
			{"percent": -10, "expiry": StatusDef.EXPIRY_CONSUMED}
		)
	)
	_registry.add(
		_status(
			&"status.fx_taunt",
			StatusDef.TAUNT,
			{"stacking": StatusDef.STACK_REFRESH, "expiry": StatusDef.EXPIRY_CONSUMED}
		)
	)
	_registry.add(
		_status(
			&"status.fx_paralysis",
			StatusDef.PARALYSIS,
			{"holder": StatusDef.HOLDER_ENEMY, "thresholds": [3, 5] as Array[int]}
		)
	)
	_s = CombatFixture.session(_registry)
	_s.setup(TestEncounter.party(_registry, [0, 1, 2]), [GOLEM])
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)


func _status(id: StringName, behavior: StringName, fields: Dictionary) -> StatusDef:
	var def: StatusDef = StatusDef.new()
	def.id = id
	def.behavior = behavior
	for key: String in fields:
		def.set(key, fields[key])
	return def


## One part with plenty of HP and stagger, attacking one random ally for 10.
func _golem() -> EnemyDef:
	var def: EnemyDef = EnemyDef.new()
	def.id = GOLEM
	def.max_hp = 500
	var part: PartDef = PartDef.new()
	part.id = &"part.test_golem_body"
	part.max_stagger = 600
	part.speed_min = 1
	part.speed_max = 2
	var hit: EffectSpec = EffectSpec.new()
	hit.op = EffectLibrary.DAMAGE
	hit.amount = 10
	var action: EnemyActionSpec = EnemyActionSpec.new()
	action.target_rule = EnemyActionSpec.RANDOM_ALLY
	action.effects = [hit]
	part.actions = [action]
	def.parts = [part]
	return def


func _run(
	op: StringName, amount: int, status: StringName, source: Dictionary, target: Dictionary
) -> void:
	var spec: EffectSpec = EffectSpec.new()
	spec.op = op
	spec.amount = amount
	spec.status = status
	var targets: Array[Dictionary] = [target]
	_s.pipeline.run(_s, [QueuedEffect.new(spec, source, targets)] as Array[QueuedEffect], _ctx)


func _apply(status: StringName, amount: int, target: Dictionary) -> void:
	_run(EffectLibrary.APPLY_STATUS, amount, status, UnitRef.ally(0), target)


func _finish_round(round_number: int) -> void:
	while _s.state.round == round_number and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)


func _events_of(type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in _s.proc.event_log.size():
		if _s.proc.event_log.at(i).type == type:
			out.append(_s.proc.event_log.at(i))
	return out


## Events emitted into the test's own context (effects run outside a command).
func _ctx_count(type: StringName) -> int:
	var count: int = 0
	for e: Dictionary in _ctx.pending_events():
		count += 1 if e["type"] == type else 0
	return count


func _enemy_part() -> Dictionary:
	return UnitRef.enemy_part(0, 0)


func test_shock_deals_damage_at_round_end() -> void:
	_apply(&"status.fx_shock", 2, _enemy_part())
	_finish_round(1)
	assert_eq(_s.state.enemies[0].hp, 500 - 8)
	assert_eq(_s.state.enemies[0].parts[0].statuses[0]["stacks"], 2, "combat expiry keeps stacks")


func test_vulnerable_raises_damage_taken() -> void:
	_apply(&"status.fx_vulnerable", 1, _enemy_part())
	_run(EffectLibrary.DAMAGE, 100, &"", UnitRef.ally(0), _enemy_part())
	assert_eq(_s.state.enemies[0].hp, 500 - 125)


func test_suppress_is_used_up_by_one_attack() -> void:
	var slot: int = _s.state.current["slot"]
	_apply(&"status.fx_suppress", 3, UnitRef.ally(slot))
	var target: Dictionary = _enemy_part()
	var hand: Array[int] = _s.state.allies[slot].deck.hand
	for instance: int in [hand[0], hand[1]]:
		_s.state.allies[slot].deck.cards[instance] = &"card.test_knight_strike"
	CombatFixture.play(_s, slot, hand[0], target)
	assert_eq(_s.state.enemies[0].hp, 500 - 21, "30 damage at -30%")
	assert_true(_s.state.allies[slot].statuses.is_empty())
	CombatFixture.play(_s, slot, hand[0], target)
	assert_eq(_s.state.enemies[0].hp, 500 - 21 - 30)


func test_taunt_forces_a_single_target_attack_then_is_used_up() -> void:
	_run(EffectLibrary.APPLY_STATUS, 1, &"status.fx_taunt", UnitRef.ally(1), _enemy_part())
	EnemyBrain.plan_round(_s, _ctx)
	var before: int = _s.state.allies[1].hp
	EnemyBrain.act(_s, _enemy_part(), _ctx)
	assert_eq(_s.state.allies[1].hp, before - 10 + _s.state.allies[1].shield)
	assert_true(_s.state.enemies[0].parts[0].statuses.is_empty())


func test_paralysis_cancels_at_three_then_needs_five() -> void:
	var enemy: EnemyState = _s.state.enemies[0]
	_apply(&"status.fx_paralysis", 3, _enemy_part())
	assert_true(enemy.cancel_next_action)
	assert_eq(enemy.statuses[0]["stacks"], 0)
	EnemyBrain.plan_round(_s, _ctx)
	EnemyBrain.act(_s, _enemy_part(), _ctx)
	assert_false(enemy.cancel_next_action)
	assert_eq(_ctx_count(EventTypes.ENEMY_ACTION_CANCELED), 1)
	_apply(&"status.fx_paralysis", 3, _enemy_part())
	assert_false(enemy.cancel_next_action, "3 stacks are no longer enough")
	_apply(&"status.fx_paralysis", 2, _enemy_part())
	assert_true(enemy.cancel_next_action)


func test_damage_over_time_resolves_in_unit_order_before_shields_are_removed() -> void:
	for slot: int in [1, 0]:
		_s.state.allies[slot].shield = 100
		_apply(&"status.fx_shock", 2, UnitRef.ally(slot))
	_finish_round(1)
	var hits: Array[Dictionary] = []
	for event: GameEvent in _events_of(EventTypes.DAMAGE_DEALT):
		if event.payload["source"].is_empty():
			hits.append(event.payload["target"])
	var expected: Array[Dictionary] = TurnOrder.sort(
		_s.state, [UnitRef.ally(0), UnitRef.ally(1)] as Array[Dictionary]
	)
	assert_eq(hits, expected)
	assert_eq(_s.state.allies[0].shield, 0, "shields are removed after the damage")


func test_unregistered_trigger_no_longer_reacts() -> void:
	_apply(&"status.fx_shock", 1, _enemy_part())
	var id: int = _s.status_triggers["e0.0|status.fx_shock"]
	_s.pipeline.unregister(id)
	_finish_round(1)
	assert_eq(_s.state.enemies[0].hp, 500)


func test_removing_a_status_unregisters_its_trigger() -> void:
	_apply(&"status.fx_shock", 2, _enemy_part())
	_run(EffectLibrary.REMOVE_STATUS, 0, &"status.fx_shock", UnitRef.ally(0), _enemy_part())
	assert_true(_s.status_triggers.is_empty())
	assert_eq(_ctx_count(EventTypes.STATUS_REMOVED), 1)
	_finish_round(1)
	assert_eq(_s.state.enemies[0].hp, 500)


func test_weak_with_two_stacks_lasts_two_rounds_then_is_removed() -> void:
	var me: Dictionary = UnitRef.ally(0)
	_apply(&"status.fx_weak", 2, me)
	for round_number: int in [1, 2]:
		var before: int = _s.state.enemies[0].hp
		_run(EffectLibrary.DAMAGE, 100, &"", me, _enemy_part())
		assert_eq(before - _s.state.enemies[0].hp, 75, "round %d" % round_number)
		_finish_round(round_number)
	assert_true(_s.state.allies[0].statuses.is_empty())
	var after: int = _s.state.enemies[0].hp
	_run(EffectLibrary.DAMAGE, 100, &"", me, _enemy_part())
	assert_eq(after - _s.state.enemies[0].hp, 100)
