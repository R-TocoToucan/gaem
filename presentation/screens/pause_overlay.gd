extends Control
## Pause overlay. Runs while the tree is paused.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.PAUSE):
		get_viewport().set_input_as_handled()
		_resume()


func _resume() -> void:
	get_tree().paused = false
	queue_free()


func _on_resume_pressed() -> void:
	_resume()


func _on_to_title_pressed() -> void:
	Router.go_to(Router.TITLE)
