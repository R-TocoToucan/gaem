class_name GaugeTrigger
extends Trigger
## One reaction of one gauge of one ally: gains from cards and damage, the effects at max, and the
## tier and decay effects at round start and end. Registered per ally and gauge, never saved.

const EVENTS: Array[StringName] = [
	EventTypes.CARD_PLAYED,
	EventTypes.DAMAGE_DEALT,
	EventTypes.GAUGE_MAXED,
	EventTypes.ROUND_STARTED,
	EventTypes.ROUND_ENDED
]

var _state: CombatState
var _registry: ContentRegistry
var _def: GaugeDef
var _out: Array[QueuedEffect] = []


func _init(
	state: CombatState,
	registry: ContentRegistry,
	owner: Dictionary,
	def: GaugeDef,
	event_type: StringName
) -> void:
	_state = state
	_registry = registry
	_def = def
	source = owner
	listens_to = event_type


func react(event: Dictionary) -> Array[QueuedEffect]:
	var ally: AllyState = UnitRef.unit_state(_state, source)
	var payload: Dictionary = event["payload"]
	_out = []
	if listens_to == EventTypes.GAUGE_MAXED:
		if payload["owner"] == source and payload["gauge"] == String(_def.id):
			_at_max()
	elif ally.hp > 0:
		match listens_to:
			EventTypes.CARD_PLAYED:
				_card_played(ally, payload)
			EventTypes.DAMAGE_DEALT:
				_damage_dealt(payload)
			EventTypes.ROUND_STARTED:
				_damage_self(
					Gauges.tier_sum(_def, _value(ally), GaugeModifier.ROUND_START_SELF_DAMAGE)
				)
			EventTypes.ROUND_ENDED:
				_round_ended(ally)
	return _out


func _card_played(ally: AllyState, payload: Dictionary) -> void:
	if payload["slot"] != ally.slot:
		return
	var card: CardDef = _registry.get_def(StringName(payload["card"]))
	for gain: GaugeGain in _def.gains:
		if gain.event == GaugeGain.CARD_PLAYED:
			var step: int = gain.table[mini(card.cost, gain.table.size() - 1)]
			_gain(step * card.gauge_gain_percent / 100)


func _damage_dealt(payload: Dictionary) -> void:
	if payload["target"] != source:
		return
	var lost: int = payload["amount"]
	var blocked: int = payload["blocked"]
	for gain: GaugeGain in _def.gains:
		var points: int = 0
		match gain.event:
			GaugeGain.DAMAGE_BLOCKED:
				points = blocked
			GaugeGain.DAMAGE_TAKEN_HP:
				points = lost
			GaugeGain.DAMAGE_TAKEN_TOTAL:
				points = lost + blocked
				# Damage the owner dealt to itself (recoil) counts only partly.
				if payload["source"] == source or payload.get("recoil", false):
					points = points * gain.recoil_percent / 100
		_gain(points / gain.per * gain.amount)


func _at_max() -> void:
	for spec: EffectSpec in _def.on_max:
		# No attacker: the listed damage is not scaled by the owner's outgoing percentages.
		_queue(spec, {}, EffectTargets.resolve(_state, spec.target, source, {}))
	_queue(Gauges.spec(EffectLibrary.GAUGE_RESET, 0, _def.id), {}, [source] as Array[Dictionary])


func _round_ended(ally: AllyState) -> void:
	var party: int = Gauges.tier_sum(_def, _value(ally), GaugeModifier.ROUND_END_PARTY_DAMAGE)
	if party > 0:
		_queue(
			Gauges.spec(EffectLibrary.DAMAGE, party),
			{},
			EffectTargets.resolve(_state, EffectTargets.ALL_ALLIES, source, {})
		)
	var decay: int = _def.round_end_decay
	if _def.low_use_decay > 0 and ally.cards_played_round <= _def.low_use_max_cards:
		decay += _def.low_use_decay
	if decay > 0:
		_queue(
			Gauges.spec(EffectLibrary.GAUGE_REDUCE, decay, _def.id),
			{},
			[source] as Array[Dictionary]
		)


func _gain(amount: int) -> void:
	if amount > 0:
		_queue(
			Gauges.spec(EffectLibrary.GAUGE_ADD, amount, _def.id), {}, [source] as Array[Dictionary]
		)


func _damage_self(amount: int) -> void:
	if amount > 0:
		_queue(Gauges.spec(EffectLibrary.DAMAGE, amount), {}, [source] as Array[Dictionary])


func _queue(spec: EffectSpec, from: Dictionary, targets: Array[Dictionary]) -> void:
	_out.append(QueuedEffect.new(spec, from, targets))


func _value(ally: AllyState) -> int:
	return ally.gauges[String(_def.id)]
