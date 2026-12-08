class_name EventTypes
extends RefCounted
## Event type names and rejection reasons. Game events are added from M1a.

const COMMAND_REJECTED: StringName = &"command.rejected"

## Reasons the processor itself uses for `command.rejected`.
const REASON_UNKNOWN_COMMAND: StringName = &"unknown_command"
const REASON_ALREADY_BEGUN: StringName = &"already_begun"

const REASON_NOT_YOUR_TURN: StringName = &"not_your_turn"
const REASON_COMBAT_OVER: StringName = &"combat_over"

const REASON_NOT_IN_HAND: StringName = &"not_in_hand"
const REASON_NOT_ENOUGH_ENERGY: StringName = &"not_enough_energy"
const REASON_BAD_TARGET: StringName = &"bad_target"

const CARD_PLAYED: StringName = &"card.played"
const DAMAGE_DEALT: StringName = &"damage.dealt"
const UNIT_DOWN: StringName = &"unit.down"
const SHIELD_GAINED: StringName = &"shield.gained"
const HEALED: StringName = &"healed"
const DRAW_BONUS_ADDED: StringName = &"draw_bonus.added"
const SPEED_MOD_ADDED: StringName = &"speed_mod.added"
const STATUS_APPLIED: StringName = &"status.applied"
const STATUS_REMOVED: StringName = &"status.removed"
const DRAW_PENALTY_ADDED: StringName = &"draw_penalty.added"
const ENERGY_PENALTY_ADDED: StringName = &"energy_penalty.added"
const ENEMY_ACTION_CANCELED: StringName = &"enemy.action_canceled"
const PART_STAGGERED: StringName = &"part.staggered"
const PART_BROKEN: StringName = &"part.broken"
const PART_RECOVERED: StringName = &"part.recovered"
const CHAIN_CAPPED: StringName = &"chain.capped"
const ENEMY_INTENT: StringName = &"enemy.intent"
const ENEMY_ACTED: StringName = &"enemy.acted"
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
