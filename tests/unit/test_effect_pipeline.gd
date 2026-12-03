extends GutTest
## Effect and trigger ordering (ADR-003). Uses test triggers only.

var _registry: ContentRegistry
var _s: CombatSession
var _ctx: CommandContext


## Reacts to a result event type by queueing the given effects; records when it ran.
class TestTrigger:
	extends Trigger
	var effects: Array[QueuedEffect] = []
	var log: Array[int] = []
	var tag: int = 0

	func react(_event: Dictionary) -> Array[QueuedEffect]:
		log.append(tag)
		return effects


func before_all() -> void:
	_registry = CombatFixture.registry()


func before_each() -> void:
	_s = CombatFixture.session(_registry)
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)
	_ctx = CommandContext.new(0)


func _spec(op: StringName, amount: int, target: StringName = EffectTargets.CHOSEN) -> EffectSpec:
	var e: EffectSpec = EffectSpec.new()
	e.op = op
	e.amount = amount
	e.target = target
	return e


func _queued(spec: EffectSpec, target: Dictionary) -> QueuedEffect:
	var targets: Array[Dictionary] = [target]
	return QueuedEffect.new(spec, UnitRef.ally(0), targets)


func _trigger(
	listens: StringName, source: Dictionary, priority: int, tag: int, effects: Array[QueuedEffect]
) -> TestTrigger:
	var t: TestTrigger = TestTrigger.new()
	t.listens_to = listens
	t.source = source
	t.priority = priority
	t.tag = tag
	t.effects = effects
	return t


func _types() -> Array[StringName]:
	var out: Array[StringName] = []
	for e: Dictionary in _ctx.pending_events():
		out.append(e["type"])
	return out


func test_card_effects_run_in_listed_order_before_any_reaction() -> void:
	var me: Dictionary = UnitRef.ally(1)
	var reaction: Array[QueuedEffect] = [_queued(_spec(&"heal", 1), me)]
	_s.pipeline.register(_trigger(EventTypes.SHIELD_GAINED, me, 0, 1, reaction))
	var queue: Array[QueuedEffect] = [
		_queued(_spec(&"shield", 5), me), _queued(_spec(&"damage", 5), me)
	]
	_s.pipeline.run(_s, queue, _ctx)
	assert_eq(_types(), [&"shield.gained", &"damage.dealt", &"healed"])


func test_triggers_sort_by_priority_then_unit_order_then_registration() -> void:
	_s.state.allies[0].speed = 5
	_s.state.allies[1].speed = 5
	_s.state.allies[2].speed = 9
	var fired: Array[int] = []
	var specs: Array[Array] = [
		[UnitRef.ally(0), 0, 1],
		[UnitRef.ally(0), 0, 2],
		[UnitRef.ally(2), 0, 3],
		[UnitRef.ally(1), 0, 4],
		[UnitRef.ally(1), 7, 5],
	]
	for spec: Array in specs:
		var t: OrderTrigger = OrderTrigger.new()
		t.listens_to = EventTypes.SHIELD_GAINED
		t.source = spec[0]
		t.priority = spec[1]
		t.tag = spec[2]
		t.shared = fired
		_s.pipeline.register(t)
	var queue: Array[QueuedEffect] = [_queued(_spec(&"shield", 1), UnitRef.ally(0))]
	_s.pipeline.run(_s, queue, _ctx)
	# priority 7 first; then speed 9 (slot 2); then speed 5 slots 0 (registration 1, 2) and 1.
	assert_eq(fired, [5, 3, 1, 2, 4])


class OrderTrigger:
	extends Trigger
	var shared: Array[int] = []
	var tag: int = 0

	func react(_event: Dictionary) -> Array[QueuedEffect]:
		shared.append(tag)
		return []


func test_reaction_to_a_reaction_runs_after_all_first_level_reactions() -> void:
	var a: Dictionary = UnitRef.ally(0)
	var b: Dictionary = UnitRef.ally(1)
	# shield -> reactions [heal a, damage b]; the heal's own reaction [damage a] waits behind damage b.
	var first: Array[QueuedEffect] = [
		_queued(_spec(&"heal", 1), a), _queued(_spec(&"damage", 1), b)
	]
	var second: Array[QueuedEffect] = [_queued(_spec(&"damage", 1), a)]
	_s.pipeline.register(_trigger(EventTypes.SHIELD_GAINED, a, 0, 1, first))
	_s.pipeline.register(_trigger(EventTypes.HEALED, a, 0, 2, second))
	var queue: Array[QueuedEffect] = [_queued(_spec(&"shield", 1), a)]
	_s.pipeline.run(_s, queue, _ctx)
	var events: Array[Dictionary] = _ctx.pending_events()
	assert_eq(_types(), [&"shield.gained", &"healed", &"damage.dealt", &"damage.dealt"])
	assert_eq(events[2]["payload"]["target"], b)
	assert_eq(events[3]["payload"]["target"], a)


func test_self_feeding_trigger_stops_at_the_cap() -> void:
	var a: Dictionary = UnitRef.ally(0)
	var again: Array[QueuedEffect] = [_queued(_spec(&"shield", 1), a)]
	_s.pipeline.register(_trigger(EventTypes.SHIELD_GAINED, a, 0, 1, again))
	var queue: Array[QueuedEffect] = [_queued(_spec(&"shield", 1), a)]
	_s.pipeline.run(_s, queue, _ctx)
	var types: Array[StringName] = _types()
	assert_eq(types.count(EventTypes.SHIELD_GAINED), TriggerPipeline.MAX_EFFECTS)
	assert_eq(types[types.size() - 1], EventTypes.CHAIN_CAPPED)
	assert_eq(
		_ctx.pending_events()[types.size() - 1]["payload"]["count"], TriggerPipeline.MAX_EFFECTS
	)


func test_effect_on_a_unit_that_went_down_earlier_is_skipped() -> void:
	var a: Dictionary = UnitRef.ally(0)
	var victim: Dictionary = UnitRef.ally(1)
	_s.state.allies[1].hp = 5
	var queue: Array[QueuedEffect] = [
		_queued(_spec(&"damage", 50), victim),
		_queued(_spec(&"shield", 9), victim),
		_queued(_spec(&"shield", 9), a),
	]
	_s.pipeline.run(_s, queue, _ctx)
	assert_eq(_types(), [&"damage.dealt", &"unit.down", &"shield.gained"])
	assert_eq(_s.state.allies[1].shield, 0)
	assert_eq(_s.state.allies[0].shield, 9)


func test_damage_blocks_with_shield_then_hp_and_heal_is_capped() -> void:
	var a: Dictionary = UnitRef.ally(0)
	_s.state.allies[0].shield = 10
	var queue: Array[QueuedEffect] = [
		_queued(_spec(&"damage", 30), a), _queued(_spec(&"heal", 500), a)
	]
	_s.pipeline.run(_s, queue, _ctx)
	var events: Array[Dictionary] = _ctx.pending_events()
	assert_eq(events[0]["payload"]["blocked"], 10)
	assert_eq(events[0]["payload"]["amount"], 20)
	assert_eq(events[1]["payload"]["amount"], 20, "heal reports the actual amount")
	assert_eq(_s.state.allies[0].hp, _s.state.allies[0].max_hp)


func test_library_registers_every_known_op() -> void:
	var lib: EffectLibrary = EffectLibrary.new()
	for op: StringName in EffectLibrary.OPS:
		assert_true(lib.has_op(op), op)
