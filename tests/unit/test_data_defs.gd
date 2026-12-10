extends GutTest

const FIXTURES: String = "res://tests/fixtures/data"
const RETIRED_FIXTURES: String = "res://tests/fixtures/data_retired"


func _character(id: StringName = &"character.hero") -> CharacterDef:
	var c: CharacterDef = CharacterDef.new()
	c.id = id
	c.speed_min = 1
	c.speed_max = 3
	c.max_hp = 10
	return c


func _attribute(id: StringName = &"attribute.fire") -> AttributeDef:
	var a: AttributeDef = AttributeDef.new()
	a.id = id
	a.gauge = &"gauge.field"
	return a


func _field_gauge() -> GaugeDef:
	var g: GaugeDef = GaugeDef.new()
	g.id = &"gauge.field"
	g.owner = GaugeDef.OWNER_BATTLEFIELD
	return g


func _card(id: StringName = &"card.hero_slash") -> CardDef:
	var c: CardDef = CardDef.new()
	c.id = id
	c.owner = &"character.hero"
	c.cost = 1
	c.rarity = &"common"
	return c


func _part(id: StringName) -> PartDef:
	var p: PartDef = PartDef.new()
	p.id = id
	p.max_stagger = 5
	p.speed_min = 1
	p.speed_max = 2
	var effect: EffectSpec = EffectSpec.new()
	effect.op = &"damage"
	effect.amount = 1
	var action: EnemyActionSpec = EnemyActionSpec.new()
	action.effects = [effect]
	action.target_rule = &"random_ally"
	p.actions = [action]
	return p


func _enemy(id: StringName = &"enemy.slime") -> EnemyDef:
	var e: EnemyDef = EnemyDef.new()
	e.id = id
	e.max_hp = 3
	e.parts = [_part(&"part.body")]
	return e


## Registry holding a valid character and attribute, for checks that reference them.
func _base_registry() -> ContentRegistry:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.add(_character())
	reg.add(_attribute())
	reg.add(_field_gauge())
	return reg


func _has_problem(problems: Array[String], needle: String) -> bool:
	for p: String in problems:
		if p.contains(needle):
			return true
	return false


# 1. Loading the fixture folder
func test_load_dir_registers_fixture_content_and_sorts_by_id() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir(FIXTURES)
	assert_true(reg.has(&"character.knight"))
	assert_true(reg.has(&"attribute.fire"))
	assert_true(reg.has(&"enemy.stone_golem"))
	var cards: Array[ContentDef] = reg.all_of(&"card")
	assert_eq(cards.size(), 2)
	assert_eq(cards[0].id, &"card.knight_flame_slash")
	assert_eq(cards[1].id, &"card.knight_strike")
	assert_eq(reg.all_of(&"enemy")[0].parts.size(), 2)


func test_non_content_resources_are_ignored() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir(FIXTURES)
	var total: int = 0
	for prefix: StringName in [
		&"character", &"card", &"enemy", &"attribute", &"equipment", &"relic"
	]:
		total += reg.all_of(prefix).size()
	assert_eq(total, 5, "plain.tres is not content")


func test_good_fixtures_report_no_problems() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir(FIXTURES)
	assert_eq(reg.validate(), [] as Array[String])


# 2. Key derivation
func test_name_key_derives_from_id() -> void:
	var c: CardDef = _card(&"card.knight_strike")
	assert_eq(c.name_key(), "CARD_KNIGHT_STRIKE_NAME")
	assert_eq(_enemy(&"enemy.stone_golem").name_key(), "ENEMY_STONE_GOLEM_NAME")


# 3. Registry-level checks
func test_malformed_ids_are_reported() -> void:
	for bad: StringName in [
		&"Card.upper", &"card_no_dot", &"card.Bad-Name", &"card.", &".name", &"card.a.b", &""
	]:
		var reg: ContentRegistry = _base_registry()
		var c: CardDef = _card(bad)
		reg.add(c)
		assert_true(_has_problem(reg.validate(), "id"), "id '%s' should be reported" % bad)


