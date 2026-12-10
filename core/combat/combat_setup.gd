class_name CombatSetup
extends RefCounted
## Builds a CombatState from content. Piles start unshuffled; CombatSession shuffles them.


## party entries: {slot: int, character: StringName, deck: Array[StringName] of card IDs}.
## Allies are stored in ascending slot order; card instance IDs follow that order.
static func create(
	registry: ContentRegistry,
	party: Array[Dictionary],
	enemies: Array[StringName],
	rules: CombatRules
) -> CombatState:
	var state: CombatState = CombatState.new()
	var ordered: Array[Dictionary] = party.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["slot"] < b["slot"])
	var seen: Dictionary[int, bool] = {}
	for entry: Dictionary in ordered:
		assert(not seen.has(entry["slot"]), "create: duplicate slot %d" % entry["slot"])
		seen[entry["slot"]] = true
		state.allies.append(_make_ally(registry, entry, rules, state))
	for i: int in enemies.size():
		state.enemies.append(make_enemy(registry, i, enemies[i]))
	return state


static func _make_ally(
	registry: ContentRegistry, entry: Dictionary, rules: CombatRules, state: CombatState
) -> AllyState:
	var def_id: StringName = entry["character"]
	assert(registry.has(def_id), "create: unknown character '%s'" % def_id)
	var def: CharacterDef = registry.get_def(def_id)
	var ally: AllyState = AllyState.new()
	ally.slot = entry["slot"]
	ally.character = def_id
	ally.hp = def.max_hp
	ally.max_hp = def.max_hp
	ally.speed_min = def.speed_min
	ally.speed_max = def.speed_max
	for gauge: StringName in def.gauges:
		assert(registry.has(gauge), "create: unknown gauge '%s'" % gauge)
		ally.gauges[String(gauge)] = 0
	var deck_ids: Array = entry["deck"]
	assert(
		deck_ids.size() == rules.deck_size,
		(
			"create: slot %d deck has %d cards, expected %d"
			% [ally.slot, deck_ids.size(), rules.deck_size]
		)
	)
	var banners: Dictionary[StringName, bool] = {}
	for card_id: StringName in deck_ids:
		assert(registry.has(card_id), "create: unknown card '%s'" % card_id)
		if (registry.get_def(card_id) as CardDef).banner:
			assert(not banners.has(card_id), "create: two copies of banner '%s'" % card_id)
			banners[card_id] = true
		var instance: int = state.next_card_instance
		state.next_card_instance += 1
		ally.deck.cards[instance] = card_id
		ally.deck.draw_pile.append(instance)
	return ally


static func make_enemy(registry: ContentRegistry, index: int, enemy_id: StringName) -> EnemyState:
	assert(registry.has(enemy_id), "create: unknown enemy '%s'" % enemy_id)
	var def: EnemyDef = registry.get_def(enemy_id)
	var enemy: EnemyState = EnemyState.new()
	enemy.index = index
	enemy.enemy = enemy_id
	enemy.hp = def.max_hp
	enemy.max_hp = def.max_hp
	for part_def: PartDef in def.parts:
		var part: PartState = PartState.new()
		part.part = part_def.id
		part.stagger = part_def.max_stagger
		part.max_stagger = part_def.max_stagger
		part.speed_min = part_def.speed_min
		part.speed_max = part_def.speed_max
		enemy.parts.append(part)
	return enemy
