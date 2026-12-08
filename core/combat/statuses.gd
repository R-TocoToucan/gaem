class_name Statuses
extends RefCounted
## Status instances and what they do (status-system). Instances are {status: String, stacks: int}.
## Taunt adds `source` (the taunter); paralysis adds `step` (index of its current threshold).
## All numbers come from StatusDef.


## The instance list a status lives in: the whole enemy for holder `enemy`, else the unit.
static func list_of(state: CombatState, unit: Dictionary, def: StatusDef) -> Array[Dictionary]:
	if def.holder == StatusDef.HOLDER_ENEMY and not UnitRef.is_ally(unit):
		return state.enemies[unit["enemy"]].statuses
	return UnitRef.unit_state(state, unit).statuses


## The unit a status is anchored to (an enemy-held status uses part 0).
static func holder_ref(unit: Dictionary, def: StatusDef) -> Dictionary:
	if def.holder == StatusDef.HOLDER_ENEMY and not UnitRef.is_ally(unit):
		return UnitRef.enemy_part(unit["enemy"], 0)
	return unit


static func stacks(state: CombatState, unit: Dictionary, def: StatusDef) -> int:
	return _instance(state, unit, def).get("stacks", 0)


## The instance of `def` held by `unit`, or an empty dictionary.
static func _instance(state: CombatState, unit: Dictionary, def: StatusDef) -> Dictionary:
	var list: Array[Dictionary] = list_of(state, unit, def)
	var i: int = _find(list, def.id)
	return {} if i < 0 else list[i]


## Index of the paralysis threshold the instance is working towards.
static func step(state: CombatState, unit: Dictionary, def: StatusDef) -> int:
	return _instance(state, unit, def).get("step", 0)


