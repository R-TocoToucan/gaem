class_name Gauges
extends RefCounted
## Gauge values, tiers, and the kit rules built on them (gauge, character-kit). Gauges live on
## allies as {gauge ID: value}; every number comes from GaugeDef and CharacterDef.


## Tier reached at `value`: how many thresholds it has passed (0 = none).
static func tier(def: GaugeDef, value: int) -> int:
	var reached: int = 0
	for threshold: int in def.tiers:
		if value >= threshold:
			reached += 1
	return reached


## Sum of the active-tier modifiers of `kind` for one gauge.
static func tier_sum(def: GaugeDef, value: int, kind: StringName) -> int:
	var current: int = tier(def, value)
	var total: int = 0
	for modifier: GaugeModifier in def.tier_effects:
		if modifier.tier == current and modifier.kind == kind:
			total += modifier.value()
	return total


## Sum of `kind` over all gauges of `unit` (0 for an enemy or no unit).
static func percent(session: CombatSession, unit: Dictionary, kind: StringName) -> int:
	if unit.is_empty() or not UnitRef.is_ally(unit):
		return 0
	return total(session, UnitRef.unit_state(session.state, unit), kind)


static func total(session: CombatSession, ally: AllyState, kind: StringName) -> int:
	var sum: int = 0
	for id: String in ally.gauges:
		var def: GaugeDef = session.registry.get_def(StringName(id))
		sum += tier_sum(def, ally.gauges[id], kind)
	return sum


## Raises a gauge (never above its max). Emits changed, tier_crossed per tier passed, and maxed.
static func add(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	gauge: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not _live(session, target, gauge):
		return results
	var values: Dictionary = _values(session, target)
	var def: GaugeDef = session.registry.get_def(gauge)
	var before: int = values.get(String(gauge), 0)
	var after: int = before + amount
	if def.max_value > 0:
		after = mini(after, def.max_value)
	_store(values, def, target, after, ctx, results)
	for i: int in def.tiers.size():
		if before < def.tiers[i] and after >= def.tiers[i]:
			if target == session.play.source:
				session.play.crossed = true
			EffectLibrary.record(
				results,
				ctx,
				EventTypes.GAUGE_TIER_CROSSED,
				{"owner": target, "gauge": String(gauge), "tier": i + 1}
			)
	if def.max_value > 0 and before < def.max_value and after == def.max_value:
		EffectLibrary.record(
			results, ctx, EventTypes.GAUGE_MAXED, {"owner": target, "gauge": String(gauge)}
		)
	return results


static func reduce(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	gauge: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if _live(session, target, gauge):
		var values: Dictionary = _values(session, target)
		var held: int = values.get(String(gauge), 0)
		_store(
			values, session.registry.get_def(gauge), target, maxi(0, held - amount), ctx, results
		)
	return results


## Removes up to `amount` (0 = all) and remembers it for `scale_by: consumed` in the same card.
static func consume(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	amount: int,
	gauge: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not _live(session, target, gauge):
		return results
	var values: Dictionary = _values(session, target)
	var held: int = values.get(String(gauge), 0)
	var removed: int = held if amount == 0 else mini(amount, held)
	session.consumed = removed
	_store(values, session.registry.get_def(gauge), target, held - removed, ctx, results)
	return results


## After on_max: the gauge goes to its reset value.
static func reset(
	session: CombatSession,
	_source: Dictionary,
	target: Dictionary,
	_amount: int,
	gauge: StringName,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if _live(session, target, gauge):
		var def: GaugeDef = session.registry.get_def(gauge)
		_store(_values(session, target), def, target, def.reset_to, ctx, results)
	return results


## True if the ally survives a lethal hit at 1 HP: its last-stand gauge is at the needed tier and
## uses remain. Counts the use.
static func use_last_stand(session: CombatSession, ally: AllyState) -> bool:
	var def: CharacterDef = session.registry.get_def(ally.character)
	if def.last_stand_gauge == &"" or ally.last_stand_uses >= def.last_stand_uses_per_combat:
		return false
	var gauge: GaugeDef = session.registry.get_def(def.last_stand_gauge)
	if tier(gauge, ally.gauges[String(gauge.id)]) < def.last_stand_min_tier:
		return false
	ally.last_stand_uses += 1
	return true


## Triggers are not saved: drop the old ones and register the set for every gauge of every ally.
static func rebuild_triggers(session: CombatSession) -> void:
	for id: int in session.gauge_triggers:
		session.pipeline.unregister(id)
	session.gauge_triggers.clear()
	for ally: AllyState in session.state.allies:
		for id: String in ally.gauges:
			var def: GaugeDef = session.registry.get_def(StringName(id))
			for type: StringName in GaugeTrigger.EVENTS:
				var trigger: GaugeTrigger = GaugeTrigger.new(
					session.state, session.registry, UnitRef.ally(ally.slot), def, type
				)
				session.pipeline.register(trigger)
				session.gauge_triggers.append(trigger.id)
	for attribute: ContentDef in session.registry.all_of(&"attribute"):
		var def: GaugeDef = session.registry.get_def((attribute as AttributeDef).gauge)
		for type: StringName in GaugeTrigger.FIELD_EVENTS:
			var trigger: GaugeTrigger = GaugeTrigger.new(
				session.state, session.registry, {}, def, type
			)
			session.pipeline.register(trigger)
			session.gauge_triggers.append(trigger.id)


## An effect spec for the internal gauge ops and the damage a gauge causes.
static func spec(op: StringName, amount: int, gauge: StringName = &"") -> EffectSpec:
	var out: EffectSpec = EffectSpec.new()
	out.op = op
	out.amount = amount
	out.gauge = gauge
	return out


## True if `target` holds `gauge` and may change it: a living ally with it, or the battlefield (an
## empty target) for a battlefield gauge. A down ally's gauges stop changing.
static func _live(session: CombatSession, target: Dictionary, gauge: StringName) -> bool:
	if target.is_empty():
		return session.registry.get_def(gauge).owner == GaugeDef.OWNER_BATTLEFIELD
	if not UnitRef.is_ally(target):
		return false
	var ally: AllyState = UnitRef.unit_state(session.state, target)
	return ally.hp > 0 and ally.gauges.has(String(gauge))


static func _values(session: CombatSession, target: Dictionary) -> Dictionary:
	if target.is_empty():
		return session.state.field_gauges
	return (UnitRef.unit_state(session.state, target) as AllyState).gauges


static func _store(
	values: Dictionary,
	def: GaugeDef,
	owner: Dictionary,
	value: int,
	ctx: CommandContext,
	results: Array[Dictionary]
) -> void:
	var delta: int = value - values.get(String(def.id), 0)
	if delta == 0:
		return
	values[String(def.id)] = value
	EffectLibrary.record(
		results,
		ctx,
		EventTypes.GAUGE_CHANGED,
		{"owner": owner, "gauge": String(def.id), "value": value, "delta": delta}
	)
