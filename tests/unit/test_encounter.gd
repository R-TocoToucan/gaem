extends GutTest

var _registry: ContentRegistry


func before_all() -> void:
	_registry = CombatFixture.registry()


func _encounter(characters: Array[StringName], enemies: Array[StringName]) -> EncounterDef:
	var def: EncounterDef = EncounterDef.new()
	def.id = &"encounter.fx_probe"
	def.characters = characters
	def.enemies = enemies
	return def


func test_fixture_encounter_is_valid() -> void:
	var def: EncounterDef = _registry.get_def(CombatFixture.ENCOUNTER)
	assert_eq(def.validate(_registry), [])


func test_validation_names_unknown_and_wrongly_typed_ids() -> void:
	var def: EncounterDef = _encounter(
		[&"character.fx_nobody", &"enemy.fx_grunt"] as Array[StringName],
		[&"enemy.fx_grunt", &"character.fx_knight"] as Array[StringName]
	)
	var problems: Array[String] = def.validate(_registry)
	assert_eq(problems.size(), 3, "\n".join(problems))
	assert_eq(_encounter([], []).validate(_registry).size(), 2, "both lists are required")


func test_a_starter_deck_of_the_wrong_size_is_reported() -> void:
	var short: CharacterDef = CharacterDef.new()
	short.id = &"character.fx_short"
	short.starter_deck = [&"card.fx_knight_strike"] as Array[StringName]
	_registry.add(short)
	var def: EncounterDef = _encounter(
		[short.id] as Array[StringName], [&"enemy.fx_grunt"] as Array[StringName]
	)
	assert_eq(def.validate(_registry).size(), 1)


func test_create_session_builds_one_ally_per_character_from_its_starter_deck() -> void:
	var s: CombatSession = EncounterSetup.create_session(1, _registry, CombatFixture.ENCOUNTER)
	var def: EncounterDef = _registry.get_def(CombatFixture.ENCOUNTER)
	assert_eq(s.state.allies.size(), def.characters.size())
	assert_eq(s.state.enemies.size(), def.enemies.size())
	var starter: Array[StringName] = (
		(_registry.get_def(def.characters[0]) as CharacterDef).starter_deck
	)
	assert_eq(s.state.allies[0].deck.cards.values(), starter)


func test_a_given_deck_replaces_the_starter_deck() -> void:
	var deck: Array[StringName] = []
	deck.assign(_registry.get_def(&"character.fx_knight").starter_deck)
	deck[0] = &"card.fx_knight_strike"
	var decks: Dictionary[int, Array] = {0: deck}
	var s: CombatSession = EncounterSetup.create_session(
		5, _registry, CombatFixture.ENCOUNTER, decks
	)
	var given: Array = s.state.allies[0].deck.cards.values()
	assert_eq(given, deck, "slot 0 plays the given deck")
	var starter: Array = _registry.get_def(&"character.fx_mage").starter_deck
	assert_eq(s.state.allies[1].deck.cards.values(), starter, "slot 1 keeps its starter deck")
