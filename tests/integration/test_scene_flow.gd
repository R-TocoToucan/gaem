extends GutTest

var _host: Node
var _router: Node


func before_each() -> void:
	_host = Node.new()
	add_child(_host)
	_router = Router
	_router.attach(_host)


func after_each() -> void:
	get_tree().paused = false
	_router.attach(null)
	_host.free()


func _wait_frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _assert_one_screen(screen_name: String) -> void:
	await _wait_frames(2)
	assert_eq(_host.get_child_count(), 1, "exactly one screen loaded")
	assert_eq(_host.get_child(0).name, screen_name)


func test_title_to_combat_to_pause_to_title() -> void:
	_router.go_to(Router.TITLE)
	await _assert_one_screen("Title")

	_router.go_to(Router.COMBAT)
	await _assert_one_screen("Combat")

	var pause: InputEventAction = InputEventAction.new()
	pause.action = InputActions.PAUSE
	pause.pressed = true
	Input.parse_input_event(pause)
	await _wait_frames(2)
	var game: Node = _host.get_child(0)
	assert_true(get_tree().paused, "tree paused")
	assert_not_null(game.get_node_or_null("PauseOverlay"), "overlay opened")

	game.get_node("PauseOverlay/Center/Buttons/ToTitle").pressed.emit()
	await _assert_one_screen("Title")
	assert_false(get_tree().paused, "tree unpaused after back to title")


func test_resume_closes_overlay_and_unpauses() -> void:
	_router.go_to(Router.COMBAT)
	await _wait_frames(2)
	var game: Node = _host.get_child(0)
	var overlay: Node = game.PAUSE_OVERLAY.instantiate()
	game.add_child(overlay)
	get_tree().paused = true
	overlay.get_node("Center/Buttons/Resume").pressed.emit()
	await _wait_frames(2)
	assert_false(get_tree().paused)
	assert_null(game.get_node_or_null("PauseOverlay"))
