extends GutTest


func _deck(draw: Array[int], hand: Array[int], discard: Array[int]) -> DeckState:
	var d: DeckState = DeckState.new()
	d.draw_pile.assign(draw)
	d.hand.assign(hand)
	d.discard.assign(discard)
	for instance: int in draw + hand + discard:
		d.cards[instance] = StringName("card.c%d" % instance)
	return d


func _types(ctx: CommandContext) -> Array[StringName]:
	var out: Array[StringName] = []
	for e: Dictionary in ctx.pending_events():
		out.append(e["type"])
	return out


func test_draw_takes_from_the_top_and_reports_each_card() -> void:
	var d: DeckState = _deck([1, 2, 3], [], [])
	var ctx: CommandContext = CommandContext.new(0)
	DeckCycle.draw(d, 2, 7, RngService.new(1).stream(RngStreams.SHUFFLE), ctx, 4)
	assert_eq(d.hand, [3, 2])
	assert_eq(d.draw_pile, [1])
	var first: Dictionary = ctx.pending_events()[0]
	assert_eq(first["type"], EventTypes.CARD_DRAWN)
	assert_eq(first["payload"], {"slot": 4, "instance": 3, "card": "card.c3"})


func test_drawing_past_the_pile_refills_once_with_an_event() -> void:
	var d: DeckState = _deck([1], [], [2, 3, 4])
	var ctx: CommandContext = CommandContext.new(0)
	DeckCycle.draw(d, 3, 7, RngService.new(1).stream(RngStreams.SHUFFLE), ctx, 0)
	assert_eq(d.hand.size(), 3)
	assert_eq(d.hand[0], 1)
	assert_eq(d.discard, [])
	assert_eq(d.draw_pile.size(), 1)
	var refills: int = _types(ctx).count(EventTypes.DECK_REFILLED)
	assert_eq(refills, 1)
	assert_eq(_types(ctx), [&"card.drawn", &"deck.refilled", &"card.drawn", &"card.drawn"])


func test_draw_stops_when_both_piles_are_empty() -> void:
	var d: DeckState = _deck([1], [], [])
	var ctx: CommandContext = CommandContext.new(0)
	DeckCycle.draw(d, 3, 7, RngService.new(1).stream(RngStreams.SHUFFLE), ctx, 0)
	assert_eq(d.hand, [1])
	assert_eq(_types(ctx), [&"card.drawn"])


func test_draw_at_hand_limit_is_skipped_with_an_event() -> void:
	var d: DeckState = _deck([9, 8], [1, 2], [])
	var ctx: CommandContext = CommandContext.new(0)
	DeckCycle.draw(d, 2, 3, RngService.new(1).stream(RngStreams.SHUFFLE), ctx, 2)
	assert_eq(d.hand.size(), 3)
	assert_eq(d.draw_pile, [9])
	var skipped: Dictionary = ctx.pending_events()[1]
	assert_eq(skipped["type"], EventTypes.CARD_DRAW_SKIPPED)
	assert_eq(skipped["payload"], {"slot": 2, "reason": "hand_full"})


func test_discard_moves_hand_to_discard() -> void:
	var d: DeckState = _deck([], [1, 2], [])
	DeckCycle.discard(d, 1)
	assert_eq(d.hand, [2])
	assert_eq(d.discard, [1])


func test_refill_is_deterministic_for_a_seed() -> void:
	var a: DeckState = _deck([], [], [1, 2, 3, 4, 5, 6])
	var b: DeckState = _deck([], [], [1, 2, 3, 4, 5, 6])
	DeckCycle.refill(a, RngService.new(5).stream(RngStreams.SHUFFLE))
	DeckCycle.refill(b, RngService.new(5).stream(RngStreams.SHUFFLE))
	assert_eq(a.draw_pile, b.draw_pile)
	assert_eq(a.draw_pile.size(), 6)
