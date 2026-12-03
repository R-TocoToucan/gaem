class_name CombatFixture
extends RefCounted
## Test helper: a combat built from the test_* content under data/.

const CHARACTERS: Array[StringName] = [
	&"character.test_knight", &"character.test_mage", &"character.test_rogue"
]

## Three distinct cards per character, three copies each.
const DECKS: Dictionary[StringName, Array] = {
	&"character.test_knight": ["strike", "guard", "cover"],
	&"character.test_mage": ["cleave", "mend", "hinder"],
	&"character.test_rogue": ["strike", "rally", "haste"],
}


static func registry() -> ContentRegistry:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir("res://data")
	return reg


static func party(slots: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in slots.size():
		var character: StringName = CHARACTERS[i % CHARACTERS.size()]
		var base: String = String(character).trim_prefix("character.")
		var deck: Array[StringName] = []
		for card: String in DECKS[character]:
			for copy: int in 3:
				deck.append(StringName("card.%s_%s" % [base, card]))
		out.append({"slot": slots[i], "character": character, "deck": deck})
	return out


## Not begun yet. Two enemies: test_grunt and test_brute.
static func session(
	reg: ContentRegistry, run_seed: int = 4242, slots: Array[int] = [0, 1, 2]
) -> CombatSession:
	var s: CombatSession = CombatSession.new(run_seed, reg, reg.get_def(&"rules.combat"))
	s.setup(party(slots), [&"enemy.test_grunt", &"enemy.test_brute"])
	return s


static func submit(s: CombatSession, type: StringName, slot: int = -1) -> void:
	s.proc.submit(GameCommand.new(type, slot, {}))
	s.proc.process_pending()


## Ends the current ally's turn the way its controller would.
static func end_current_turn(s: CombatSession) -> void:
	submit(s, CommandTypes.TURN_END, s.state.current["slot"])


## Moves one copy of `card_id` from the ally's piles into its hand and returns its instance ID.
static func give_card(s: CombatSession, slot: int, card_id: StringName) -> int:
	var ally: AllyState = UnitRef.unit_state(s.state, UnitRef.ally(slot))
	var deck: DeckState = ally.deck
	for instance: int in deck.cards:
		if deck.cards[instance] == card_id and not deck.hand.has(instance):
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
