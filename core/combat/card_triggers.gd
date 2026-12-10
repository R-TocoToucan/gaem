class_name CardTriggers
extends RefCounted
## The triggers of persistent cards and installed banners, keyed by card instance. They are not
## saved: load rebuilds them from the deck's exiled and banner lists.


static func register(session: CombatSession, ally: AllyState, instance: int) -> void:
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	var ids: Array[int] = []
	for spec: CardTriggerSpec in card.card_triggers:
		var trigger: CardTrigger = CardTrigger.new(
			session.state, session.registry, session.play, UnitRef.ally(ally.slot), spec
		)
		session.pipeline.register(trigger)
		ids.append(trigger.id)
	session.card_triggers[instance] = ids


static func unregister(session: CombatSession, instance: int) -> void:
	for id: int in session.card_triggers.get(instance, [] as Array[int]):
		session.pipeline.unregister(id)
	session.card_triggers.erase(instance)


static func rebuild(session: CombatSession) -> void:
	for instance: int in session.card_triggers.keys():
		unregister(session, instance)
	for ally: AllyState in session.state.allies:
		for instance: int in ally.deck.exiled:
			register(session, ally, instance)
		for entry: Dictionary in ally.deck.banners:
			register(session, ally, entry["instance"])
