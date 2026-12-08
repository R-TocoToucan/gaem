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
## What the player picks when playing: none, ally, or enemy (an enemy part).
@export var target_kind: StringName = &"none"
@export var effects: Array[EffectSpec] = []
## Percent of a gauge's card_played gain this card gives.
@export var gauge_gain_percent: int = 100


func type_prefix() -> StringName:
	return &"card"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if cost < 0:
		problems.append("cost must be >= 0 (is %d)" % cost)
	if gauge_gain_percent < 0:
		problems.append("gauge_gain_percent must be >= 0 (is %d)" % gauge_gain_percent)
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
	if not EffectTargets.KINDS.has(target_kind):
		problems.append("target_kind '%s' must be none, ally, or enemy" % target_kind)
	for spec: EffectSpec in effects:
		if spec == null:
			problems.append("effects contains an empty entry")
			continue
		if not EffectLibrary.is_op(spec.op):
			problems.append("effect op '%s' is unknown" % spec.op)
		if spec.amount < 0:
			problems.append("effect amount must be >= 0 (is %d)" % spec.amount)
		var status_issue: String = spec.ref_problem(registry)
		if not status_issue.is_empty():
			problems.append(status_issue)
		if not EffectTargets.ALL.has(spec.target):
			problems.append("effect target '%s' is unknown" % spec.target)
		elif spec.target == EffectTargets.CHOSEN and target_kind == EffectTargets.KIND_NONE:
			problems.append("a 'chosen' effect needs target_kind ally or enemy")
	return problems
