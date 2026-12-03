class_name EventTypes
extends RefCounted
## Event type names and rejection reasons. Game events are added from M1a.

const COMMAND_REJECTED: StringName = &"command.rejected"

## Reasons the processor itself uses for `command.rejected`.
const REASON_UNKNOWN_COMMAND: StringName = &"unknown_command"
const REASON_ALREADY_BEGUN: StringName = &"already_begun"

const COMBAT_STARTED: StringName = &"combat.started"
const CARD_DRAWN: StringName = &"card.drawn"
const CARD_DRAW_SKIPPED: StringName = &"card.draw_skipped"
const DECK_REFILLED: StringName = &"deck.refilled"
