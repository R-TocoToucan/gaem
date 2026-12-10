extends GutTest
## Gauge numbers here are fixtures (the spec's placeholders); nothing is added to data/.

const GOLEM: StringName = &"enemy.fx_golem"
const DOUBLE: StringName = &"enemy.fx_double"
const RIFT: StringName = &"gauge.fx_rift"
const GRUDGE: StringName = &"gauge.fx_grudge"
const COSTLY: StringName = &"card.fx_psychic_costly"
const CHEAP: StringName = &"card.fx_psychic_cheap"
const SPARK: StringName = &"card.fx_psychic_spark"
const FIELD: StringName = &"gauge.fx_field"
const ELEMENT: StringName = &"attribute.fx_spark"

var _registry: ContentRegistry
var _s: CombatSession
var _ctx: CommandContext


## A combat of one psychic (slot 0, acts first) and two grudge tanks against one idle golem.
func _start(damage_gains: bool = true) -> void:
	_ctx = CommandContext.new(0)
	_registry = CombatFixture.registry()
	_registry.add(_rift(damage_gains))
	_registry.add(_grudge())
	_registry.add(_field())
	var element: AttributeDef = AttributeDef.new()
	element.id = ELEMENT
	element.gauge = FIELD
	_registry.add(element)
	var spark: CardDef = _card(SPARK, &"character.fx_psychic", 1)
	spark.attribute = ELEMENT
	_registry.add(spark)
	var psychic: CharacterDef = _character(&"character.fx_psychic", 9, [RIFT] as Array[StringName])
	psychic.last_stand_gauge = RIFT
	psychic.last_stand_min_tier = 3
	psychic.last_stand_uses_per_combat = 1
	_registry.add(psychic)
	_registry.add(_character(&"character.fx_tank", 8, [GRUDGE] as Array[StringName]))
	_registry.add(_card(COSTLY, &"character.fx_psychic", 2))
	_registry.add(_card(CHEAP, &"character.fx_psychic", 1))
	_registry.add(_card(&"card.fx_tank_card", &"character.fx_tank", 1))
	_registry.add(_enemy(GOLEM, 500))
	_registry.add(_enemy(DOUBLE, 50))
	_s = CombatSession.new(4242, _registry, _registry.get_def(&"rules.combat"))
	_s.setup(_party(), [GOLEM])
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)


func _rift(damage_gains: bool) -> GaugeDef:
	var def: GaugeDef = GaugeDef.new()
	def.id = RIFT
	def.max_value = 100
	def.gains = [_gain(GaugeGain.CARD_PLAYED, 1, [0, 0, 18, 30, 45] as Array[int])]
	if damage_gains:
		def.gains.append(_gain(GaugeGain.DAMAGE_BLOCKED, 10, [] as Array[int]))
		def.gains.append(_gain(GaugeGain.DAMAGE_TAKEN_HP, 5, [] as Array[int]))
	def.round_end_decay = 8
	def.low_use_max_cards = 2
	def.low_use_decay = 10
	def.tiers = [15, 35, 70] as Array[int]
	def.tier_effects = [
		_modifier(1, GaugeModifier.OUTGOING_PERCENT, 10),
		_modifier(1, GaugeModifier.INCOMING_PERCENT, 10),
		_modifier(2, GaugeModifier.OUTGOING_PERCENT, 25),
		_modifier(2, GaugeModifier.INCOMING_PERCENT, 20),
		_modifier(2, GaugeModifier.ROUND_START_SELF_DAMAGE, 10),
		_modifier(3, GaugeModifier.OUTGOING_PERCENT, 50),
		_modifier(3, GaugeModifier.INCOMING_PERCENT, 30),
		_modifier(3, GaugeModifier.ROUND_END_PARTY_DAMAGE, 10),
		_modifier(3, GaugeModifier.DRAW_PENALTY, 1),
	]
	def.on_max = [
		_effect(EffectLibrary.DAMAGE, 30, EffectTargets.ALL_ENEMIES),
		_effect(EffectLibrary.DAMAGE, 30, EffectTargets.ALL_ALLIES),
		_effect(EffectLibrary.SUMMON_ENEMY, 0, EffectTargets.SELF),
	]
	def.on_max[2].enemy = DOUBLE
	return def


func _field() -> GaugeDef:
	var def: GaugeDef = GaugeDef.new()
	def.id = FIELD
	def.owner = GaugeDef.OWNER_BATTLEFIELD
	def.max_value = 100
	var gain: GaugeGain = _gain(GaugeGain.CARD_PLAYED, 1, [20, 20, 20, 20, 20] as Array[int])
	gain.attribute = ELEMENT
	def.gains = [gain]
	def.on_max = [_effect(EffectLibrary.DAMAGE, 25, EffectTargets.ALL_ENEMIES)]
	return def


