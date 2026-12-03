extends GutTest

var _registry: ContentRegistry
var _s: CombatSession
var _slot: int


func before_all() -> void:
	_registry = CombatFixture.registry()


func before_each() -> void:
	_s = CombatFixture.session(_registry)
	CombatFixture.submit(_s, CommandTypes.COMBAT_BEGIN)
	_slot = _s.state.current["slot"]


func _ally() -> AllyState:
	return UnitRef.unit_state(_s.state, UnitRef.ally(_slot))


## A card of the current ally's character (any slot may be first, so build the ID from its character).
func _card(name: String) -> StringName:
	return StringName("card.%s_%s" % [String(_ally().character).trim_prefix("character."), name])


func _reject_reason() -> String:
	var last: GameEvent = CombatFixture.last_event(_s)
	assert_eq(last.type, EventTypes.COMMAND_REJECTED)
	return last.payload["reason"]


func _owner_of(card: StringName) -> int:
	for a: AllyState in _s.state.allies:
		if a.deck.cards.values().has(card):
			return a.slot
	return -1


func test_strike_pays_energy_discards_and_shield_absorbs_first() -> void:
	var striker: int = _owner_of(&"card.test_knight_strike")
	_s.state.current = UnitRef.ally(striker)
	_slot = striker
	var instance: int = CombatFixture.give_card(_s, striker, &"card.test_knight_strike")
	var target: Dictionary = UnitRef.enemy_part(0, 0)
	_s.state.enemies[0].parts[0].shield = 10
	var energy: int = _ally().energy
	CombatFixture.play(_s, striker, instance, target)
	assert_eq(_ally().energy, energy - 1)
	assert_true(_ally().deck.discard.has(instance))
	assert_false(_ally().deck.hand.has(instance))
	assert_eq(_s.state.enemies[0].parts[0].shield, 0)
	assert_eq(_s.state.enemies[0].parts[0].hp, 150 - 20)


func test_reject_combat_over() -> void:
	_s.state.phase = CombatState.PHASE_WON
	CombatFixture.play(_s, _slot, 1)
	assert_eq(_reject_reason(), "combat_over")


func test_reject_not_your_turn() -> void:
	var other: int = (_slot + 1) % 3
	var instance: int = _ally().deck.hand[0]
	CombatFixture.play(_s, other, instance)
	assert_eq(_reject_reason(), "not_your_turn")


func test_reject_not_in_hand() -> void:
	var in_pile: int = _ally().deck.draw_pile[0]
	CombatFixture.play(_s, _slot, in_pile)
	assert_eq(_reject_reason(), "not_in_hand")


func test_reject_not_enough_energy() -> void:
	var instance: int = CombatFixture.give_card(
		_s, _slot, _card("strike" if _slot != 1 else "cleave")
	)
	_ally().energy = 0
	CombatFixture.play(_s, _slot, instance, UnitRef.enemy_part(0, 0))
	assert_eq(_reject_reason(), "not_enough_energy")


func test_reject_bad_target() -> void:
	var name: String = "strike" if _slot != 1 else "hinder"
	var instance: int = CombatFixture.give_card(_s, _slot, _card(name))
	CombatFixture.play(_s, _slot, instance, UnitRef.ally(0))
	assert_eq(_reject_reason(), "bad_target")
	CombatFixture.play(_s, _slot, instance, {})
	assert_eq(_reject_reason(), "bad_target")
	_s.state.enemies[0].parts[0].hp = 0
	CombatFixture.play(_s, _slot, instance, UnitRef.enemy_part(0, 0))
	assert_eq(_reject_reason(), "bad_target", "a down target is not valid")
	CombatFixture.play(_s, _slot, instance, UnitRef.enemy_part(9, 0))
	assert_eq(_reject_reason(), "bad_target", "out of range")


func test_rejected_play_changes_nothing() -> void:
	var before: String = _s.state_hash()
	CombatFixture.play(_s, _slot, _ally().deck.draw_pile[0])
	var last: GameEvent = CombatFixture.last_event(_s)
	assert_eq(last.type, EventTypes.COMMAND_REJECTED)
	assert_eq(_s.state_hash(), before)


func test_killing_the_last_enemy_part_wins_at_once() -> void:
	var striker: int = _owner_of(&"card.test_knight_strike")
	_s.state.current = UnitRef.ally(striker)
	_slot = striker
	_s.state.enemies[1].parts[0].hp = 0
	_s.state.enemies[0].parts[0].hp = 20
	var instance: int = CombatFixture.give_card(_s, striker, &"card.test_knight_strike")
	CombatFixture.play(_s, striker, instance, UnitRef.enemy_part(0, 0))
	assert_eq(_s.state.phase, CombatState.PHASE_WON)
	assert_eq(CombatFixture.last_event(_s).type, EventTypes.COMBAT_WON)
	assert_true(_s.state.current.is_empty())


func test_guard_cleave_mend_and_rally_effects() -> void:
	var knight: int = _owner_of(&"card.test_knight_guard")
	var mage: int = _owner_of(&"card.test_mage_cleave")
	_s.state.current = UnitRef.ally(knight)
	var guard: int = CombatFixture.give_card(_s, knight, &"card.test_knight_guard")
	CombatFixture.play(_s, knight, guard)
	assert_eq(UnitRef.unit_state(_s.state, UnitRef.ally(knight)).shield, 25)
	_s.state.current = UnitRef.ally(mage)
	var cleave: int = CombatFixture.give_card(_s, mage, &"card.test_mage_cleave")
	CombatFixture.play(_s, mage, cleave)
	assert_eq(_s.state.enemies[0].parts[0].hp, 150 - 20)
	assert_eq(_s.state.enemies[1].parts[0].hp, 300 - 20)
	UnitRef.unit_state(_s.state, UnitRef.ally(knight)).hp = 100
	var mend: int = CombatFixture.give_card(_s, mage, &"card.test_mage_mend")
	CombatFixture.play(_s, mage, mend, UnitRef.ally(knight))
	assert_eq(UnitRef.unit_state(_s.state, UnitRef.ally(knight)).hp, 130)
	var rogue: int = _owner_of(&"card.test_rogue_rally")
	var rally: int = CombatFixture.give_card(_s, rogue, &"card.test_rogue_rally")
	_s.state.current = UnitRef.ally(rogue)
	CombatFixture.play(_s, rogue, rally, UnitRef.ally(knight))
	assert_eq(UnitRef.unit_state(_s.state, UnitRef.ally(knight)).draw_bonus_next_round, 1)


func test_rally_bonus_draws_extra_card_next_round_only() -> void:
	var rogue: int = _owner_of(&"card.test_rogue_rally")
	_s.state.current = UnitRef.ally(rogue)
	var rally: int = CombatFixture.give_card(_s, rogue, &"card.test_rogue_rally")
	CombatFixture.play(_s, rogue, rally, UnitRef.ally(rogue))
	var hand_before: int = UnitRef.unit_state(_s.state, UnitRef.ally(rogue)).deck.hand.size()
	while _s.state.round == 1:
		CombatFixture.end_current_turn(_s)
	var after: AllyState = UnitRef.unit_state(_s.state, UnitRef.ally(rogue))
	assert_eq(after.deck.hand.size(), hand_before + 2, "1 normal + 1 bonus draw")
	assert_eq(after.draw_bonus_next_round, 0)
