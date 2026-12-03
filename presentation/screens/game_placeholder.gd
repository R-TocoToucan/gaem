extends Control
## Empty game screen. The pause action opens the pause overlay.

const PAUSE_OVERLAY: PackedScene = preload("res://presentation/screens/pause_overlay.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.PAUSE):
		get_viewport().set_input_as_handled()
		add_child(PAUSE_OVERLAY.instantiate())
		get_tree().paused = true
