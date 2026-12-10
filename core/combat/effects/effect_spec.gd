class_name EffectSpec
extends Resource
## One effect of a card, stored as a sub-resource inside the card's .tres. Integers only.

const SCALE_GAUGE_VALUE: StringName = &"gauge_value"
const SCALE_CONSUMED: StringName = &"consumed"
const SCALE_BANNER_COUNT: StringName = &"banner_count"
const SCALE_STATUS_STACKS: StringName = &"status_stacks"
const SCALES: Array[StringName] = [
	SCALE_GAUGE_VALUE, SCALE_CONSUMED, SCALE_BANNER_COUNT, SCALE_STATUS_STACKS
]

## One of EffectLibrary.OPS.
@export var op: StringName = &""
@export var amount: int = 0
## chosen, self, all_enemies, or all_allies (see EffectTargets).
@export var target: StringName = &""
## ID of a status (status.*); used by the status ops and `scale_by: status_stacks`.
@export var status: StringName = &""
## ID of a gauge (gauge.*); used by the gauge ops and `scale_by: gauge_value`.
@export var gauge: StringName = &""
## ID of an enemy (enemy.*); used by summon_enemy only.
@export var enemy: StringName = &""
## What the amount grows with (one of SCALES, empty = none): amount += value x scale_per.
## `consumed` is what the card's gauge_consume removed.
@export var scale_by: StringName = &""
@export var scale_per: int = 0
## Repeat the effect this many times; each hit is its own event.
@export var hits: int = 1
## Extra hits on random living enemy parts after the hits on the chosen target (damage only).
@export var chain: int = 0
## The source takes this percent of the HP damage the effect dealt, flagged recoil (damage only).
@export var recoil_percent: int = 0
## The effect runs only if this holds; null = always.
@export var condition: ConditionSpec


## Empty if the status field fits the op, else the problem.
func status_problem(registry: ContentRegistry) -> String:
	if not EffectLibrary.STATUS_OPS.has(op) and scale_by != SCALE_STATUS_STACKS:
		return "" if status == &"" else "status '%s' does not fit op '%s'" % [status, op]
	if not registry.has(status):
		return "status '%s' does not exist" % status
	if registry.get_def(status).type_prefix() != &"status":
		return "status '%s' is not a status" % status
	return ""


## Empty if the status, gauge, enemy, and scale_by fields fit the op, else the first problem.
func ref_problem(registry: ContentRegistry) -> String:
	var problem: String = status_problem(registry)
	if not problem.is_empty():
		return problem
	var gauge_needed: bool = EffectLibrary.GAUGE_OPS.has(op) or scale_by == SCALE_GAUGE_VALUE
	problem = _id_problem(registry, gauge, &"gauge", gauge_needed)
	if problem.is_empty():
		problem = _id_problem(registry, enemy, &"enemy", op == EffectLibrary.SUMMON_ENEMY)
	if problem.is_empty() and scale_by != &"" and not SCALES.has(scale_by):
		problem = "scale_by '%s' is unknown" % scale_by
	return problem


## Empty if hits, chain, recoil, condition, and scaling are used correctly, else the first problem.
## `in_trigger`: the effect belongs to a card trigger (no chosen target, no chain).
func keyword_problem(registry: ContentRegistry, in_trigger: bool) -> String:
	var problem: String = ""
	if hits < 1:
		problem = "effect hits must be >= 1 (is %d)" % hits
	elif chain < 0 or recoil_percent < 0:
		problem = "effect chain and recoil_percent must be >= 0"
	elif (chain > 0 or recoil_percent > 0) and op != EffectLibrary.DAMAGE:
		problem = "chain and recoil_percent are only for damage"
	elif chain > 0 and (target != EffectTargets.CHOSEN or in_trigger):
		problem = "chain needs target chosen and a card's own effects"
	elif scale_per != 0 and scale_by == &"":
		problem = "scale_per needs scale_by"
	elif condition != null:
		problem = condition.problem(registry)
	return problem


func _id_problem(
	registry: ContentRegistry, id: StringName, prefix: StringName, needed: bool
) -> String:
	if not needed:
		return "" if id == &"" else "%s '%s' does not fit op '%s'" % [prefix, id, op]
	if not registry.has(id):
		return "%s '%s' does not exist" % [prefix, id]
	if registry.get_def(id).type_prefix() != prefix:
		return "%s '%s' is not a %s" % [prefix, id, prefix]
	return ""
