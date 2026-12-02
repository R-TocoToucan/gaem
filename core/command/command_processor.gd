class_name CommandProcessor
extends RefCounted
## The only door into core. Commands go in, events come out.
##
## Order rules (replay and multiplayer sync depend on them):
## - Commands run strictly in submit order, one at a time.
## - A command submitted while another is running waits until the current one is done.
## - Events from one command are held, then logged and delivered together when it finishes,
##   so listeners never see half-changed state.
## - Handlers validate first and may reject only before emitting any event (see CommandContext).

var bus: EventBus = EventBus.new()
var command_log: CommandLog = CommandLog.new()
var event_log: EventLog = EventLog.new()

var _handlers: Dictionary[StringName, Callable] = {}
var _queue: Array[GameCommand] = []
var _queue_derived: Array[bool] = []
var _processing: bool = false
var _in_handler: bool = false


## handler: func(cmd: GameCommand, ctx: CommandContext) -> void
func register(type: StringName, handler: Callable) -> void:
	assert(not _handlers.has(type), "command type already registered: %s" % type)
	_handlers[type] = handler


## Commands submitted by a handler are derived (core re-creates them on replay).
## Commands from anywhere else, listeners included, are external and must be recorded for replay.
func submit(cmd: GameCommand) -> void:
	_queue.append(cmd)
	_queue_derived.append(_in_handler)


## Runs queued commands (including ones queued meanwhile). Returns how many were processed.
## A call from inside a handler or listener does nothing; the outer loop picks the queue up.
func process_pending() -> int:
	if _processing:
		return 0
	_processing = true
	var count: int = 0
	while not _queue.is_empty():
		var cmd: GameCommand = _queue.pop_front()
		var derived: bool = _queue_derived.pop_front()
		_process_one(cmd, derived)
		count += 1
	_processing = false
	return count


func _process_one(cmd: GameCommand, derived: bool) -> void:
	var cmd_index: int = command_log.size()
	command_log.append(cmd, derived)
	var ctx: CommandContext = CommandContext.new(cmd_index)

	if _handlers.has(cmd.type):
		_in_handler = true
		_handlers[cmd.type].call(cmd, ctx)
		_in_handler = false
	else:
		ctx.reject(EventTypes.REASON_UNKNOWN_COMMAND)

	var entries: Array[Dictionary] = ctx.pending_events()
	if ctx.is_rejected():
		entries = [
			{
				"type": EventTypes.COMMAND_REJECTED,
				"payload":
				{
					"reason": String(ctx.reject_reason()),
					"command": String(cmd.type),
					"slot": cmd.slot
				},
			}
		]

	# Log everything first, then deliver, so a listener sees the complete result of the command.
	var events: Array[GameEvent] = []
	for entry: Dictionary in entries:
		var event: GameEvent = GameEvent.new(
			entry["type"], event_log.size(), cmd_index, entry["payload"]
		)
		event_log.append(event)
		events.append(event)
	for event: GameEvent in events:
		bus.publish(event)
