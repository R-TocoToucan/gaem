extends Node
## Startup: settings, then the title screen.


func _ready() -> void:
	Settings.load_settings()
	Settings.apply()
	Router.attach(self)
	Router.go_to(Router.TITLE)
