class_name Banners
extends RefCounted
## Banners (card-keywords section 4): an installed banner stays in hand, reserves energy each
## round, and can be activated from the next round on. Installed banners live in DeckState.banners
## as {instance, round} (the round it was installed in).


static func count(ally: AllyState) -> int:
	return ally.deck.banners.size()


## Energy the ally's installed banners hold back at round start.
static func reserved(session: CombatSession, ally: AllyState) -> int:
	return count(ally) * session.rules.banner_energy_reserve


## Sum of the `kind` modifiers of every installed banner in the party (banners help all allies).
static func flat(session: CombatSession, kind: StringName) -> int:
	var sum: int = 0
	for ally: AllyState in session.state.allies:
		for entry: Dictionary in ally.deck.banners:
			var card: CardDef = session.registry.get_def(ally.deck.cards[entry["instance"]])
			for modifier: BannerModifier in card.banner_modifiers:
				if modifier.kind == kind:
					sum += modifier.value
	return sum


static func installed_round(ally: AllyState, instance: int) -> int:
	for entry: Dictionary in ally.deck.banners:
		if entry["instance"] == instance:
			return entry["round"]
	return -1


static func install(
	session: CombatSession, ally: AllyState, instance: int, ctx: CommandContext
) -> void:
	ally.deck.banners.append({"instance": instance, "round": session.state.round})
	CardTriggers.register(session, ally, instance)
	ctx.emit_event(EventTypes.BANNER_INSTALLED, {"slot": ally.slot, "instance": instance})


## Reject reason, or empty if banner.activate is legal.
static func check_activate(session: CombatSession, cmd: GameCommand) -> StringName:
	var reason: StringName = CardPlay.hand_problem(session, cmd)
	if reason != &"":
		return reason
	var ally: AllyState = UnitRef.unit_state(session.state, session.state.current)
	var instance: int = cmd.payload["instance"]
	var round: int = installed_round(ally, instance)
	if round < 0:
		return EventTypes.REASON_NOT_INSTALLED
	if round == session.state.round:
		return EventTypes.REASON_INSTALLED_THIS_ROUND
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	return CardPlay.play_problem(session, ally, card, card.active_cost, cmd)


## Call only after check_activate() returned empty. Pays, discards the banner, runs its effects.
static func activate(session: CombatSession, cmd: GameCommand, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var ally: AllyState = UnitRef.unit_state(state, state.current)
	var instance: int = cmd.payload["instance"]
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	var source: Dictionary = UnitRef.ally(ally.slot)
	ally.energy -= card.active_cost
	for i: int in ally.deck.banners.size():
		if ally.deck.banners[i]["instance"] == instance:
			ally.deck.banners.remove_at(i)
			break
	CardTriggers.unregister(session, instance)
	DeckCycle.discard(ally.deck, instance)
	session.consumed = 0
	session.play.begin(source, cmd.payload.get("target", {}))
	ctx.emit_event(EventTypes.BANNER_ACTIVATED, {"slot": ally.slot, "instance": instance})
	CardPlay.run_effects(session, card.active_effects, source, ctx)
	session.play.clear()
	TurnOrder.check_end(state, ctx)
