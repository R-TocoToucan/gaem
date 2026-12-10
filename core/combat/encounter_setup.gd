class_name EncounterSetup
extends RefCounted
## Builds a combat from an EncounterDef: a party from the characters' starter decks, then the enemies.

## The encounter the combat screen starts.
const DEFAULT_ID: StringName = &"encounter.sample_default"


## A set-up (not yet begun) combat for `encounter_id`, one party member per character.
static func create_session(
	run_seed: int,
	registry: ContentRegistry,
	encounter_id: StringName,
	decks: Dictionary[int, Array] = {}
) -> CombatSession:
	var encounter: EncounterDef = registry.get_def(encounter_id)
	var session: CombatSession = CombatSession.new(
		run_seed, registry, registry.get_def(&"rules.combat")
	)
	var slots: Array[int] = []
	for slot: int in encounter.characters.size():
		slots.append(slot)
	session.setup(party(registry, encounter.characters, slots, decks), encounter.enemies)
	return session


## One party member per slot; `characters` cycle by position. Each deck is `decks[slot]` when
## given, else the starter deck.
static func party(
	registry: ContentRegistry,
	characters: Array[StringName],
	slots: Array[int],
	decks: Dictionary[int, Array] = {}
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in slots.size():
		var character: StringName = characters[i % characters.size()]
		var deck: Array[StringName] = []
		deck.assign(decks.get(slots[i], (registry.get_def(character) as CharacterDef).starter_deck))
		out.append({"slot": slots[i], "character": character, "deck": deck})
	return out
