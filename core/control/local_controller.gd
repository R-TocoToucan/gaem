class_name LocalController
extends Controller
## The local player decides: the slot waits in hub.awaiting_local() until the UI submits a command.


func on_decision_needed(slot: int, hub: ControllerHub) -> void:
	hub.add_awaiting_local(slot)
