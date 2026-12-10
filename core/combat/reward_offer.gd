class_name RewardOffer
extends RefCounted
## Post-combat card rewards (stand-in until M2): which cards a character is offered, and the deck
## after a swap. Pure data in, data out; the screen only displays and collects the choice.


## `count` distinct cards from the character's reward pool that `deck` does not hold, in a
## stream-shuffled order. Fewer if the pool runs out.
static func make(
	registry: ContentRegistry,
	character_def: CharacterDef,
	deck: Array[StringName],
	rng_stream: RngStream,
	count: int
) -> Array[StringName]:
	var candidates: Array[StringName] = []
	for card: StringName in character_def.reward_pool:
		if not deck.has(card) and not candidates.has(card):
			candidates.append(card)
	rng_stream.shuffle(candidates)
	return candidates.slice(0, count)


## One entry per ally in slot order: {slot, character, deck, offers}. Down allies are included.
## Uses the session's REWARD stream, so the same seed and decks give the same offers.
static func for_party(session: CombatSession) -> Array[Dictionary]:
	var stream: RngStream = session.rng.stream(RngStreams.REWARD)
	var out: Array[Dictionary] = []
	for ally: AllyState in session.state.allies:
		var deck: Array[StringName] = []
		deck.assign(ally.deck.cards.values())
		var def: CharacterDef = session.registry.get_def(ally.character)
		var offers: Array[StringName] = make(
			session.registry, def, deck, stream, session.rules.reward_offer_count
		)
		out.append({"slot": ally.slot, "character": ally.character, "deck": deck, "offers": offers})
	return out


## Whether `card` may take the place of `deck[replace_index]`: a banner card is refused when the
## rest of the deck already holds that banner.
static func can_swap(
	registry: ContentRegistry, deck: Array[StringName], replace_index: int, card: StringName
) -> bool:
	if replace_index < 0 or replace_index >= deck.size():
		return false
	if not (registry.get_def(card) as CardDef).banner:
		return true
	for i: int in deck.size():
		if i != replace_index and deck[i] == card:
			return false
	return true


## The deck with `deck[replace_index]` replaced by `card`; the input is not changed.
static func swap(
	deck: Array[StringName], replace_index: int, card: StringName
) -> Array[StringName]:
	var out: Array[StringName] = deck.duplicate()
	out[replace_index] = card
	return out