func _grudge() -> GaugeDef:
	var def: GaugeDef = GaugeDef.new()
	def.id = GRUDGE
	var gain: GaugeGain = _gain(GaugeGain.DAMAGE_TAKEN_TOTAL, 1, [] as Array[int])
	gain.recoil_percent = 50
	def.gains = [gain]
	return def


func _gain(event: StringName, per: int, table: Array[int]) -> GaugeGain:
	var gain: GaugeGain = GaugeGain.new()
	gain.event = event
	gain.per = per
	gain.table = table
	return gain


func _modifier(tier: int, kind: StringName, value: int) -> GaugeModifier:
	var modifier: GaugeModifier = GaugeModifier.new()
	modifier.tier = tier
	modifier.kind = kind
	if GaugeModifier.PERCENT_KINDS.has(kind):
		modifier.percent = value
	else:
		modifier.amount = value
	return modifier


func _effect(op: StringName, amount: int, target: StringName) -> EffectSpec:
	var spec: EffectSpec = EffectSpec.new()
	spec.op = op
	spec.amount = amount
	spec.target = target
	return spec


func _character(id: StringName, speed: int, gauges: Array[StringName]) -> CharacterDef:
	var def: CharacterDef = CharacterDef.new()
	def.id = id
	def.max_hp = 200
	def.speed_min = speed
	def.speed_max = speed
	def.gauges = gauges
	return def


func _card(id: StringName, owner: StringName, cost: int) -> CardDef:
	var def: CardDef = CardDef.new()
	def.id = id
	def.owner = owner
	def.cost = cost
	return def


func _enemy(id: StringName, hp: int) -> EnemyDef:
	var def: EnemyDef = EnemyDef.new()
	def.id = id
	def.max_hp = hp
	var part: PartDef = PartDef.new()
	part.id = &"part.%s_body" % String(id).split(".")[1]
	part.max_stagger = hp + 100
	part.speed_min = 1
	part.speed_max = 1
	var action: EnemyActionSpec = EnemyActionSpec.new()
	action.target_rule = EnemyActionSpec.SELF
	action.idle = true
	part.actions = [action]
	def.parts = [part]
	return def


func _party() -> Array[Dictionary]:
	var psychic: Array[StringName] = []
	var tank: Array[StringName] = []
	for i: int in 9:
		psychic.append(SPARK if i == 7 else (COSTLY if i % 2 == 0 else CHEAP))
		tank.append(&"card.fx_tank_card")
	return [
		{"slot": 0, "character": &"character.fx_psychic", "deck": psychic},
		{"slot": 1, "character": &"character.fx_tank", "deck": tank},
		{"slot": 2, "character": &"character.fx_tank", "deck": tank},
	]


func _run(spec: EffectSpec, source: Dictionary, target: Dictionary) -> void:
	var targets: Array[Dictionary] = [target]
	_s.pipeline.run(_s, [QueuedEffect.new(spec, source, targets)] as Array[QueuedEffect], _ctx)


func _hit(amount: int, target: Dictionary, source: Dictionary = UnitRef.enemy_part(0, 0)) -> void:
	_run(_effect(EffectLibrary.DAMAGE, amount, &""), source, target)


func _gauge(slot: int, id: StringName = RIFT) -> int:
	return _s.state.allies[slot].gauges[String(id)]


func _play(card: StringName) -> void:
	CombatFixture.play(_s, 0, CombatFixture.give_card(_s, 0, card))


func _count(type: StringName) -> int:
	var count: int = 0
	for i: int in _s.proc.event_log.size():
		count += 1 if _s.proc.event_log.at(i).type == type else 0
	return count


func _ctx_count(type: StringName) -> int:
	var count: int = 0
	for e: Dictionary in _ctx.pending_events():
		count += 1 if e["type"] == type else 0
	return count


func _finish_round(round_number: int) -> void:
	while _s.state.round == round_number and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)


func test_two_cost_card_adds_18_and_one_cost_adds_0() -> void:
	_start()
	_play(COSTLY)
	assert_eq(_gauge(0), 18)
	_play(CHEAP)
	assert_eq(_gauge(0), 18)


func test_blocked_and_hp_damage_use_their_rates() -> void:
	_start()
	_s.state.allies[0].shield = 20
	_hit(20, UnitRef.ally(0))
	assert_eq(_gauge(0), 2, "20 blocked, 1 per 10")
	_hit(10, UnitRef.ally(0))
	assert_eq(_gauge(0), 4, "10 HP lost, 1 per 5")


func test_round_end_decay_with_and_without_the_low_use_bonus() -> void:
	_start()
	_s.state.allies[0].gauges[String(RIFT)] = 40
	_finish_round(1)
	assert_eq(_gauge(0), 40 - 8 - 10, "no cards played")
	_start()
	_s.state.allies[0].gauges[String(RIFT)] = 40
	_s.state.allies[0].cards_played_round = 3
	_finish_round(1)
	assert_eq(_gauge(0), 40 - 8, "three cards played")


