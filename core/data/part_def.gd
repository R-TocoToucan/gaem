class_name PartDef
extends ContentDef
## One part of an enemy. Stored as a sub-resource inside the enemy's .tres.
## Damage to a part lowers the enemy's shared HP and this part's stagger (part-system).

@export var max_stagger: int = 0
@export var speed_min: int = 0
@export var speed_max: int = 0
## Used in order, one per round, looping.
@export var actions: Array[EnemyActionSpec] = []
## What happens when stagger reaches 0, applied in order.
@export var breaks: Array[BreakSpec] = []
## Cycle used after a permanent break; empty keeps the normal cycle.
@export var broken_actions: Array[EnemyActionSpec] = []
## Rounds until stagger refills after a break; 0 = never.
@export var recover_after_rounds: int = 0
@export var actions_per_round: int = 1
## First round of enrage; 0 = never. Outgoing damage grows by the step each round.
@export var enrage_from_round: int = 0
@export var enrage_step_percent: int = 0


func type_prefix() -> StringName:
	return &"part"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if max_stagger <= 0:
		problems.append("max_stagger must be > 0 (is %d)" % max_stagger)
	if recover_after_rounds < 0 or enrage_from_round < 0 or enrage_step_percent < 0:
		problems.append(
			"recover_after_rounds, enrage_from_round and enrage_step_percent must be >= 0"
		)
	if actions_per_round < 1:
		problems.append("actions_per_round must be >= 1 (is %d)" % actions_per_round)
	if speed_min > speed_max:
		problems.append("speed_min (%d) must be <= speed_max (%d)" % [speed_min, speed_max])
	if actions.is_empty():
		problems.append("actions must not be empty")
	for i: int in actions.size():
		if actions[i] == null:
			problems.append("actions[%d] is empty" % i)
			continue
		for problem: String in actions[i].validate():
			problems.append("actions[%d]: %s" % [i, problem])
	for i: int in breaks.size():
		if breaks[i] == null:
			problems.append("breaks[%d] is empty" % i)
			continue
		for problem: String in breaks[i].validate():
			problems.append("breaks[%d]: %s" % [i, problem])
	for i: int in broken_actions.size():
		if broken_actions[i] == null:
			problems.append("broken_actions[%d] is empty" % i)
			continue
		for problem: String in broken_actions[i].validate():
			problems.append("broken_actions[%d]: %s" % [i, problem])
	return problems
