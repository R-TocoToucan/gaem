class_name InputActions
extends RefCounted
## Input action names. Gameplay and UI code use these constants, never keys or mouse buttons.

const CONFIRM: StringName = &"confirm"
const CANCEL: StringName = &"cancel"
const PAUSE: StringName = &"pause"
const END_TURN: StringName = &"end_turn"
const SELECT_NEXT: StringName = &"select_next"
const SELECT_PREV: StringName = &"select_prev"
const DEBUG_CONSOLE: StringName = &"debug_console"
const PLAYBACK_SPEED: StringName = &"playback_speed"
const PLAYBACK_SKIP: StringName = &"playback_skip"
const CARD_1: StringName = &"card_1"
const CARD_2: StringName = &"card_2"
const CARD_3: StringName = &"card_3"
const CARD_4: StringName = &"card_4"
const CARD_5: StringName = &"card_5"
const CARD_6: StringName = &"card_6"
const CARD_7: StringName = &"card_7"
const CARD_8: StringName = &"card_8"
const CARD_9: StringName = &"card_9"


## Every action name defined above.
static func all() -> Array[StringName]:
	return [
		CONFIRM,
		CANCEL,
		PAUSE,
		END_TURN,
		SELECT_NEXT,
		SELECT_PREV,
		DEBUG_CONSOLE,
		PLAYBACK_SPEED,
		PLAYBACK_SKIP,
		CARD_1,
		CARD_2,
		CARD_3,
		CARD_4,
		CARD_5,
		CARD_6,
		CARD_7,
		CARD_8,
		CARD_9,
	]
