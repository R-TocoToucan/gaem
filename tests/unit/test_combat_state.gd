extends GutTest

const SEED: int = 4242
var _registry: ContentRegistry
var _rules: CombatRules


func before_all() -> void:
	_registry = CombatFixture.registry()
	_rules = _registry.get_def(&"rules.combat")


func _party(slots: Array[int]) -> Array[Dictionary]:
	return CombatFixture.party(_registry, slots)


func _session(slots: Array[int] = [0, 1, 2]) -> CombatSession:
	var s: CombatSession = CombatSession.new(SEED, _registry, _rules)
	s.setup(_party(slots), [&"enemy.fx_grunt", &"enemy.fx_brute"])
	return s


func _begin(s: CombatSession) -> void:
	s.proc.submit(GameCommand.new(CommandTypes.COMBAT_BEGIN, -1, {}))
	s.proc.process_pending()


func test_rules_data_values_and_validity() -> void:
	assert_eq(_rules.deck_size, 9)
	assert_eq(_rules.hand_limit, 7)
	assert_eq(_rules.validate(_registry), [])


func test_setup_builds_allies_and_enemies_from_content() -> void:
	var st: CombatState = _session().state
	assert_eq(st.allies.size(), 3)
	assert_eq(st.enemies.size(), 2)
	assert_eq(st.allies[1].character, &"character.fx_mage")
	assert_eq(st.allies[1].hp, 200)
	assert_eq(st.allies[1].max_hp, 200)
	assert_eq(st.allies[1].speed_min, 4)
	assert_eq(st.allies[1].speed_max, 8)
	assert_eq(st.allies[1].deck.cards.size(), 9)
	assert_eq(st.allies[1].deck.draw_pile.size(), 9)
	assert_eq(st.enemies[0].enemy, &"enemy.fx_grunt")
	assert_eq(st.enemies[0].hp, 150)
	assert_eq(st.enemies[1].max_hp, 300)
	assert_eq(st.enemies[1].parts[0].max_stagger, 400)
	assert_eq(st.next_card_instance, 28)


func test_card_instance_ids_are_unique_across_the_combat() -> void:
	var seen: Dictionary[int, bool] = {}
	for ally: AllyState in _session().state.allies:
		for instance: int in ally.deck.cards:
			assert_false(seen.has(instance))
			seen[instance] = true
	assert_eq(seen.size(), 27)


func test_party_size_comes_from_setup() -> void:
	assert_eq(_session([5]).state.allies.size(), 1)
	assert_eq(_session([0, 1, 2, 3, 4]).state.allies.size(), 5)
	var odd: CombatState = _session([7, 2]).state
	assert_eq(odd.allies[0].slot, 2, "allies are kept in ascending slot order")


func test_begin_draws_start_hand_for_every_ally_in_slot_order() -> void:
	var s: CombatSession = _session([2, 0, 1])
	_begin(s)
	for ally: AllyState in s.state.allies:
		assert_eq(ally.deck.hand.size(), _rules.start_hand)
		assert_eq(ally.deck.draw_pile.size(), _rules.deck_size - _rules.start_hand)
	assert_eq(s.proc.event_log.at(0).type, EventTypes.COMBAT_STARTED)
	var drawn: Array[GameEvent] = []
	for i: int in s.proc.event_log.size():
		if s.proc.event_log.at(i).type == EventTypes.CARD_DRAWN:
			drawn.append(s.proc.event_log.at(i))
	assert_eq(drawn.size(), 3 * _rules.start_hand)
	assert_eq(drawn[0].payload["slot"], 0)
	assert_eq(drawn[drawn.size() - 1].payload["slot"], 2)


func test_begin_twice_is_rejected() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var before: String = s.state_hash()
	_begin(s)
	var last: GameEvent = s.proc.event_log.at(s.proc.event_log.size() - 1)
	assert_eq(last.type, EventTypes.COMMAND_REJECTED)
	assert_eq(last.payload["reason"], "already_begun")
	assert_eq(s.state_hash(), before)


