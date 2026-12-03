class_name TestEncounter
extends RefCounted
## Temporary M1a encounter built from the test_* content: three test characters vs two enemies.
## Replaced by real encounters when runs exist (M2).

const CHARACTERS: Array[StringName] = [
	&"character.test_knight", &"character.test_mage", &"character.test_rogue"
]
const ENEMIES: Array[StringName] = [&"enemy.test_grunt", &"enemy.test_brute"]


## A set-up (not yet begun) combat. Each character's deck is its own cards, repeated evenly.
static func create_session(run_seed: int, registry: ContentRegistry) -> CombatSession:
	var rules: CombatRules = registry.get_def(&"rules.combat")
	var session: CombatSession = CombatSession.new(run_seed, registry, rules)
	var slots: Array[int] = []
	for slot: int in CHARACTERS.size():
		slots.append(slot)
	session.setup(party(registry, slots), ENEMIES)
	return session


## One party member per slot; characters cycle by position.
static func party(registry: ContentRegistry, slots: Array[int]) -> Array[Dictionary]:
	var size: int = (registry.get_def(&"rules.combat") as CombatRules).deck_size
	var out: Array[Dictionary] = []
	for i: int in slots.size():
		var character: StringName = CHARACTERS[i % CHARACTERS.size()]
		out.append(
			{"slot": slots[i], "character": character, "deck": _deck(registry, character, size)}
		)
	return out


static func _deck(registry: ContentRegistry, character: StringName, size: int) -> Array[StringName]:
	var own: Array[StringName] = []
	for def: ContentDef in registry.all_of(&"card"):
		if (def as CardDef).owner == character:
			own.append(def.id)
	assert(
		not own.is_empty() and size % own.size() == 0, "deck_size must divide evenly by owned cards"
	)
	var deck: Array[StringName] = []
	for copy: int in size / own.size():
		deck.append_array(own)
	return deck
