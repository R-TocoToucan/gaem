class_name CombatBeats
extends RefCounted
## Maps a core event to its playback beat (combat-presentation, section 2). A beat is plain data:
## {anchor, floats: [{text, color}], flash, hitstop}. Events with no beat give {}.

const ANCHOR_UNIT: String = "unit"
const ANCHOR_FIELD: String = "field"
const ANCHOR_CENTER: String = "center"

const BEAT_TYPES: Array[StringName] = [
	EventTypes.DAMAGE_DEALT,
	EventTypes.SHIELD_GAINED,
	EventTypes.HEALED,
	EventTypes.STATUS_APPLIED,
	EventTypes.STATUS_REMOVED,
	EventTypes.PART_BROKEN,
	EventTypes.PART_RECOVERED,
	EventTypes.UNIT_DOWN,
	EventTypes.LAST_STAND_USED,
	EventTypes.ENEMY_SUMMONED,
	EventTypes.ENEMY_ACTION_CANCELED,
	EventTypes.GAUGE_TIER_CROSSED,
	EventTypes.GAUGE_MAXED,
]


## True for events the playback queue keeps: the beats, and stagger (it moves a shown number).
static func is_queued(type: StringName) -> bool:
	return BEAT_TYPES.has(type) or type == EventTypes.PART_STAGGERED


static func beat(
	session: CombatSession, config: PresentationConfig, event: GameEvent
) -> Dictionary:
	var p: Dictionary = event.payload
	match event.type:
		EventTypes.DAMAGE_DEALT:
			return _damage(session, config, p)
		EventTypes.SHIELD_GAINED:
			return _unit(p["target"], _text("UI_FLOAT_SHIELD", p, config.shield_color))
		EventTypes.HEALED:
			return _unit(p["target"], _text("UI_FLOAT_HEAL", p, config.heal_color))
		EventTypes.STATUS_APPLIED, EventTypes.STATUS_REMOVED:
			return _status(session, config, event)
		EventTypes.UNIT_DOWN:
			# One callout per enemy, not one per part.
			if not UnitRef.is_ally(p["unit"]) and p["unit"]["part"] != 0:
				return {}
			return _unit(p["unit"], _callout(config, "UI_COMBAT_DOWN"))
		EventTypes.PART_BROKEN:
			return _unit(p["target"], _callout(config, "UI_CALLOUT_PART_BROKEN"))
		EventTypes.PART_RECOVERED:
			return _unit(p["target"], _callout(config, "UI_CALLOUT_PART_RECOVERED"))
		EventTypes.LAST_STAND_USED:
			return _unit(UnitRef.ally(p["slot"]), _callout(config, "UI_CALLOUT_LAST_STAND"))
		EventTypes.ENEMY_ACTION_CANCELED:
			return _unit(p["unit"], _callout(config, "UI_CALLOUT_ACTION_CANCELED"))
		EventTypes.ENEMY_SUMMONED:
			return _make(ANCHOR_CENTER, {}, [_callout(config, "UI_CALLOUT_ENEMY_SUMMONED")])
		EventTypes.GAUGE_TIER_CROSSED, EventTypes.GAUGE_MAXED:
			return _gauge(session, config, event)
	return {}


static func _damage(
	session: CombatSession, config: PresentationConfig, p: Dictionary
) -> Dictionary:
	var floats: Array[Dictionary] = []
	if p["amount"] > 0 or p["blocked"] == 0:
		floats.append(_text("UI_FLOAT_DAMAGE", p, config.damage_color))
	if p["blocked"] > 0:
		floats.append(_text("UI_FLOAT_BLOCKED", {"amount": p["blocked"]}, config.blocked_color))
	var out: Dictionary = _make(ANCHOR_UNIT, p["target"], floats)
	out["flash"] = p["amount"] > 0
	var max_hp: int = UnitRef.hp_holder(session.state, p["target"]).max_hp
	out["hitstop"] = p["amount"] * 100 >= config.hitstop_min_percent * max_hp
	return out


static func _status(
	session: CombatSession, config: PresentationConfig, event: GameEvent
) -> Dictionary:
	var name: String = Loc.text(
		session.registry.get_def(StringName(event.payload["status"])).name_key()
	)
	var key: String = (
		"UI_STATUS_APPLIED" if event.type == EventTypes.STATUS_APPLIED else "UI_STATUS_REMOVED"
	)
	return _unit(event.payload["target"], _text(key, {"name": name}, config.status_color))


static func _gauge(
	session: CombatSession, config: PresentationConfig, event: GameEvent
) -> Dictionary:
	var p: Dictionary = event.payload
	var args: Dictionary = {
		"name": Loc.text(session.registry.get_def(StringName(p["gauge"])).name_key()),
		"tier": p.get("tier", 0),
	}
	var key: String = (
		"UI_CALLOUT_TIER_CROSSED"
		if event.type == EventTypes.GAUGE_TIER_CROSSED
		else "UI_CALLOUT_GAUGE_MAXED"
	)
	var text: Dictionary = _text(key, args, config.callout_color)
	if p["owner"].is_empty():
		return _make(ANCHOR_FIELD, {}, [text])
	return _unit(p["owner"], text)


static func _unit(ref: Dictionary, text: Dictionary) -> Dictionary:
	return _make(ANCHOR_UNIT, ref, [text])


static func _make(anchor: String, unit: Dictionary, floats: Array[Dictionary]) -> Dictionary:
	return {"anchor": anchor, "unit": unit, "floats": floats, "flash": false, "hitstop": false}


static func _text(key: String, args: Dictionary, color: Color) -> Dictionary:
	return {"text": Loc.text(key, args), "color": color}


static func _callout(config: PresentationConfig, key: String) -> Dictionary:
	return _text(key, {}, config.callout_color)
