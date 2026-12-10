extends GutTest
## Keyword numbers here are fixtures; nothing is added to data/.

const RIFT: StringName = &"gauge.fx_rift"
const GRUDGE: StringName = &"gauge.fx_grudge"
const GOLEM: StringName = &"enemy.fx_golem"
const HERO: StringName = &"character.fx_hero"
const HIT: Dictionary = {"side": "enemy", "enemy": 0, "part": 0}

var _registry: ContentRegistry
var _s: CombatSession
var _cards: Array[CardDef] = []


func before_each() -> void:
	_cards = []


## One hero (slot 0, acts first) with two gauges against one idle three-part golem. The deck is
## the test's cards (a banner may appear once) padded with a do-nothing filler card.
func _start() -> void:
	_registry = CombatFixture.registry()
	_registry.add(_rift())
	_registry.add(_grudge())
	_registry.add(_hero())
	_registry.add(_golem())
	var filler: CardDef = _card("filler", 0, EffectTargets.KIND_NONE, [] as Array[EffectSpec])
	var deck: Array[StringName] = []
	for card: CardDef in _cards:
		_registry.add(card)
		if card != filler:
			deck.append(card.id)
	while deck.size() < 9:
		deck.append(filler.id)
	_s = CombatSession.new(4242, _registry, _registry.get_def(&"rules.combat"))
	_s.setup([{"slot": 0, "character": HERO, "deck": deck}], [GOLEM])
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)


func _rift() -> GaugeDef:
	var def: GaugeDef = GaugeDef.new()
	def.id = RIFT
	var gain: GaugeGain = GaugeGain.new()
	gain.event = GaugeGain.CARD_PLAYED
	gain.table = [0] as Array[int]
	def.gains = [gain]
	def.tiers = [15, 35, 70] as Array[int]
	return def


func _grudge() -> GaugeDef:
	var def: GaugeDef = GaugeDef.new()
	def.id = GRUDGE
	var gain: GaugeGain = GaugeGain.new()
	gain.event = GaugeGain.DAMAGE_TAKEN_TOTAL
	gain.recoil_percent = 50
	def.gains = [gain]
	return def


func _hero() -> CharacterDef:
	var def: CharacterDef = CharacterDef.new()
	def.id = HERO
	def.max_hp = 200
	def.speed_min = 9
	def.speed_max = 9
	def.gauges = [RIFT, GRUDGE] as Array[StringName]
	return def


func _golem() -> EnemyDef:
	var def: EnemyDef = EnemyDef.new()
	def.id = GOLEM
	def.max_hp = 1000
	for i: int in 3:
		var part: PartDef = PartDef.new()
		part.id = StringName("part.fx_golem_%d" % i)
		part.max_stagger = 10000
		part.speed_min = 1
		part.speed_max = 1
		var action: EnemyActionSpec = EnemyActionSpec.new()
		action.target_rule = EnemyActionSpec.SELF
		action.idle = true
		part.actions = [action]
		def.parts.append(part)
	return def


func _card(name: String, cost: int, kind: StringName, effects: Array[EffectSpec]) -> CardDef:
	var def: CardDef = CardDef.new()
	def.id = StringName("card.fx_%s" % name)
	def.owner = HERO
	def.cost = cost
	def.target_kind = kind
	def.effects = effects
	_cards.append(def)
	return def


func _damage(amount: int, target: StringName = EffectTargets.CHOSEN) -> EffectSpec:
	var spec: EffectSpec = EffectSpec.new()
	spec.op = EffectLibrary.DAMAGE
	spec.amount = amount
	spec.target = target
	return spec


func _tier_at_least(tier: int) -> ConditionSpec:
	var condition: ConditionSpec = ConditionSpec.new()
	condition.kind = ConditionSpec.GAUGE_TIER_AT_LEAST
	condition.gauge = RIFT
	condition.value = tier
	return condition


func _play(card: CardDef, target: Dictionary = {}) -> void:
	CombatFixture.play(_s, 0, CombatFixture.give_card(_s, 0, card.id), target)


func _hero_state() -> AllyState:
	return _s.state.allies[0]


func _golem_hp() -> int:
	return _s.state.enemies[0].hp


func _count(type: StringName) -> int:
	var count: int = 0
	for i: int in _s.proc.event_log.size():
		count += 1 if _s.proc.event_log.at(i).type == type else 0
	return count


func _reject_reason() -> String:
	var last: GameEvent = CombatFixture.last_event(_s)
	assert_eq(last.type, EventTypes.COMMAND_REJECTED)
	return last.payload["reason"]


