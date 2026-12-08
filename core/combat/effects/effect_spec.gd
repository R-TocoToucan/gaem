class_name EffectSpec
extends Resource
## One effect of a card, stored as a sub-resource inside the card's .tres. Integers only.

const SCALE_CONSUMED: StringName = &"consumed"

## One of EffectLibrary.OPS.
@export var op: StringName = &""
@export var amount: int = 0
## chosen, self, all_enemies, or all_allies (see EffectTargets).
@export var target: StringName = &""
## ID of a status (status.*); used by apply_status and remove_status only.
@export var status: StringName = &""
## ID of a gauge (gauge.*); used by the gauge ops only.
@export var gauge: StringName = &""
## ID of an enemy (enemy.*); used by summon_enemy only.
@export var enemy: StringName = &""
## `consumed` multiplies the amount by what the card's gauge_consume removed; empty = no scaling.
@export var scale_by: StringName = &""


## Empty if the status field fits the op, else the problem.
func status_problem(registry: ContentRegistry) -> String:
	if not EffectLibrary.STATUS_OPS.has(op):
		return "" if status == &"" else "status '%s' is only for status ops" % status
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
	var gauge_op: bool = EffectLibrary.GAUGE_OPS.has(op)
	problem = _id_problem(registry, gauge, &"gauge", gauge_op)
	if problem.is_empty():
		problem = _id_problem(registry, enemy, &"enemy", op == EffectLibrary.SUMMON_ENEMY)
	if problem.is_empty() and scale_by != &"" and scale_by != SCALE_CONSUMED:
		problem = "scale_by '%s' must be empty or 'consumed'" % scale_by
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
