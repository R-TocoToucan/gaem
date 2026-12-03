class_name EventTypes
extends RefCounted
## Event type names and rejection reasons. Game events are added from M1a.

const COMMAND_REJECTED: StringName = &"command.rejected"

## Reasons the processor itself uses for `command.rejected`.
const REASON_UNKNOWN_COMMAND: StringName = &"unknown_command"
const REASON_ALREADY_BEGUN: StringName = &"already_begun"

const REASON_NOT_YOUR_TURN: StringName = &"not_your_turn"
const REASON_COMBAT_OVER: StringName = &"combat_over"

const ROUND_STARTED: StringName = &"round.started"
const ROUND_ENDED: StringName = &"round.ended"
const TURN_STARTED: StringName = &"turn.started"
const TURN_ENDED: StringName = &"turn.ended"
const TIMELINE_CHANGED: StringName = &"timeline.changed"
const COMBAT_WON: StringName = &"combat.won"
const COMBAT_LOST: StringName = &"combat.lost"
const COMBAT_STARTED: StringName = &"combat.started"
const CARD_DRAWN: StringName = &"card.drawn"
const CARD_DRAW_SKIPPED: StringName = &"card.draw_skipped"
const DECK_REFILLED: StringName = &"deck.refilled"
