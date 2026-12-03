class_name Trigger
extends RefCounted
## Reacts to a result event with more effects (keywords, statuses, relics come in M1b).

## Registration order; set by TriggerPipeline.register.
var id: int = 0
## Unit ref of the owner; breaks priority ties in turn order.
var source: Dictionary = {}
## Higher runs first.
var priority: int = 0
## Result event type this trigger listens to.
var listens_to: StringName = &""


## event: {type: StringName, payload: Dictionary}.
func react(_event: Dictionary) -> Array[QueuedEffect]:
	return []
