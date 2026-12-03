class_name Controller
extends RefCounted
## Answers "slot N must decide". A controller only submits commands; it never changes core state.


func on_decision_needed(_slot: int, _hub: ControllerHub) -> void:
	pass
