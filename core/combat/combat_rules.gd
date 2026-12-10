class_name CombatRules
extends ContentDef
## Tunable combat numbers (one file: data/rules/combat.tres). Values are design placeholders.

@export var deck_size: int = 0
@export var start_hand: int = 0
@export var hand_limit: int = 0
@export var draw_per_round: int = 0
@export var energy_per_round: int = 0
## Percent of a chain hit's damage when the part was already hit by the same card.
@export var chain_repeat_percent: int = 0
## Energy each installed banner holds back at every round start.
@export var banner_energy_reserve: int = 0
## Cards each character is offered after a won combat.
@export var reward_offer_count: int = 0


func type_prefix() -> StringName:
	return &"rules"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if deck_size <= 0:
		problems.append("deck_size must be > 0 (is %d)" % deck_size)
	if start_hand < 0:
		problems.append("start_hand must be >= 0 (is %d)" % start_hand)
	if hand_limit < 1:
		problems.append("hand_limit must be >= 1 (is %d)" % hand_limit)
	if start_hand > hand_limit:
		problems.append("start_hand (%d) must be <= hand_limit (%d)" % [start_hand, hand_limit])
	if draw_per_round < 0:
		problems.append("draw_per_round must be >= 0 (is %d)" % draw_per_round)
	if energy_per_round < 0:
		problems.append("energy_per_round must be >= 0 (is %d)" % energy_per_round)
	if chain_repeat_percent < 0:
		problems.append("chain_repeat_percent must be >= 0 (is %d)" % chain_repeat_percent)
	if banner_energy_reserve < 0:
		problems.append("banner_energy_reserve must be >= 0 (is %d)" % banner_energy_reserve)
	if reward_offer_count < 0:
		problems.append("reward_offer_count must be >= 0 (is %d)" % reward_offer_count)
	return problems
