class_name CardPlay
extends RefCounted
## card.play: every check first, then pay, discard, and run the card's effects through the pipeline.


## Reject reason, or empty if the play is legal.
static func check(session: CombatSession, cmd: GameCommand) -> StringName:
	var reason: StringName = hand_problem(session, cmd)
	if reason != &"":
		return reason
	var ally: AllyState = UnitRef.unit_state(session.state, session.state.current)
	var instance: int = cmd.payload["instance"]
	if Banners.installed_round(ally, instance) >= 0:
		return EventTypes.REASON_ALREADY_INSTALLED
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	return play_problem(session, ally, card, card.cost, cmd)


## The checks card.play and banner.activate share: combat running, the ally's turn, card in hand.
static func hand_problem(session: CombatSession, cmd: GameCommand) -> StringName:
	var state: CombatState = session.state
	if state.phase == CombatState.PHASE_WON or state.phase == CombatState.PHASE_LOST:
		return EventTypes.REASON_COMBAT_OVER
	var unit: Dictionary = state.current
	if unit.is_empty() or not UnitRef.is_ally(unit) or unit["slot"] != cmd.slot:
		return EventTypes.REASON_NOT_YOUR_TURN
	var ally: AllyState = UnitRef.unit_state(state, unit)
	var instance: Variant = cmd.payload.get("instance")
	if typeof(instance) != TYPE_INT or not ally.deck.hand.has(instance):
		return EventTypes.REASON_NOT_IN_HAND
	return &""


## Energy, target, and requirement checks for paying `cost` to use `card`.
static func play_problem(
	session: CombatSession, ally: AllyState, card: CardDef, cost: int, cmd: GameCommand
) -> StringName:
	if ally.energy < cost:
		return EventTypes.REASON_NOT_ENOUGH_ENERGY
	var target: Variant = cmd.payload.get("target")
	if not is_valid_target(session.state, card.target_kind, target):
		return EventTypes.REASON_BAD_TARGET
	if card.requires != null:
		session.play.begin(UnitRef.ally(ally.slot), target if target != null else {})
		var met: bool = EffectConditions.holds(
			session.state, session.registry, session.play, card.requires, session.play.source
		)
		session.play.clear()
		if not met:
			return EventTypes.REASON_REQUIREMENT_NOT_MET
	return &""


## Call only after check() returned empty.
static func execute(session: CombatSession, cmd: GameCommand, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var ally: AllyState = UnitRef.unit_state(state, state.current)
	var instance: int = cmd.payload["instance"]
	var target: Dictionary = cmd.payload.get("target", {})
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	var source: Dictionary = UnitRef.ally(ally.slot)
	ally.energy -= card.cost
	if card.persistent:
		ally.deck.hand.erase(instance)
		ally.deck.exiled.append(instance)
		ctx.emit_event(EventTypes.CARD_EXILED, {"slot": ally.slot, "instance": instance})
	elif not card.banner:
		DeckCycle.discard(ally.deck, instance)
	ally.cards_played_round += 1
	session.consumed = 0
	session.play.begin(source, target)
	# Announced so gauges can react before the card's own effects.
	session.pipeline.announce(
		session,
		EventTypes.CARD_PLAYED,
		{"slot": ally.slot, "instance": instance, "card": String(card.id), "target": target},
		ctx
	)
	run_effects(session, card.effects, source, ctx)
	session.play.clear()
	# After the effects, so the card's own triggers never react to its own play.
	if card.persistent:
		CardTriggers.register(session, ally, instance)
	elif card.banner:
		Banners.install(session, ally, instance, ctx)
	TurnOrder.check_end(state, ctx)


## Runs `effects` for the ally in session.play (the chosen target, chain hits, and so on).
static func run_effects(
	session: CombatSession, effects: Array[EffectSpec], source: Dictionary, ctx: CommandContext
) -> void:
	ChainHits.roll(session, effects)
	var queue: Array[QueuedEffect] = []
	for spec: EffectSpec in effects:
		queue.append(
			QueuedEffect.new(
				spec,
				source,
				EffectTargets.resolve(session.state, spec.target, source, session.play.chosen)
			)
		)
	session.pipeline.run(session, queue, ctx)
	Statuses.end_action(session, source, effects, ctx)


## True if `target` is a legal choice for a card of `kind` (alive, in range, right side).
static func is_valid_target(state: CombatState, kind: StringName, target: Variant) -> bool:
	if typeof(target) != TYPE_DICTIONARY:
		return kind == EffectTargets.KIND_NONE and target == null
	var ref: Dictionary = target
	if kind == EffectTargets.KIND_NONE:
		return ref.is_empty()
	if kind == EffectTargets.KIND_ALLY:
		if ref.get("side") != UnitRef.ALLY or typeof(ref.get("slot")) != TYPE_INT:
			return false
		for a: AllyState in state.allies:
			if a.slot == ref["slot"]:
				return a.hp > 0
		return false
	if ref.get("side") != UnitRef.ENEMY:
		return false
	var e: Variant = ref.get("enemy")
	var p: Variant = ref.get("part")
	if typeof(e) != TYPE_INT or typeof(p) != TYPE_INT:
		return false
	if e < 0 or e >= state.enemies.size() or p < 0 or p >= state.enemies[e].parts.size():
		return false
	return state.enemies[e].hp > 0
