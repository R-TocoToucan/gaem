class_name CharacterDef
extends ContentDef
## A playable character. Its kit is its gauges and, optionally, a last stand (character-kit).

@export var speed_min: int = 0
@export var speed_max: int = 0
@export var max_hp: int = 0
## IDs of gauges (gauge.*) the character owns; all start at 0 each combat.
@export var gauges: Array[StringName] = []
## Gauge that unlocks the last stand; empty = no last stand.
@export var last_stand_gauge: StringName = &""
@export var last_stand_min_tier: int = 0
@export var last_stand_uses_per_combat: int = 0
## The nine cards (deck_size) this character starts a combat with, as card IDs.
@export var starter_deck: Array[StringName] = []
## Cards the M1b-2 reward screen may offer this character.
@export var reward_pool: Array[StringName] = []


func type_prefix() -> StringName:
	return &"character"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if speed_min > speed_max:
		problems.append("speed_min (%d) must be <= speed_max (%d)" % [speed_min, speed_max])
	if max_hp <= 0:
		problems.append("max_hp must be > 0 (is %d)" % max_hp)
	for gauge: StringName in gauges:
		if not registry.has(gauge):
			problems.append("gauge '%s' does not exist" % gauge)
		elif registry.get_def(gauge).type_prefix() != &"gauge":
			problems.append("gauge '%s' is not a gauge" % gauge)
		elif (registry.get_def(gauge) as GaugeDef).owner != GaugeDef.OWNER_CHARACTER:
			problems.append("gauge '%s' is not owned by a character" % gauge)
	for list: Array[StringName] in [starter_deck, reward_pool]:
		for card: StringName in list:
			if not registry.has(card) or registry.get_def(card).type_prefix() != &"card":
				problems.append("card '%s' does not exist" % card)
			elif (registry.get_def(card) as CardDef).owner != id:
				problems.append("card '%s' belongs to another character" % card)
	if last_stand_gauge != &"":
		if not gauges.has(last_stand_gauge):
			problems.append("last_stand_gauge '%s' must be one of gauges" % last_stand_gauge)
		elif last_stand_min_tier < 1 or last_stand_uses_per_combat < 1:
			problems.append("a last stand needs min_tier >= 1 and uses_per_combat >= 1")
	return problems
