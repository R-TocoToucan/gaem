class_name CombatFixture
extends RefCounted
## Test helper: a combat built from the test_* content under data/.


static func registry() -> ContentRegistry:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir("res://data")
	return reg


## Not begun yet. Two enemies: test_grunt and test_brute.
static func session(
	reg: ContentRegistry, run_seed: int = 4242, slots: Array[int] = [0, 1, 2]
) -> CombatSession:
	var s: CombatSession = CombatSession.new(run_seed, reg, reg.get_def(&"rules.combat"))
	s.setup(TestEncounter.party(reg, slots), TestEncounter.ENEMIES)
	return s


static func submit(s: CombatSession, type: StringName, slot: int = -1) -> void:
	s.proc.submit(GameCommand.new(type, slot, {}))
	s.proc.process_pending()


## Ends the current ally's turn the way its controller would.
static func end_current_turn(s: CombatSession) -> void:
	submit(s, CommandTypes.TURN_END, s.state.current["slot"])


## Returns a copy of `card_id` in the ally's hand, moving one there from its piles if needed.
static func give_card(s: CombatSession, slot: int, card_id: StringName) -> int:
	var ally: AllyState = UnitRef.unit_state(s.state, UnitRef.ally(slot))
	var deck: DeckState = ally.deck
	for instance: int in deck.hand:
		if deck.cards[instance] == card_id:
			return instance
	for instance: int in deck.cards:
		if deck.cards[instance] == card_id:
			deck.draw_pile.erase(instance)
			deck.discard.erase(instance)
			deck.hand.append(instance)
			return instance
	assert(false, "give_card: no free copy of %s" % card_id)
	return -1


static func play(s: CombatSession, slot: int, instance: int, target: Dictionary = {}) -> void:
	s.proc.submit(
		GameCommand.new(CommandTypes.CARD_PLAY, slot, {"instance": instance, "target": target})
	)
	s.proc.process_pending()


static func last_event(s: CombatSession) -> GameEvent:
	return s.proc.event_log.at(s.proc.event_log.size() - 1)
