class_name ConditionSpec
extends Resource
## A yes/no test about the playing ally, stored as a sub-resource. Used by effects, card
## requirements, and card triggers (card-keywords 2.1).

const GAUGE_TIER_AT_LEAST: StringName = &"gauge_tier_at_least"
const TIER_CROSSED: StringName = &"tier_crossed"
const TARGET_HAS_STATUS: StringName = &"target_has_status"
const BANNER_COUNT_AT_LEAST: StringName = &"banner_count_at_least"
const KINDS: Array[StringName] = [
	GAUGE_TIER_AT_LEAST, TIER_CROSSED, TARGET_HAS_STATUS, BANNER_COUNT_AT_LEAST
]

@export var kind: StringName = &""
## ID of a gauge (gauge.*); gauge_tier_at_least only.
@export var gauge: StringName = &""
## ID of a status (status.*); target_has_status only.
@export var status: StringName = &""
## The tier or count to reach.
@export var value: int = 0


## Empty if the condition is well formed, else the first problem.
func problem(registry: ContentRegistry) -> String:
	match kind:
		GAUGE_TIER_AT_LEAST:
			if not _is_def(registry, gauge, &"gauge"):
				return "condition gauge '%s' is not a gauge" % gauge
			if value < 1:
				return "condition value must be >= 1 (is %d)" % value
		TARGET_HAS_STATUS:
			if not _is_def(registry, status, &"status"):
				return "condition status '%s' is not a status" % status
		BANNER_COUNT_AT_LEAST:
			if value < 1:
				return "condition value must be >= 1 (is %d)" % value
		TIER_CROSSED:
			pass
		_:
			return "condition kind '%s' is unknown" % kind
	return ""


static func _is_def(registry: ContentRegistry, id: StringName, prefix: StringName) -> bool:
	return registry.has(id) and registry.get_def(id).type_prefix() == prefix