func test_id_prefix_must_match_class() -> void:
	var reg: ContentRegistry = _base_registry()
	reg.add(_card(&"enemy.hero_slash"))
	assert_true(_has_problem(reg.validate(), "has type 'enemy' but this definition is 'card'"))


func test_file_name_must_match_id_name() -> void:
	var reg: ContentRegistry = _base_registry()
	reg.add(_card(&"card.hero_slash"), "res://data/cards/other_name.tres")
	assert_true(_has_problem(reg.validate(), "file name must be 'hero_slash.tres'"))

	var ok: ContentRegistry = _base_registry()
	ok.add(_card(&"card.hero_slash"), "res://data/cards/hero_slash.tres")
	assert_eq(ok.validate(), [] as Array[String])


func test_duplicate_ids_are_reported() -> void:
	var reg: ContentRegistry = _base_registry()
	reg.add(_card())
	reg.add(_card())
	assert_true(_has_problem(reg.validate(), "duplicate id 'card.hero_slash'"))


func test_retired_ids_are_reported() -> void:
	var reg: ContentRegistry = _base_registry()
	reg.add_retired(&"card.hero_slash")
	reg.add(_card())
	assert_true(_has_problem(reg.validate(), "retired"))


func test_retired_file_is_read_with_comments_and_blank_lines() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir(RETIRED_FIXTURES)
	assert_true(reg.is_retired(&"card.old_strike"))
	assert_false(reg.is_retired(&"# fixture retired list"))
	assert_false(reg.is_retired(&""))

	var missing: ContentRegistry = ContentRegistry.new()
	missing.load_dir(FIXTURES)
	assert_false(missing.is_retired(&"card.old_strike"), "no retired file means an empty list")


func test_registry_runs_each_definitions_own_validate() -> void:
	var reg: ContentRegistry = _base_registry()
	var bad: CharacterDef = _character(&"character.bad")
	bad.max_hp = 0
	reg.add(bad)
	var problems: Array[String] = reg.validate()
	assert_true(_has_problem(problems, "character.bad: max_hp must be > 0"))


# 4. Per-class checks
func test_character_checks() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	var c: CharacterDef = _character()
	c.speed_min = 5
	c.speed_max = 2
	c.max_hp = 0
	var problems: Array[String] = c.validate(reg)
	assert_true(_has_problem(problems, "speed_min"))
	assert_true(_has_problem(problems, "max_hp"))
	assert_eq(_character().validate(reg), [] as Array[String])


func test_card_checks() -> void:
	var reg: ContentRegistry = _base_registry()
	reg.add(_card())
	var c: CardDef = _card(&"card.other")
	c.cost = -1
	assert_true(_has_problem(c.validate(reg), "cost must be >= 0"))

	c = _card(&"card.other")
	c.owner = &"character.ghost"
	assert_true(_has_problem(c.validate(reg), "owner 'character.ghost' does not exist"))

	c = _card(&"card.other")
	c.owner = &"attribute.fire"
	assert_true(_has_problem(c.validate(reg), "is not a character"))

	c = _card(&"card.other")
	c.attribute = &"attribute.ghost"
	assert_true(_has_problem(c.validate(reg), "attribute 'attribute.ghost' does not exist"))

	c = _card(&"card.other")
	c.attribute = &"character.hero"
	assert_true(_has_problem(c.validate(reg), "is not an attribute"))

	c = _card(&"card.other")
	c.attribute = &"attribute.fire"
	assert_eq(c.validate(reg), [] as Array[String], "empty or existing attribute is fine")


func test_card_token_checks() -> void:
	var reg: ContentRegistry = _base_registry()
	var c: CardDef = _card(&"card.other")
	c.rarity = &"Rare!"
	c.keywords = [&"ok_word", &"Bad Word"]
	c.tags = [&"fine", &"NOPE"]
	var problems: Array[String] = c.validate(reg)
	assert_true(_has_problem(problems, "rarity 'Rare!'"))
	assert_true(_has_problem(problems, "keyword 'Bad Word'"))
	assert_true(_has_problem(problems, "tag 'NOPE'"))
	assert_false(_has_problem(problems, "ok_word"))
	assert_false(_has_problem(problems, "'fine'"))


