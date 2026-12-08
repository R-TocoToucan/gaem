class_name BreakTrigger
extends Trigger
## Turns `part.broken` into the part's break results, so other triggers can react in the same chain.


func _init() -> void:
	listens_to = EventTypes.PART_BROKEN
	# Break results come before kit and status reactions; a fixed priority, never a unit order.
	priority = 1000


func react(event: Dictionary) -> Array[QueuedEffect]:
	var spec: EffectSpec = EffectSpec.new()
	spec.op = EffectLibrary.BREAK_APPLY
	var target: Dictionary = event["payload"]["target"]
	var targets: Array[Dictionary] = [target]
	return [QueuedEffect.new(spec, target, targets)]