## Adds `amount` stacks (see StatusDef.stacking). Returns the result events.
static func apply(
	session: CombatSession,
	source: Dictionary,
	target: Dictionary,
	status: StringName,
	amount: int,
	ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var def: StatusDef = session.registry.get_def(status)
	if amount <= 0:
		return results
	var list: Array[Dictionary] = list_of(session.state, target, def)
	var i: int = _find(list, status)
	if i < 0:
		var fresh: Dictionary = {"status": String(status), "stacks": 0}
		if def.behavior == StatusDef.PARALYSIS:
			fresh["step"] = 0
		list.append(fresh)
		i = list.size() - 1
		if def.needs_trigger():
			_register(session, holder_ref(target, def), def)
	var instance: Dictionary = list[i]
	if def.stacking == StatusDef.STACK_ADD:
		instance["stacks"] += amount
	else:
		instance["stacks"] = maxi(instance["stacks"], amount)
	if def.max_stacks > 0:
		instance["stacks"] = mini(instance["stacks"], def.max_stacks)
	if def.behavior == StatusDef.TAUNT:
		instance["source"] = source.duplicate()
	var payload: Dictionary = {
		"target": target, "status": String(status), "stacks": instance["stacks"]
	}
	ctx.emit_event(EventTypes.STATUS_APPLIED, payload)
	results.append({"type": EventTypes.STATUS_APPLIED, "payload": payload})
	return results


## Removes `amount` stacks (all if 0). The instance goes when its stacks run out.
static func remove(
	session: CombatSession, target: Dictionary, status: StringName, amount: int, ctx: CommandContext
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var def: StatusDef = session.registry.get_def(status)
	var list: Array[Dictionary] = list_of(session.state, target, def)
	var i: int = _find(list, status)
	if i < 0:
		return results
	list[i]["stacks"] = 0 if amount == 0 else list[i]["stacks"] - amount
	if list[i]["stacks"] <= 0:
		_drop(session, list, i, target, def, ctx, results)
	return results


## Paralysis reached its threshold: reset stacks, move to the next threshold, cancel an action.
static func paralyze(session: CombatSession, target: Dictionary, status: StringName) -> void:
	var def: StatusDef = session.registry.get_def(status)
	var list: Array[Dictionary] = list_of(session.state, target, def)
	var i: int = _find(list, status)
	if i < 0 or UnitRef.is_ally(target):
		return
	var instance: Dictionary = list[i]
	if instance["stacks"] < def.thresholds[instance["step"]]:
		return
	instance["stacks"] = 0
	instance["step"] = mini(instance["step"] + 1, def.thresholds.size() - 1)
	session.state.enemies[target["enemy"]].cancel_next_action = true


## Round end, after damage over time: `round_end` statuses lose 1 stack, in unit order.
static func end_round(session: CombatSession, ctx: CommandContext) -> void:
	for entry: Dictionary in _all_lists(session.state):
		var list: Array[Dictionary] = entry["list"]
		for i: int in range(list.size() - 1, -1, -1):
			var def: StatusDef = session.registry.get_def(StringName(list[i]["status"]))
			if def.expiry != StatusDef.EXPIRY_ROUND_END:
				continue
			list[i]["stacks"] -= 1
			if list[i]["stacks"] <= 0:
				_drop(session, list, i, entry["unit"], def, ctx, [] as Array[Dictionary])


## A unit's damage dealt, in percent: its outgoing and next-attack statuses (x stacks).
static func outgoing_percent(session: CombatSession, unit: Dictionary) -> int:
	var total: int = 0
	for list: Array[Dictionary] in _lists_of(session.state, unit):
		for instance: Dictionary in list:
			var def: StatusDef = session.registry.get_def(StringName(instance["status"]))
			if (
				def.behavior == StatusDef.OUTGOING_PERCENT
				or def.behavior == StatusDef.NEXT_ATTACK_PERCENT
			):
				total += def.percent * _weight(def, instance)
	return total


## A unit's damage taken, in percent.
static func incoming_percent(session: CombatSession, unit: Dictionary) -> int:
	var total: int = 0
	for list: Array[Dictionary] in _lists_of(session.state, unit):
		for instance: Dictionary in list:
			var def: StatusDef = session.registry.get_def(StringName(instance["status"]))
			if def.behavior == StatusDef.INCOMING_PERCENT:
				total += def.percent * _weight(def, instance)
	return total


## Whom `unit` is taunted into attacking; empty if nobody (or the taunter is down).
static func taunter(session: CombatSession, unit: Dictionary) -> Dictionary:
	for list: Array[Dictionary] in _lists_of(session.state, unit):
		for instance: Dictionary in list:
			var def: StatusDef = session.registry.get_def(StringName(instance["status"]))
			if def.behavior != StatusDef.TAUNT:
				continue
			var source: Dictionary = instance["source"]
			if not source.is_empty() and not UnitRef.is_down(session.state, source):
				return source
	return {}


## After an action: its damaging effects used up the unit's next-attack statuses.
static func end_action(
	session: CombatSession, unit: Dictionary, effects: Array[EffectSpec], ctx: CommandContext
) -> void:
	for spec: EffectSpec in effects:
		if spec.op == EffectLibrary.DAMAGE:
			consume(session, unit, StatusDef.NEXT_ATTACK_PERCENT, ctx)
			return


## `behavior` fired for the unit: `uses` statuses lose a stack, consumed `power` ones go.
static func consume(
	session: CombatSession, unit: Dictionary, behavior: StringName, ctx: CommandContext
) -> void:
	for list: Array[Dictionary] in _lists_of(session.state, unit):
		for i: int in range(list.size() - 1, -1, -1):
			var def: StatusDef = session.registry.get_def(StringName(list[i]["status"]))
			if def.behavior != behavior:
				continue
			if def.stack_role == StatusDef.ROLE_USES:
				list[i]["stacks"] -= 1
				if list[i]["stacks"] <= 0:
					_drop(session, list, i, unit, def, ctx, [] as Array[Dictionary])
			elif def.expiry == StatusDef.EXPIRY_CONSUMED:
				_drop(session, list, i, unit, def, ctx, [] as Array[Dictionary])


## Triggers are not saved: drop the old ones and register one per saved instance.
static func rebuild_triggers(session: CombatSession) -> void:
	for id: int in session.status_triggers.values():
		session.pipeline.unregister(id)
	session.status_triggers.clear()
	for entry: Dictionary in _all_lists(session.state):
		for instance: Dictionary in entry["list"]:
			var def: StatusDef = session.registry.get_def(StringName(instance["status"]))
			if def.needs_trigger():
				_register(session, entry["unit"], def)


static func _register(session: CombatSession, holder: Dictionary, def: StatusDef) -> void:
	var trigger: StatusTrigger = StatusTrigger.new(session.state, holder, def)
	session.pipeline.register(trigger)
	session.status_triggers[_key(holder, def.id)] = trigger.id


static func _drop(
	session: CombatSession,
	list: Array[Dictionary],
	index: int,
	unit: Dictionary,
	def: StatusDef,
	ctx: CommandContext,
	results: Array[Dictionary]
) -> void:
	# Paralysis keeps its instance: the step must survive a reset to 0 stacks.
	if def.behavior == StatusDef.PARALYSIS:
		return
	list.remove_at(index)
	if def.needs_trigger():
		var key: String = _key(holder_ref(unit, def), def.id)
		session.pipeline.unregister(session.status_triggers[key])
		session.status_triggers.erase(key)
	var payload: Dictionary = {"target": unit, "status": String(def.id)}
	ctx.emit_event(EventTypes.STATUS_REMOVED, payload)
	results.append({"type": EventTypes.STATUS_REMOVED, "payload": payload})


## How many times the status' value counts: its stacks for `power`, else once.
static func _weight(def: StatusDef, instance: Dictionary) -> int:
	if def.stack_role == StatusDef.ROLE_POWER:
		return instance["stacks"]
	return 1 if instance["stacks"] > 0 else 0


## Damage over time per round end.
static func dot_amount(state: CombatState, unit: Dictionary, def: StatusDef) -> int:
	return def.amount * _weight(def, _instance(state, unit, def))


static func _find(list: Array[Dictionary], status: StringName) -> int:
	for i: int in list.size():
		if list[i]["status"] == String(status):
			return i
	return -1


static func _key(holder: Dictionary, status: StringName) -> String:
	if UnitRef.is_ally(holder):
		return "a%d|%s" % [holder["slot"], status]
	return "e%d.%d|%s" % [holder["enemy"], holder["part"], status]


## The lists that affect `unit`: its own, then its enemy's (for an enemy part).
static func _lists_of(state: CombatState, unit: Dictionary) -> Array[Array]:
	var out: Array[Array] = [UnitRef.unit_state(state, unit).statuses]
	if not UnitRef.is_ally(unit):
		out.append(state.enemies[unit["enemy"]].statuses)
	return out


## Every list with its anchor unit, in unit order: allies by slot, then each enemy's parts and the
## enemy itself.
static func _all_lists(state: CombatState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: AllyState in state.allies:
		out.append({"unit": UnitRef.ally(a.slot), "list": a.statuses})
	for e: EnemyState in state.enemies:
		for i: int in e.parts.size():
			out.append({"unit": UnitRef.enemy_part(e.index, i), "list": e.parts[i].statuses})
		out.append({"unit": UnitRef.enemy_part(e.index, 0), "list": e.statuses})
	return out