func test_enemy_and_part_checks() -> void:
	var reg: ContentRegistry = ContentRegistry.new()
	var e: EnemyDef = _enemy()
	e.parts = []
	assert_true(_has_problem(e.validate(reg), "parts must not be empty"))

	e = _enemy()
	e.parts = [_part(&"part.body"), _part(&"part.body")]
	assert_true(_has_problem(e.validate(reg), "appears more than once"))

	e = _enemy()
	var weak: PartDef = _part(&"part.body")
	weak.max_stagger = 0
	weak.speed_min = 4
	weak.speed_max = 1
	e.parts = [weak]
	var problems: Array[String] = e.validate(reg)
	assert_true(_has_problem(problems, "max_stagger must be > 0"))
	assert_true(_has_problem(problems, "speed_min"))

	e = _enemy()
	e.parts = [_part(&"card.body")]
	assert_true(_has_problem(e.validate(reg), "part:"))
	assert_eq(_enemy().validate(reg), [] as Array[String])


func test_attribute_check() -> void:
	var a: AttributeDef = _attribute()
	assert_true(
		_has_problem(a.validate(ContentRegistry.new()), "gauge 'gauge.field' does not exist")
	)
	var reg: ContentRegistry = _base_registry()
	assert_eq(a.validate(reg), [] as Array[String])
	(reg.get_def(&"gauge.field") as GaugeDef).owner = GaugeDef.OWNER_CHARACTER
	assert_true(_has_problem(a.validate(reg), "is not a battlefield gauge"))


func test_identity_only_types_validate_and_have_prefixes() -> void:
	var eq: EquipmentDef = EquipmentDef.new()
	eq.id = &"equipment.iron_ring"
	var relic: RelicDef = RelicDef.new()
	relic.id = &"relic.old_coin"
	var reg: ContentRegistry = ContentRegistry.new()
	reg.add(eq)
	reg.add(relic)
	assert_eq(reg.validate(), [] as Array[String])
	assert_eq(reg.all_of(&"equipment").size(), 1)
	assert_eq(reg.all_of(&"relic").size(), 1)


# 5. Every problem is reported, not only the first
func test_several_problems_are_all_reported() -> void:
	var reg: ContentRegistry = _base_registry()
	var c: CardDef = _card(&"Card.Bad")
	c.cost = -3
	c.owner = &"character.ghost"
	c.rarity = &"BAD"
	reg.add(c, "res://data/cards/wrong.tres")
	reg.add(_card(&"card.dup"))
	reg.add(_card(&"card.dup"))
	var problems: Array[String] = reg.validate()
	assert_true(_has_problem(problems, "id 'Card.Bad'"))
	assert_true(_has_problem(problems, "cost must be >= 0"))
	assert_true(_has_problem(problems, "owner 'character.ghost'"))
	assert_true(_has_problem(problems, "rarity 'BAD'"))
	assert_true(_has_problem(problems, "duplicate id 'card.dup'"))
	assert_gte(problems.size(), 5)


# 6. Stable order
func test_loading_twice_gives_the_same_order() -> void:
	var a: ContentRegistry = ContentRegistry.new()
	a.load_dir(FIXTURES)
	var b: ContentRegistry = ContentRegistry.new()
	b.load_dir(FIXTURES)
	for prefix: StringName in [&"card", &"character", &"enemy", &"attribute"]:
		var ids_a: Array[StringName] = []
		for d: ContentDef in a.all_of(prefix):
			ids_a.append(d.id)
		var ids_b: Array[StringName] = []
		for d: ContentDef in b.all_of(prefix):
			ids_b.append(d.id)
		assert_eq(ids_a, ids_b)
