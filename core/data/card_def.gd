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
## The card can be played only while this holds (reject reason requirement_not_met); null = always.
@export var requires: ConditionSpec
## Played once: its card_triggers stay for the combat and the card leaves the deck cycle.
@export var persistent: bool = false
## Reactions of a persistent card or an installed banner.
@export var card_triggers: Array[CardTriggerSpec] = []
## Playing installs it (it stays in hand); active_cost and active_effects are its activation.
@export var banner: bool = false
@export var active_cost: int = 0
@export var active_effects: Array[EffectSpec] = []
## Passive flat damage changes for the owner's party while the banner is installed.
@export var banner_modifiers: Array[BannerModifier] = []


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
		_effect_problems(registry, spec, false, problems)
	_keyword_problems(registry, problems)
	return problems


func _keyword_problems(registry: ContentRegistry, problems: Array[String]) -> void:
	if requires != null:
		var issue: String = requires.problem(registry)
		if not issue.is_empty():
			problems.append("requires: " + issue)
	if persistent and banner:
		problems.append("a card cannot be both persistent and a banner")
	if not card_triggers.is_empty() and not persistent and not banner:
		problems.append("card_triggers need a persistent card or a banner")
	if not banner and (active_cost != 0 or not active_effects.is_empty()):
		problems.append("active_cost and active_effects are only for banners")
	if not banner and not banner_modifiers.is_empty():
		problems.append("banner_modifiers are only for banners")
	for modifier: BannerModifier in banner_modifiers:
		if not BannerModifier.KINDS.has(modifier.kind):
			problems.append("banner modifier kind '%s' is unknown" % modifier.kind)
		if modifier.value <= 0:
			problems.append("banner modifier value must be > 0 (is %d)" % modifier.value)
	if active_cost < 0:
		problems.append("active_cost must be >= 0 (is %d)" % active_cost)
	for spec: EffectSpec in active_effects:
		_effect_problems(registry, spec, false, problems)
	for trigger: CardTriggerSpec in card_triggers:
		if trigger.listens_to == &"":
			problems.append("a card trigger needs listens_to")
		if trigger.condition != null:
			var issue: String = trigger.condition.problem(registry)
			if not issue.is_empty():
				problems.append("trigger condition: " + issue)
		for spec: EffectSpec in trigger.effects:
			_effect_problems(registry, spec, true, problems)


func _effect_problems(
	registry: ContentRegistry, spec: EffectSpec, in_trigger: bool, problems: Array[String]
) -> void:
	if spec == null:
		problems.append("effects contains an empty entry")
		return
	if not EffectLibrary.is_op(spec.op):
		problems.append("effect op '%s' is unknown" % spec.op)
	if spec.amount < 0:
		problems.append("effect amount must be >= 0 (is %d)" % spec.amount)
	var issue: String = spec.ref_problem(registry)
	if issue.is_empty():
		issue = spec.keyword_problem(registry, in_trigger)
	if not issue.is_empty():
		problems.append(issue)
	if not EffectTargets.ALL.has(spec.target):
		problems.append("effect target '%s' is unknown" % spec.target)
	elif spec.target == EffectTargets.CHOSEN:
		if in_trigger:
			problems.append("a trigger effect cannot target 'chosen'")
		elif target_kind == EffectTargets.KIND_NONE:
			problems.append("a 'chosen' effect needs target_kind ally or enemy")
