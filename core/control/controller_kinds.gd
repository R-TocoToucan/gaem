class_name ControllerKinds
extends RefCounted
## Who can answer for a character slot. Adding a kind needs sign-off (controller-slots spec).

const LOCAL: StringName = &"local"
const AI: StringName = &"ai"
const REMOTE: StringName = &"remote"


static func is_valid(kind: StringName) -> bool:
	return kind == LOCAL or kind == AI or kind == REMOTE
