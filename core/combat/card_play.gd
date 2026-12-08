class_name CardPlay
extends RefCounted
## card.play: every check first, then pay, discard, and run the card's effects through the pipeline.


## Reject reason, or empty if the play is legal.
static func check(session: CombatSession, cmd: GameCommand) -> StringName:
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
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	if ally.energy < card.cost:
		return EventTypes.REASON_NOT_ENOUGH_ENERGY
	if not is_valid_target(state, card.target_kind, cmd.payload.get("target")):
		return EventTypes.REASON_BAD_TARGET
	return &""


## Call only after check() returned empty.
static func execute(session: CombatSession, cmd: GameCommand, ctx: CommandContext) -> void:
	var state: CombatState = session.state
	var ally: AllyState = UnitRef.unit_state(state, state.current)
	var instance: int = cmd.payload["instance"]
	var target: Dictionary = cmd.payload.get("target", {})
	var card: CardDef = session.registry.get_def(ally.deck.cards[instance])
	ally.energy -= card.cost
	DeckCycle.discard(ally.deck, instance)
	ally.cards_played_round += 1
	session.consumed = 0
	# Announced so gauges can react before the card's own effects.
	session.pipeline.announce(
		session,
		EventTypes.CARD_PLAYED,
		{"slot": ally.slot, "instance": instance, "card": String(card.id), "target": target},
		ctx
	)
	var source: Dictionary = UnitRef.ally(ally.slot)
	var queue: Array[QueuedEffect] = []
	for spec: EffectSpec in card.effects:
		queue.append(
			QueuedEffect.new(
				spec, source, EffectTargets.resolve(state, spec.target, source, target)
			)
		)
	session.pipeline.run(session, queue, ctx)
	Statuses.end_action(session, source, card.effects, ctx)
	TurnOrder.check_end(state, ctx)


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