func test_crossing_a_tier_emits_one_tier_crossed() -> void:
	_start()
	_s.state.allies[0].gauges[String(RIFT)] = 30
	_play(COSTLY)
	assert_eq(_gauge(0), 48)
	assert_eq(_count(EventTypes.GAUGE_TIER_CROSSED), 1)
	var crossed: GameEvent = null
	for i: int in _s.proc.event_log.size():
		if _s.proc.event_log.at(i).type == EventTypes.GAUGE_TIER_CROSSED:
			crossed = _s.proc.event_log.at(i)
	assert_eq(crossed.payload["tier"], 2)


func test_reaching_max_runs_on_max_summons_and_resets() -> void:
	_start(false)
	_s.state.allies[0].gauges[String(RIFT)] = 90
	_play(COSTLY)
	assert_eq(_gauge(0), 0, "reset_to")
	assert_eq(_s.state.enemies[0].hp, 500 - 30, "no attacker, so no outgoing percentage")
	assert_lt(_s.state.allies[1].hp, 200, "allies are hit too")
	assert_eq(_s.state.enemies.size(), 2)
	assert_eq(_s.state.enemies[1].enemy, DOUBLE)
	assert_eq(_count(EventTypes.ENEMY_SUMMONED), 1)
	assert_false(_s.state.timeline.has(UnitRef.enemy_part(1, 0)), "not in this round")
	_finish_round(1)
	assert_true(_s.state.timeline.has(UnitRef.enemy_part(1, 0)), "acts from the next round")


func test_field_gauge_counts_only_cards_of_its_attribute() -> void:
	_start()
	_play(CHEAP)
	assert_eq(_s.state.field_gauges.get(String(FIELD), 0), 0, "no attribute")
	_play(SPARK)
	assert_eq(_s.state.field_gauges[String(FIELD)], 20)


func test_field_gauge_at_max_runs_on_max_once_and_resets() -> void:
	_start()
	_s.state.field_gauges[String(FIELD)] = 80
	_play(SPARK)
	assert_eq(_s.state.field_gauges[String(FIELD)], 0, "reset_to")
	assert_eq(_s.state.enemies[0].hp, 500 - 25, "no attacker, so no outgoing percentage")
	assert_eq(_count(EventTypes.GAUGE_MAXED), 1)


func test_grudge_counts_own_recoil_at_half() -> void:
	_start()
	_s.state.allies[1].shield = 5
	_hit(20, UnitRef.ally(1))
	assert_eq(_gauge(1, GRUDGE), 20, "HP lost plus blocked")
	_hit(20, UnitRef.ally(1), UnitRef.ally(1))
	assert_eq(_gauge(1, GRUDGE), 30, "recoil counts 50%")


func test_last_stand_saves_once_then_the_ally_goes_down() -> void:
	_start()
	var ally: AllyState = _s.state.allies[0]
	ally.gauges[String(RIFT)] = 70
	ally.hp = 50
	_hit(60, UnitRef.ally(0))
	assert_eq(ally.hp, 1)
	assert_eq(ally.last_stand_uses, 1)
	assert_eq(_ctx_count(EventTypes.LAST_STAND_USED), 1)
	assert_eq(_ctx_count(EventTypes.UNIT_DOWN), 0)
	_hit(60, UnitRef.ally(0))
	assert_eq(ally.hp, 0)
	assert_eq(_ctx_count(EventTypes.LAST_STAND_USED), 1)
	assert_eq(_ctx_count(EventTypes.UNIT_DOWN), 1)


func test_save_round_trip_keeps_gauges_last_stand_and_summoned_enemy() -> void:
	_start()
	var ally: AllyState = _s.state.allies[0]
	ally.gauges[String(RIFT)] = 42
	ally.last_stand_uses = 1
	_s.state.allies[1].gauges[String(GRUDGE)] = 7
	var summon: EffectSpec = _effect(EffectLibrary.SUMMON_ENEMY, 0, EffectTargets.SELF)
	summon.enemy = DOUBLE
	_run(summon, UnitRef.ally(0), UnitRef.ally(0))
	var bytes: PackedByteArray = SaveCodec.encode(
		CombatSession.SAVE_KIND, CombatSession.SAVE_VERSION, _s.to_dict()
	)
	var restored: CombatSession = CombatSession.new(
		0, _registry, _registry.get_def(&"rules.combat")
	)
	restored.load_dict(SaveCodec.decode(bytes).data)
	assert_eq(restored.state_hash(), _s.state_hash())
	assert_eq(restored.state.allies[0].gauges[String(RIFT)], 42)
	assert_eq(restored.state.allies[0].last_stand_uses, 1)
	assert_eq(restored.state.allies[1].gauges[String(GRUDGE)], 7)
	assert_eq(restored.state.enemies.size(), 2)
	assert_eq(restored.gauge_triggers.size(), _s.gauge_triggers.size(), "triggers are rebuilt")
