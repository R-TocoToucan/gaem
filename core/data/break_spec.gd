class_name BreakSpec
extends Resource
## One result of breaking a part, stored as a sub-resource inside the part. Integers only.

const DISABLE: StringName = &"disable"
const PERMANENT: StringName = &"permanent"
const WEAKEN: StringName = &"weaken"
const EXPOSE: StringName = &"expose"
const RESET_CYCLE: StringName = &"reset_cycle"
const KINDS: Array[StringName] = [DISABLE, PERMANENT, WEAKEN, EXPOSE, RESET_CYCLE]

@export var kind: StringName = &""
## Rounds the result lasts; 0 = the rest of the combat.
@export var rounds: int = 0
## Used by weaken (outgoing damage -%) and expose (damage the enemy takes +%).
@export var percent: int = 0


func validate() -> Array[String]:
	var problems: Array[String] = []
	if not KINDS.has(kind):
		problems.append("break kind '%s' is unknown" % kind)
	if rounds < 0:
		problems.append("break rounds must be >= 0 (is %d)" % rounds)
	if percent < 0:
		problems.append("break percent must be >= 0 (is %d)" % percent)
	return problems
