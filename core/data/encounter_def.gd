class_name EncounterDef
extends ContentDef
## A combat setup: which characters fight which enemies (one party member per character, in order).

@export var characters: Array[StringName] = []
@export var enemies: Array[StringName] = []


func type_prefix() -> StringName:
	return &"encounter"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if characters.is_empty():
		problems.append("characters must not be empty")
	if enemies.is_empty():
		problems.append("enemies must not be empty")
	var deck_size: int = -1
	if registry.has(&"rules.combat"):
		deck_size = (registry.get_def(&"rules.combat") as CombatRules).deck_size
	for character: StringName in characters:
		if not _is_def(registry, character, &"character"):
			problems.append("character '%s' is not a character" % character)
		elif deck_size >= 0:
			var starter: int = (registry.get_def(character) as CharacterDef).starter_deck.size()
			if starter != deck_size:
				problems.append(
					(
						"character '%s' starter_deck has %d cards, expected %d"
						% [character, starter, deck_size]
					)
				)
	for enemy: StringName in enemies:
		if not _is_def(registry, enemy, &"enemy"):
			problems.append("enemy '%s' is not an enemy" % enemy)
	return problems


static func _is_def(registry: ContentRegistry, def_id: StringName, prefix: StringName) -> bool:
	return registry.has(def_id) and registry.get_def(def_id).type_prefix() == prefix