func test_same_seed_gives_same_starting_hands() -> void:
	var a: CombatSession = _session()
	var b: CombatSession = _session()
	_begin(a)
	_begin(b)
	assert_eq(a.state_hash(), b.state_hash())
	assert_eq(a.state.allies[0].deck.hand, b.state.allies[0].deck.hand)
	var other: CombatSession = CombatSession.new(SEED + 1, _registry, _rules)
	other.setup(_party([0, 1, 2]), [&"enemy.fx_grunt"])
	_begin(other)
	assert_ne(other.state.allies[0].deck.hand, a.state.allies[0].deck.hand)


func test_state_dict_round_trip() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var copy: CombatState = CombatState.new()
	copy.load_dict(s.state.to_dict())
	assert_eq(StateHash.of(copy.to_dict()), StateHash.of(s.state.to_dict()))
	assert_eq(copy.phase, CombatState.PHASE_ACTIONS)
	assert_eq(copy.allies[2].deck.cards, s.state.allies[2].deck.cards)


func test_field_gauge_value_survives_a_save_round_trip() -> void:
	var s: CombatSession = _session()
	_begin(s)
	s.state.field_gauges["gauge.fx_field"] = 40
	var bytes: PackedByteArray = SaveCodec.encode(
		CombatSession.SAVE_KIND, CombatSession.SAVE_VERSION, s.to_dict()
	)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(SaveCodec.decode(bytes).data)
	assert_eq(restored.state.field_gauges["gauge.fx_field"], 40)
	assert_eq(restored.state_hash(), s.state_hash())


func test_save_mid_combat_load_and_hash_matches() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var bytes: PackedByteArray = SaveCodec.encode(
		CombatSession.SAVE_KIND, CombatSession.SAVE_VERSION, s.to_dict()
	)
	var loaded: SaveResult = SaveCodec.decode(bytes)
	assert_true(loaded.ok)
	assert_eq(loaded.kind, "combat")
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(loaded.data)
	assert_eq(restored.state_hash(), s.state_hash())
	assert_eq(restored.run_seed(), SEED)


func test_part_break_state_survives_save_and_load() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var part: PartState = s.state.enemies[0].parts[0]
	part.broken = true
	part.stagger = 0
	part.cycle_index = 3
	part.modifiers = [{"kind": "disable", "percent": 0, "rounds_left": 2}]
	var bytes: PackedByteArray = SaveCodec.encode("combat", CombatSession.SAVE_VERSION, s.to_dict())
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(SaveCodec.decode(bytes).data)
	assert_eq(restored.state_hash(), s.state_hash())
	assert_true(restored.state.enemies[0].parts[0].is_disabled())


func test_version_1_combat_save_migrates_to_current_version() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var old: Dictionary = s.to_dict()
	for enemy: Dictionary in old["state"]["enemies"]:
		for part: Dictionary in enemy["parts"]:
			for key: String in [
				"stagger",
				"max_stagger",
				"broken",
				"permanently_broken",
				"break_rounds_left",
				"recover_rounds_left",
				"cycle_index",
				"modifiers"
			]:
				part.erase(key)
			part["hp"] = 40
			part["max_hp"] = 100
			part["intent"].erase("broken")
		enemy.erase("hp")
		enemy.erase("max_hp")
	var migrations: Migrations = Migrations.new()
	CombatMigrations.register(migrations)
	var v1: SaveResult = SaveCodec.decode(SaveCodec.encode("combat", 1, old))
	var upgraded: SaveResult = migrations.upgrade(v1)
	assert_true(upgraded.ok)
	assert_eq(upgraded.version, CombatSession.SAVE_VERSION)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(upgraded.data)
	var enemy: EnemyState = restored.state.enemies[0]
	assert_eq(enemy.hp, 40, "part HP summed")
	assert_eq(enemy.parts[0].stagger, 100)
	assert_eq(enemy.parts[0].max_stagger, 100)
	assert_eq(enemy.parts[0].cycle_index, restored.state.round)


