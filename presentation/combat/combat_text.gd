class_name CombatText
extends RefCounted
## Builds combat text from data and string-table keys. Card and intent text come from effect data,
## one key per op, so text cannot drift from the numbers.

const SCOPE_KEYS: Dictionary[StringName, String] = {
	EffectTargets.ALL_ENEMIES: "UI_COMBAT_SCOPE_ALL_ENEMIES",
	EffectTargets.ALL_ALLIES: "UI_COMBAT_SCOPE_ALL_ALLIES",
}


static func effect_text(op: StringName, amount: int, target: StringName = &"") -> String:
	var text: String = Loc.text("EFFECT_" + String(op).to_upper(), {"amount": amount})
	if SCOPE_KEYS.has(target):
		text = "%s %s" % [Loc.text(SCOPE_KEYS[target]), text]
	return text


static func effects_text(specs: Array[EffectSpec]) -> String:
	var parts: PackedStringArray = []
	for spec: EffectSpec in specs:
		parts.append(effect_text(spec.op, spec.amount, spec.target))
	return ", ".join(parts)


static func card_text(card: CardDef) -> String:
	var title: String = Loc.text(
		"UI_COMBAT_CARD", {"name": Loc.text(card.name_key()), "cost": card.cost}
	)
	return "%s\n%s" % [title, effects_text(card.effects)]


## An installed banner shows its active cost and effects, with a mark.
static func banner_text(card: CardDef) -> String:
	var title: String = Loc.text(
		"UI_COMBAT_CARD", {"name": Loc.text(card.name_key()), "cost": card.active_cost}
	)
	var mark: String = Loc.text("UI_COMBAT_BANNER_INSTALLED")
	return "%s %s\n%s" % [title, mark, effects_text(card.active_effects)]


## Display name of an ally (its character) or an enemy part (its enemy).
static func unit_name(session: CombatSession, ref: Dictionary) -> String:
	var key: String
	if UnitRef.is_ally(ref):
		var ally: AllyState = UnitRef.unit_state(session.state, ref)
		key = session.registry.get_def(ally.character).name_key()
	else:
		key = session.registry.get_def(session.state.enemies[ref["enemy"]].enemy).name_key()
	return Loc.text(key)


## "40 damage -> Knight", or "" when the part has no intent.
static func intent_text(session: CombatSession, unit: Dictionary) -> String:
	var part: PartState = UnitRef.unit_state(session.state, unit)
	if part.intent.is_empty():
		return ""
	var action: EnemyActionSpec = EnemyBrain.intent_action(session, unit)
	if action.idle:
		return Loc.text("UI_COMBAT_IDLE")
	var targets: PackedStringArray = []
	match action.target_rule:
		EnemyActionSpec.SELF:
			targets.append(Loc.text("UI_COMBAT_TARGET_SELF"))
		EnemyActionSpec.ALL_ALLIES:
			targets.append(Loc.text("UI_COMBAT_SCOPE_ALL_ALLIES"))
		_:
			for target: Dictionary in part.intent["targets"]:
				targets.append(unit_name(session, target))
	return Loc.text(
		"UI_COMBAT_INTENT", {"effects": effects_text(action.effects), "targets": ", ".join(targets)}
	)
