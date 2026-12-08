class_name StatusDef
extends ContentDef
## A status (status-system). Every number is a placeholder until the design settles; all are ints.

const DAMAGE_OVER_TIME: StringName = &"damage_over_time"
const OUTGOING_PERCENT: StringName = &"outgoing_percent"
const INCOMING_PERCENT: StringName = &"incoming_percent"
const NEXT_ATTACK_PERCENT: StringName = &"next_attack_percent"
const TAUNT: StringName = &"taunt"
const PARALYSIS: StringName = &"paralysis"
const BEHAVIORS: Array[StringName] = [
	DAMAGE_OVER_TIME, OUTGOING_PERCENT, INCOMING_PERCENT, NEXT_ATTACK_PERCENT, TAUNT, PARALYSIS
]

## `unit` = the ally or part it was applied to; `enemy` = the whole enemy (not reset per part).
const HOLDER_UNIT: StringName = &"unit"
const HOLDER_ENEMY: StringName = &"enemy"

## `add`: stacks add up to max_stacks. `refresh`: keep the larger value.
const STACK_ADD: StringName = &"add"
const STACK_REFRESH: StringName = &"refresh"

## `round_end`: lose 1 stack per round end. `consumed`: removed when its behavior fires.
## `combat`: until combat end.
const EXPIRY_ROUND_END: StringName = &"round_end"
const EXPIRY_CONSUMED: StringName = &"consumed"
const EXPIRY_COMBAT: StringName = &"combat"

## How stacks count. `power`: effect = value x stacks, falling per `expiry`. `rounds`: effect = value
## (flat), lose 1 stack at each holder round end. `uses`: effect = value (flat), lose 1 stack each
## time the behavior fires. Rounds and uses need the matching expiry (round_end / consumed).
const ROLE_POWER: StringName = &"power"
const ROLE_ROUNDS: StringName = &"rounds"
const ROLE_USES: StringName = &"uses"

@export var behavior: StringName = &""
@export var stack_role: StringName = ROLE_POWER
@export var holder: StringName = HOLDER_UNIT
@export var stacking: StringName = STACK_ADD
## 0 = no cap.
@export var max_stacks: int = 0
@export var expiry: StringName = EXPIRY_COMBAT
## Signed; used by the percent behaviors.
@export var percent: int = 0
## Damage per stack for damage_over_time.
@export var amount: int = 0
## Stack counts that trigger paralysis, in order.
@export var thresholds: Array[int] = []


func type_prefix() -> StringName:
	return &"status"


## Behaviors that react to events through a trigger; the rest are read by the damage hooks.
func needs_trigger() -> bool:
	return behavior == DAMAGE_OVER_TIME or behavior == PARALYSIS


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if not BEHAVIORS.has(behavior):
		problems.append("behavior '%s' is unknown" % behavior)
	if holder != HOLDER_UNIT and holder != HOLDER_ENEMY:
		problems.append("holder '%s' must be unit or enemy" % holder)
	if stacking != STACK_ADD and stacking != STACK_REFRESH:
		problems.append("stacking '%s' must be add or refresh" % stacking)
	if expiry != EXPIRY_ROUND_END and expiry != EXPIRY_CONSUMED and expiry != EXPIRY_COMBAT:
		problems.append("expiry '%s' must be round_end, consumed, or combat" % expiry)
	if stack_role == ROLE_ROUNDS and expiry != EXPIRY_ROUND_END:
		problems.append("stack_role rounds needs expiry round_end")
	elif stack_role == ROLE_USES and expiry != EXPIRY_CONSUMED:
		problems.append("stack_role uses needs expiry consumed")
	elif stack_role != ROLE_POWER and stack_role != ROLE_ROUNDS and stack_role != ROLE_USES:
		problems.append("stack_role '%s' must be power, rounds, or uses" % stack_role)
	if stack_role == ROLE_USES and behavior != NEXT_ATTACK_PERCENT and behavior != TAUNT:
		problems.append("stack_role uses is only for next_attack_percent and taunt")
	if behavior == PARALYSIS and stack_role != ROLE_POWER:
		problems.append("paralysis must have stack_role power")
	if max_stacks < 0:
		problems.append("max_stacks must be >= 0 (is %d)" % max_stacks)
	if behavior == DAMAGE_OVER_TIME and amount <= 0:
		problems.append("damage_over_time needs amount > 0 (is %d)" % amount)
	var percent_behaviors: Array[StringName] = [
		OUTGOING_PERCENT, INCOMING_PERCENT, NEXT_ATTACK_PERCENT
	]
	if percent_behaviors.has(behavior) and percent == 0:
		problems.append("%s needs a non-zero percent" % behavior)
	if behavior == PARALYSIS:
		if holder != HOLDER_ENEMY:
			problems.append("paralysis must have holder enemy")
		if thresholds.is_empty():
			problems.append("paralysis needs thresholds")
		for i: int in thresholds.size():
			if thresholds[i] <= 0 or (i > 0 and thresholds[i] <= thresholds[i - 1]):
				problems.append("thresholds must be positive and strictly increasing")
				break
	return problems
