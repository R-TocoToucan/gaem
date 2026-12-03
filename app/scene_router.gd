extends Node
## Autoload `Router`: swaps the current screen. Screens are children of a host node (Main).

const TITLE: StringName = &"title"
const GAME: StringName = &"game"
const PATHS: Dictionary[StringName, String] = {
	TITLE: "res://presentation/screens/title.tscn",
	GAME: "res://presentation/screens/game_placeholder.tscn",
}

var _host: Node = null
var _current: Node = null


## Sets the node screens are added under. Main calls this at startup.
func attach(host: Node) -> void:
	_host = host
	_current = null


func current() -> Node:
	return _current


## Replaces the current screen with `scene_id`. Always unpauses the tree.
func go_to(scene_id: StringName) -> void:
	assert(PATHS.has(scene_id), "go_to: unknown scene '%s'" % scene_id)
	if not PATHS.has(scene_id) or _host == null:
		return
	get_tree().paused = false
	if _current != null:
		_host.remove_child(_current)
		_current.queue_free()
		_current = null
	var packed: PackedScene = load(PATHS[scene_id])
	_current = packed.instantiate()
	_host.add_child(_current)