func _finish_round(round_number: int) -> void:
	while _s.state.round == round_number and _s.state.phase == CombatState.PHASE_ACTIONS:
		CombatFixture.end_current_turn(_s)


func test_chain_hits_random_parts_and_repeat_hits_deal_half() -> void:
	var strike: EffectSpec = _damage(20)
	strike.chain = 3
	var card: CardDef = _card("chain", 0, EffectTargets.KIND_ENEMY, [strike] as Array[EffectSpec])
	_start()
	# The same picks the card will make, from a copy of the stream's current state.
	var probe: RngStream = RngStream.new()
	probe.set_state(_s.rng.stream(RngStreams.COMBAT).get_state())
	var seen: Array[int] = [0]
	var expected: int = 20
	for i: int in 3:
		var part: int = probe.pick_index(3)
		expected += 10 if seen.has(part) else 20
		seen.append(part)
	_play(card, HIT)
	assert_eq(_count(EventTypes.DAMAGE_DEALT), 4, "one hit plus three chain hits")
	assert_eq(1000 - _golem_hp(), expected)
	assert_true(expected < 80, "three random picks over three parts always repeat once or more")


func test_recoil_hurts_the_source_and_feeds_the_grudge_at_half() -> void:
	var strike: EffectSpec = _damage(40)
	strike.recoil_percent = 25
	var card: CardDef = _card("recoil", 0, EffectTargets.KIND_ENEMY, [strike] as Array[EffectSpec])
	_start()
	_play(card, HIT)
	assert_eq(_hero_state().hp, 190, "25% of 40")
	assert_eq(_hero_state().gauges[String(GRUDGE)], 5, "10 recoil counts at half")


func test_erosion_effect_runs_at_tier_2_not_at_tier_1() -> void:
	var gated: EffectSpec = _damage(30)
	gated.condition = _tier_at_least(2)
	var card: CardDef = _card("erosion", 0, EffectTargets.KIND_ENEMY, [gated] as Array[EffectSpec])
	_start()
	_hero_state().gauges[String(RIFT)] = 20
	_play(card, HIT)
	assert_eq(_golem_hp(), 1000, "tier 1")
	_hero_state().gauges[String(RIFT)] = 40
	_play(card, HIT)
	assert_eq(_golem_hp(), 970, "tier 2")


func test_threshold_effect_runs_only_when_this_card_crossed_a_tier() -> void:
	var gain: EffectSpec = EffectSpec.new()
	gain.op = EffectLibrary.GAUGE_ADD
	gain.amount = 20
	gain.target = EffectTargets.SELF
	gain.gauge = RIFT
	var crossed: EffectSpec = _damage(30)
	crossed.condition = ConditionSpec.new()
	crossed.condition.kind = ConditionSpec.TIER_CROSSED
	var card: CardDef = _card(
		"threshold", 0, EffectTargets.KIND_ENEMY, [gain, crossed] as Array[EffectSpec]
	)
	_start()
	_hero_state().gauges[String(RIFT)] = 40
	_play(card, HIT)
	assert_eq(_golem_hp(), 1000, "40 to 60 stays in tier 2")
	_hero_state().gauges[String(RIFT)] = 0
	_play(card, HIT)
	assert_eq(_golem_hp(), 970, "0 to 20 reaches tier 1")


func test_requires_rejects_a_tier_3_card_at_tier_2() -> void:
	var card: CardDef = _card(
		"requires", 0, EffectTargets.KIND_ENEMY, [_damage(30)] as Array[EffectSpec]
	)
	card.requires = _tier_at_least(3)
	_start()
	_hero_state().gauges[String(RIFT)] = 40
	_play(card, HIT)
	assert_eq(_reject_reason(), String(EventTypes.REASON_REQUIREMENT_NOT_MET))
	assert_eq(_golem_hp(), 1000)
	_hero_state().gauges[String(RIFT)] = 70
	_play(card, HIT)
	assert_eq(_golem_hp(), 970)


func test_persistent_round_end_trigger_fires_every_round_after_one_play() -> void:
	var tick: CardTriggerSpec = CardTriggerSpec.new()
	tick.listens_to = EventTypes.ROUND_ENDED
	tick.effects = [_damage(5, EffectTargets.ALL_ENEMIES)] as Array[EffectSpec]
	var card: CardDef = _card("persistent", 0, EffectTargets.KIND_NONE, [] as Array[EffectSpec])
	card.persistent = true
	card.card_triggers = [tick] as Array[CardTriggerSpec]
	_start()
	var instance: int = CombatFixture.give_card(_s, 0, card.id)
	CombatFixture.play(_s, 0, instance)
	assert_true(_hero_state().deck.exiled.has(instance))
	assert_false(_hero_state().deck.discard.has(instance), "it leaves the deck cycle")
	# Each part of the golem is hit, but the golem has one shared HP pool.
	_finish_round(1)
	assert_eq(_golem_hp(), 1000 - 15, "three parts, 5 each")
	_finish_round(2)
	assert_eq(_golem_hp(), 1000 - 30)


