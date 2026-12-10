class_name EffectConditions
extends RefCounted
## Conditions (card-keywords 2.1) and amount scaling (2.2). Both read the card being resolved.


## `source` is the acting unit's ref; only an ally can satisfy a condition.
static func holds(
	state: CombatState,
	registry: ContentRegistry,
	play: CardPlayState,
	spec: ConditionSpec,
	source: Dictionary
) -> bool:
	if spec == null:
		return true
	if source.is_empty() or not UnitRef.is_ally(source):
		return false
	var ally: AllyState = UnitRef.unit_state(state, source)
	match spec.kind:
		ConditionSpec.GAUGE_TIER_AT_LEAST:
			var def: GaugeDef = registry.get_def(spec.gauge)
			return Gauges.tier(def, ally.gauges.get(String(spec.gauge), 0)) >= spec.value
		ConditionSpec.TIER_CROSSED:
			return play.crossed
		ConditionSpec.TARGET_HAS_STATUS:
			if play.chosen.is_empty():
				return false
			return Statuses.stacks(state, play.chosen, registry.get_def(spec.status)) > 0
		ConditionSpec.BANNER_COUNT_AT_LEAST:
			return Banners.count(ally) >= spec.value
	return false


## The spec's amount plus (scaling value x scale_per).
static func scaled_amount(session: CombatSession, spec: EffectSpec, source: Dictionary) -> int:
	var value: int = 0
	var ally: AllyState = null
	if not source.is_empty() and UnitRef.is_ally(source):
		ally = UnitRef.unit_state(session.state, source)
	match spec.scale_by:
		EffectSpec.SCALE_GAUGE_VALUE:
			if ally != null:
				value = ally.gauges.get(String(spec.gauge), 0)
		EffectSpec.SCALE_CONSUMED:
			value = session.consumed
		EffectSpec.SCALE_BANNER_COUNT:
			if ally != null:
				value = Banners.count(ally)
		EffectSpec.SCALE_STATUS_STACKS:
			if not session.play.chosen.is_empty():
				value = Statuses.stacks(
					session.state, session.play.chosen, session.registry.get_def(spec.status)
				)
	return spec.amount + value * spec.scale_per
