extends Control
## Title screen: Start and Quit.


func _ready() -> void:
	PartyDecks.reset()


func _on_start_pressed() -> void:
	Router.go_to(Router.COMBAT)


func _on_quit_pressed() -> void:
	get_tree().quit()