func test_banner_takes_a_slot_reserves_energy_and_activates_next_round() -> void:
	var card: CardDef = _card("banner", 1, EffectTargets.KIND_ENEMY, [] as Array[EffectSpec])
	card.banner = true
	card.active_cost = 1
	card.active_effects = [_damage(30)] as Array[EffectSpec]
	_start()
	var instance: int = CombatFixture.give_card(_s, 0, card.id)
	var hand_before: int = _hero_state().deck.hand.size()
	CombatFixture.play(_s, 0, instance, HIT)
	assert_eq(_hero_state().deck.hand.size(), hand_before, "the banner stays in hand")
	assert_eq(Banners.count(_hero_state()), 1)
	_s.proc.submit(
		GameCommand.new(CommandTypes.BANNER_ACTIVATE, 0, {"instance": instance, "target": HIT})
	)
	_s.proc.process_pending()
	assert_eq(_reject_reason(), String(EventTypes.REASON_INSTALLED_THIS_ROUND))
	_finish_round(1)
	assert_eq(
		_hero_state().energy, _registry.get_def(&"rules.combat").energy_per_round - 1, "1 reserved"
	)
	_s.proc.submit(
		GameCommand.new(CommandTypes.BANNER_ACTIVATE, 0, {"instance": instance, "target": HIT})
	)
	_s.proc.process_pending()
	assert_eq(_golem_hp(), 970)
	assert_eq(Banners.count(_hero_state()), 0)
	assert_true(_hero_state().deck.discard.has(instance))


func test_banner_state_survives_save_and_load() -> void:
	var card: CardDef = _card("banner_save", 0, EffectTargets.KIND_NONE, [] as Array[EffectSpec])
	card.banner = true
	_start()
	var instance: int = CombatFixture.give_card(_s, 0, card.id)
	CombatFixture.play(_s, 0, instance)
	var bytes: PackedByteArray = SaveCodec.encode(
		"combat", CombatSession.SAVE_VERSION, _s.to_dict()
	)
	var restored: CombatSession = CombatSession.new(
		0, _registry, _registry.get_def(&"rules.combat")
	)
	restored.load_dict(SaveCodec.decode(bytes).data)
	assert_eq(restored.state_hash(), _s.state_hash())
	assert_eq(Banners.count(restored.state.allies[0]), 1)


func _flat_banner(name: String, kind: StringName, value: int) -> CardDef:
	var card: CardDef = _card(name, 0, EffectTargets.KIND_NONE, [] as Array[EffectSpec])
	card.banner = true
	var modifier: BannerModifier = BannerModifier.new()
	modifier.kind = kind
	modifier.value = value
	card.banner_modifiers = [modifier] as Array[BannerModifier]
	return card


func test_flat_banners_change_every_hit_dealt_and_taken() -> void:
	var twice: EffectSpec = _damage(10)
	twice.hits = 2
	var attack: CardDef = _card("twice", 0, EffectTargets.KIND_ENEMY, [twice] as Array[EffectSpec])
	var plus: CardDef = _flat_banner("plus", BannerModifier.OUTGOING_FLAT, 3)
	var minus: CardDef = _flat_banner("minus", BannerModifier.INCOMING_FLAT, 2)
	_start()
	_play(attack, HIT)
	assert_eq(1000 - _golem_hp(), 20, "no banner")
	_play(plus)
	_play(attack, HIT)
	assert_eq(1000 - _golem_hp(), 20 + 26, "+3 on each of two hits")
	var incoming: EffectSpec = _damage(10)
	incoming.hits = 2
	var ally: Array[Dictionary] = [UnitRef.ally(0)]
	var enemy: Dictionary = UnitRef.enemy_part(0, 0)
	_s.pipeline.run(
		_s, [QueuedEffect.new(incoming, enemy, ally)] as Array[QueuedEffect], CommandContext.new(0)
	)
	assert_eq(200 - _hero_state().hp, 20, "no incoming banner")
	_play(minus)
	_s.pipeline.run(
		_s, [QueuedEffect.new(incoming, enemy, ally)] as Array[QueuedEffect], CommandContext.new(0)
	)
	assert_eq(200 - _hero_state().hp, 20 + 16, "-2 on each of two hits")
