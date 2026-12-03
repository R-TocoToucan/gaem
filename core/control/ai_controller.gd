class_name AiController
extends Controller
## A bot decides at once. Subclasses override decide(). No engine RNG (ADR-001).


## The command for `slot`, with cmd.slot == slot. Return null to pass.
func decide(_slot: int) -> GameCommand:
	assert(false, "AiController.decide must be overridden")
	return null


func on_decision_needed(slot: int, hub: ControllerHub) -> void:
	var cmd: GameCommand = decide(slot)
	if cmd != null:
		hub.submit_ai(slot, cmd)
