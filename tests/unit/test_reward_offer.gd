extends GutTest

const KNIGHT: StringName = &"character.fx_knight"

var _registry: ContentRegistry


func before_all() -> void:
	_registry = CombatFixture.registry()


func _knight() -> CharacterDef:
	return _registry.get_def(KNIGHT)


func _offer(run_seed: int, deck: Array[StringName], count: int = 3) -> Array[StringName]:
	var stream: RngStream = RngService.new(run_seed).stream(RngStreams.REWARD)
	return RewardOffer.make(_registry, _knight(), deck, stream, count)


func test_same_seed_and_deck_give_the_same_offers() -> void:
	var deck: Array[StringName] = _knight().starter_deck
	assert_eq(_offer(7, deck), _offer(7, deck))
	var differs: bool = false
	for run_seed: int in range(8, 40):
		differs = differs or _offer(run_seed, deck, 2) != _offer(7, deck, 2)
	assert_true(differs, "the seed picks the offers")


func test_offers_are_distinct_and_skip_deck_cards() -> void:
	var deck: Array[StringName] = _knight().starter_deck
	for run_seed: int in 20:
		var offers: Array[StringName] = _offer(run_seed, deck, 3)
		assert_eq(offers.size(), 3)
		for card: StringName in offers:
			assert_false(deck.has(card), "%s is already in the deck" % card)
			assert_eq(offers.count(card), 1, "%s is offered twice" % card)


func test_a_short_pool_returns_fewer_cards() -> void:
	var deck: Array[StringName] = _knight().starter_deck
	assert_eq(_offer(1, deck, 10).size(), 3, "bash, slam, smite remain")
	var near_full: Array[StringName] = deck.duplicate()
	near_full[0] = &"card.fx_knight_bash"
	near_full[1] = &"card.fx_knight_slam"
	assert_eq(_offer(1, near_full, 3), [&"card.fx_knight_smite"] as Array[StringName])


func test_party_offers_follow_slot_order_and_the_reward_stream() -> void:
	var a: CombatSession = CombatFixture.session(_registry)
	var b: CombatSession = CombatFixture.session(_registry)
	var first: Array[Dictionary] = RewardOffer.for_party(a)
	assert_eq(first, RewardOffer.for_party(b))
	assert_eq(first.size(), 3)
	assert_eq(first[0]["slot"], 0)
	assert_eq(first[0]["character"], KNIGHT)
	assert_eq(first[0]["offers"].size(), a.rules.reward_offer_count)


func test_swap_replaces_one_card_and_keeps_the_size() -> void:
	var deck: Array[StringName] = _knight().starter_deck
	var out: Array[StringName] = RewardOffer.swap(deck, 2, &"card.fx_knight_bash")
	assert_eq(out.size(), deck.size())
	assert_eq(out[2], &"card.fx_knight_bash")
	assert_ne(deck[2], &"card.fx_knight_bash", "the input deck is untouched")


func test_a_banner_already_in_the_deck_cannot_be_added_again() -> void:
	var banner: CardDef = CardDef.new()
	banner.id = &"card.fx_knight_standard"
	banner.owner = KNIGHT
	banner.banner = true
	_registry.add(banner)
	var deck: Array[StringName] = _knight().starter_deck.duplicate()
	assert_true(RewardOffer.can_swap(_registry, deck, 0, banner.id))
	deck[1] = banner.id
	assert_false(RewardOffer.can_swap(_registry, deck, 0, banner.id))
	assert_true(RewardOffer.can_swap(_registry, deck, 1, banner.id), "replacing it is fine")
	assert_false(RewardOffer.can_swap(_registry, deck, 9, &"card.fx_knight_bash"))
