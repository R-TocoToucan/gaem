class_name CardDef
extends ContentDef
## A card. Effects are added by card-resolution and effect-library.

## ID of the owning character (character.*).
@export var owner: StringName = &""
@export var cost: int = 0
## Lists of valid rarities and keywords are undecided design; only the token format is checked.
@export var rarity: StringName = &""
@export var keywords: Array[StringName] = []
## ID of an attribute (attribute.*), or empty for none.
@export var attribute: StringName = &""


func type_prefix() -> StringName:
	return &"card"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if cost < 0:
		problems.append("cost must be >= 0 (is %d)" % cost)
	if not registry.has(owner):
		problems.append("owner '%s' does not exist" % owner)
	elif registry.get_def(owner).type_prefix() != &"character":
		problems.append("owner '%s' is not a character" % owner)
	if attribute != &"":
		if not registry.has(attribute):
			problems.append("attribute '%s' does not exist" % attribute)
		elif registry.get_def(attribute).type_prefix() != &"attribute":
			problems.append("attribute '%s' is not an attribute" % attribute)
	if not ContentDef.is_token(String(rarity)):
		problems.append("rarity '%s' must match [a-z0-9_]+" % rarity)
	for keyword: StringName in keywords:
		if not ContentDef.is_token(String(keyword)):
			problems.append("keyword '%s' must match [a-z0-9_]+" % keyword)
	return problems
