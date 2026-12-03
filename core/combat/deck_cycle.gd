class_name DeckCycle
extends RefCounted
## Draw, refill, and discard for one DeckState. Randomness comes only from the stream passed in.


## Draws `count` cards one at a time. A full hand skips that draw (event); an empty draw pile
## refills from the discard pile first (event); with both empty, stops.
static func draw(
	deck: DeckState, count: int, hand_limit: int, stream: RngStream, ctx: CommandContext, slot: int
) -> void:
	for i: int in count:
		if deck.hand.size() >= hand_limit:
			ctx.emit_event(EventTypes.CARD_DRAW_SKIPPED, {"slot": slot, "reason": "hand_full"})
			continue
		if deck.draw_pile.is_empty():
			if deck.discard.is_empty():
				return
			refill(deck, stream)
			ctx.emit_event(EventTypes.DECK_REFILLED, {"slot": slot})
		var instance: int = deck.draw_pile.pop_back()
		deck.hand.append(instance)
		ctx.emit_event(
			EventTypes.CARD_DRAWN,
			{"slot": slot, "instance": instance, "card": String(deck.cards[instance])}
		)


## Discard pile goes into the draw pile and the draw pile is shuffled.
static func refill(deck: DeckState, stream: RngStream) -> void:
	deck.draw_pile.append_array(deck.discard)
	deck.discard.clear()
	stream.shuffle(deck.draw_pile)


## Hand to discard.
static func discard(deck: DeckState, instance: int) -> void:
	var at: int = deck.hand.find(instance)
	assert(at >= 0, "discard: instance %d is not in hand" % instance)
	deck.hand.remove_at(at)
	deck.discard.append(instance)
