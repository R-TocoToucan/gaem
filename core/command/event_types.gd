class_name EventTypes
extends RefCounted
## Event type names and rejection reasons. Game events are added from M1a.

const COMMAND_REJECTED: StringName = &"command.rejected"

## Reasons the processor itself uses for `command.rejected`.
const REASON_UNKNOWN_COMMAND: StringName = &"unknown_command"
