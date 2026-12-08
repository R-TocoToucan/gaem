class_name EffectSpec
extends Resource
## One effect of a card, stored as a sub-resource inside the card's .tres. Integers only.

## One of EffectLibrary.OPS.
@export var op: StringName = &""
@export var amount: int = 0
## chosen, self, all_enemies, or all_allies (see EffectTargets).
@export var target: StringName = &""
## ID of a status (status.*); used by apply_status and remove_status only.
@export var status: StringName = &""


## Empty if the status field fits the op, else the problem.
func status_problem(registry: ContentRegistry) -> String:
	if not EffectLibrary.STATUS_OPS.has(op):
		return "" if status == &"" else "status '%s' is only for status ops" % status
	if not registry.has(status):
		return "status '%s' does not exist" % status
	if registry.get_def(status).type_prefix() != &"status":
		return "status '%s' is not a status" % status
	return ""
