extends Node
## Startup: settings, then the title screen.


func _ready() -> void:
	Settings.load_settings()
	# First run: write the defaults so the file exists for players (and testers) to edit.
	if not FileAccess.file_exists(Settings.path):
		Settings.save_settings()
	Settings.apply()
	Router.attach(self)
	Router.go_to(Router.TITLE)