func test_version_3_combat_save_migrates_to_current_version() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var old: Dictionary = s.to_dict()
	for ally: Dictionary in old["state"]["allies"]:
		for key: String in ["gauges", "last_stand_uses", "cards_played_round"]:
			ally.erase(key)
	var migrations: Migrations = Migrations.new()
	CombatMigrations.register(migrations)
	var v3: SaveResult = SaveCodec.decode(SaveCodec.encode("combat", 3, old))
	var upgraded: SaveResult = migrations.upgrade(v3)
	assert_true(upgraded.ok)
	assert_eq(upgraded.version, CombatSession.SAVE_VERSION)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(upgraded.data)
	var ally: AllyState = restored.state.allies[0]
	assert_true(ally.gauges.is_empty())
	assert_eq(ally.last_stand_uses, 0)
	assert_eq(ally.cards_played_round, 0)


func test_version_4_combat_save_migrates_to_current_version() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var old: Dictionary = s.to_dict()
	for ally: Dictionary in old["state"]["allies"]:
		ally["deck"].erase("exiled")
		ally["deck"].erase("banners")
	var migrations: Migrations = Migrations.new()
	CombatMigrations.register(migrations)
	var v4: SaveResult = SaveCodec.decode(SaveCodec.encode("combat", 4, old))
	var upgraded: SaveResult = migrations.upgrade(v4)
	assert_true(upgraded.ok)
	assert_eq(upgraded.version, CombatSession.SAVE_VERSION)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(upgraded.data)
	assert_eq(restored.state_hash(), s.state_hash())
	assert_true(restored.state.allies[0].deck.banners.is_empty())
	assert_true(restored.state.allies[0].deck.exiled.is_empty())


func test_version_5_combat_save_migrates_to_current_version() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var old: Dictionary = s.to_dict()
	old["state"].erase("field_gauges")
	var migrations: Migrations = Migrations.new()
	CombatMigrations.register(migrations)
	var v5: SaveResult = SaveCodec.decode(SaveCodec.encode("combat", 5, old))
	var upgraded: SaveResult = migrations.upgrade(v5)
	assert_true(upgraded.ok)
	assert_eq(upgraded.version, CombatSession.SAVE_VERSION)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(upgraded.data)
	assert_eq(restored.state_hash(), s.state_hash())
	assert_true(restored.state.field_gauges.is_empty())


func test_loaded_combat_continues_like_the_original() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var restored: CombatSession = CombatSession.new(0, _registry, _rules)
	restored.load_dict(
		SaveCodec.decode(SaveCodec.encode("combat", CombatSession.SAVE_VERSION, s.to_dict())).data
	)
	var ctx_a: CommandContext = CommandContext.new(0)
	var ctx_b: CommandContext = CommandContext.new(0)
	s.state.allies[0].deck.draw_pile.clear()
	restored.state.allies[0].deck.draw_pile.clear()
	s.state.allies[0].deck.discard.assign(s.state.allies[0].deck.hand.slice(0, 2))
	restored.state.allies[0].deck.discard.assign(restored.state.allies[0].deck.hand.slice(0, 2))
	var stream_a: RngStream = s.rng.stream(RngStreams.SHUFFLE)
	var stream_b: RngStream = restored.rng.stream(RngStreams.SHUFFLE)
	DeckCycle.draw(s.state.allies[0].deck, 2, 7, stream_a, ctx_a, 0)
	DeckCycle.draw(restored.state.allies[0].deck, 2, 7, stream_b, ctx_b, 0)
	assert_eq(s.state_hash(), restored.state_hash())


func test_replay_of_begin_matches() -> void:
	var s: CombatSession = _session()
	_begin(s)
	var out: Dictionary = ReplayFile.replay(
		ReplayFile.from_bytes(ReplayFile.to_bytes(s)),
		func(seed_value: int) -> DebuggableSession:
			var fresh: CombatSession = CombatSession.new(seed_value, _registry, _rules)
			fresh.setup(_party([0, 1, 2]), [&"enemy.fx_grunt", &"enemy.fx_brute"])
			return fresh
	)
	assert_true(out["matches"])
