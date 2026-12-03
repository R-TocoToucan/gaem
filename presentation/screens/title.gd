extends Control
## Title screen: Start and Quit.


func _on_start_pressed() -> void:
	Router.go_to(Router.GAME)


func _on_quit_pressed() -> void:
	get_tree().quit()
