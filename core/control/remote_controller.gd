class_name RemoteController
extends Controller
## A remote player decides. Nothing to do here: the network layer calls hub.submit_remote().


func on_decision_needed(_slot: int, _hub: ControllerHub) -> void:
	pass
