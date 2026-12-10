class_name CombatFixture
extends RefCounted
## Test helper: a combat built from the fixture content under tests/fixtures/combat (never data/).

const FIXTURE_DIR: String = "res://tests/fixtures/combat"
const ENCOUNTER: StringName = &"encounter.fx_default"


static func registry() -> ContentRegistry:
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir(FIXTURE_DIR)
	return reg


## One party member per slot, cycling through the fixture encounter's characters.
static func party(reg: ContentRegistry, slots: Array[int]) -> Array[Dictionary]:
	var encounter: EncounterDef = reg.get_def(ENCOUNTER)
	return EncounterSetup.party(reg, encounter.characters, slots)


## Not begun yet. Two enemies: fx_grunt and fx_brute.
static func session(
	reg: ContentRegistry, run_seed: int = 4242, slots: Array[int] = [0, 1, 2]
) -> CombatSession:
	var s: CombatSession = CombatSession.new(run_seed, reg, reg.get_def(&"rules.combat"))
	s.setup(party(reg, slots), (reg.get_def(ENCOUNTER) as EncounterDef).enemies)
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
