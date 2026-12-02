extends GutTest
## Test-only commands (spec 2.6): they are not part of game code.

const ECHO: StringName = &"debug.echo"
const FAIL: StringName = &"debug.fail"
const CHAIN: StringName = &"debug.chain"
const SET_VALUE: StringName = &"debug.set_value"
const EVT_ECHOED: StringName = &"debug.echoed"


## Processor plus a little state for the handlers to validate and change.
class Fixture:
	extends RefCounted
	var proc: CommandProcessor = CommandProcessor.new()
	var value: int = 0

	func _init() -> void:
		proc.register(ECHO, _echo)
		proc.register(FAIL, _fail)
		proc.register(CHAIN, _chain)
		proc.register(SET_VALUE, _set_value)

	func _echo(cmd: GameCommand, ctx: CommandContext) -> void:
		ctx.emit_event(EVT_ECHOED, cmd.payload)

	func _fail(_cmd: GameCommand, ctx: CommandContext) -> void:
		ctx.reject(&"always_fails")

	## Emits one event, then queues a follow-up echo.
	func _chain(cmd: GameCommand, ctx: CommandContext) -> void:
		ctx.emit_event(&"debug.chain_started", {"n": cmd.payload["n"]})
		proc.submit(GameCommand.new(ECHO, cmd.slot, {"from_chain": cmd.payload["n"]}))

	## Validate first (reject here), then change state and emit.
	func _set_value(cmd: GameCommand, ctx: CommandContext) -> void:
		var new_value: int = cmd.payload["value"]
		if new_value < 0:
			ctx.reject(&"negative")
			return
		value = new_value
		ctx.emit_event(&"debug.value_set", {"value": new_value})


var _fixtures: Array[Fixture] = []


func _fx() -> Fixture:
	var f: Fixture = Fixture.new()
	_fixtures.append(f)
	return f


## The fixture and its processor reference each other through the handlers; cut the cycle.
func after_each() -> void:
	for f: Fixture in _fixtures:
		f.proc = null
	_fixtures.clear()


func _echo_cmd(n: int, slot: int = 0) -> GameCommand:
	return GameCommand.new(ECHO, slot, {"n": n})


func _types(proc: CommandProcessor) -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in proc.event_log.to_array():
		out.append(d["type"])
	return out


# 1
func test_commands_run_in_submit_order_with_cmd_index_and_seq() -> void:
	var f: Fixture = _fx()
	for n: int in 3:
		f.proc.submit(_echo_cmd(n))
	assert_eq(f.proc.process_pending(), 3)
	var events: Array[Dictionary] = f.proc.event_log.to_array()
	assert_eq(events.size(), 3)
	for i: int in 3:
		assert_eq(events[i]["seq"], i)
		assert_eq(events[i]["cmd_index"], i)
		assert_eq(events[i]["payload"]["n"], i)
	assert_eq(f.proc.process_pending(), 0, "nothing left to do")


# 2
func test_rejected_command_leaves_exactly_one_rejected_event() -> void:
	var f: Fixture = _fx()
	f.proc.submit(GameCommand.new(FAIL, 2, {}))
	f.proc.process_pending()
	var events: Array[Dictionary] = f.proc.event_log.to_array()
	assert_eq(events.size(), 1)
	assert_eq(events[0]["type"], String(EventTypes.COMMAND_REJECTED))
	assert_eq(events[0]["payload"]["reason"], "always_fails")
	assert_eq(events[0]["payload"]["slot"], 2)
	assert_eq(f.proc.command_log.size(), 1, "rejected commands are still logged")


# 3
func test_unregistered_command_is_rejected_as_unknown() -> void:
	var f: Fixture = _fx()
	f.proc.submit(GameCommand.new(&"nope.nothing", 0, {}))
	f.proc.process_pending()
	var events: Array[Dictionary] = f.proc.event_log.to_array()
	assert_eq(events.size(), 1)
	assert_eq(events[0]["type"], String(EventTypes.COMMAND_REJECTED))
	assert_eq(events[0]["payload"]["reason"], String(EventTypes.REASON_UNKNOWN_COMMAND))


# 4
func test_command_submitted_by_handler_runs_after_current_and_queued_ones() -> void:
	var f: Fixture = _fx()
	f.proc.submit(GameCommand.new(CHAIN, 0, {"n": 1}))
	f.proc.submit(_echo_cmd(99))
	assert_eq(f.proc.process_pending(), 3)
	var events: Array[Dictionary] = f.proc.event_log.to_array()
	# chain (cmd 0), already-queued echo (cmd 1), then the echo the chain queued (cmd 2).
	assert_eq(events[0]["type"], "debug.chain_started")
	assert_eq(events[1]["payload"]["n"], 99)
	assert_eq(events[2]["payload"]["from_chain"], 1)
	assert_eq([events[0]["cmd_index"], events[1]["cmd_index"], events[2]["cmd_index"]], [0, 1, 2])


# 5
func test_listener_gets_events_after_command_ends_in_order_and_can_unsubscribe() -> void:
	var f: Fixture = _fx()
	var seen: Array[int] = []
	var log_sizes: Array[int] = []
	var listener: Callable = func(e: GameEvent) -> void:
		seen.append(e.seq)
		log_sizes.append(f.proc.event_log.size())
	f.proc.bus.subscribe(listener)
	f.proc.submit(_echo_cmd(0))
	f.proc.submit(_echo_cmd(1))
	f.proc.process_pending()
	assert_eq(seen, [0, 1])
	assert_eq(log_sizes, [1, 2], "event was already in the log when delivered")

	f.proc.bus.unsubscribe(listener)
	f.proc.submit(_echo_cmd(2))
	f.proc.process_pending()
	assert_eq(seen, [0, 1], "no delivery after unsubscribe")


func test_listener_sees_whole_command_result_not_a_partial_one() -> void:
	var f: Fixture = _fx()
	var log_sizes: Array[int] = []
	f.proc.register(
		&"debug.two_events",
		func(_c: GameCommand, ctx: CommandContext) -> void:
			ctx.emit_event(&"debug.a")
			ctx.emit_event(&"debug.b")
	)
	f.proc.bus.subscribe(func(_e: GameEvent) -> void: log_sizes.append(f.proc.event_log.size()))
	f.proc.submit(GameCommand.new(&"debug.two_events", 0, {}))
	f.proc.process_pending()
	assert_eq(log_sizes, [2, 2], "both events were logged before the first was delivered")


# 6
func test_listener_can_submit_and_it_follows_the_same_rules() -> void:
	var f: Fixture = _fx()
	f.proc.bus.subscribe(
		func(e: GameEvent) -> void:
			if e.payload.get("n", -1) == 0:
				f.proc.submit(_echo_cmd(100))
				# Re-entrant call from a listener must not start a nested run.
				assert_eq(f.proc.process_pending(), 0)
	)
	f.proc.submit(_echo_cmd(0))
	f.proc.submit(_echo_cmd(1))
	assert_eq(f.proc.process_pending(), 3)
	var ns: Array = []
	for d: Dictionary in f.proc.event_log.to_array():
		ns.append(d["payload"]["n"])
	assert_eq(ns, [0, 1, 100])


func test_listener_submissions_are_external_and_replay_without_listeners() -> void:
	var f: Fixture = _fx()
	f.proc.bus.subscribe(
		func(e: GameEvent) -> void:
			if e.payload.get("n", -1) == 0:
				f.proc.submit(_echo_cmd(100))
	)
	f.proc.submit(_echo_cmd(0))
	f.proc.process_pending()
	assert_eq(f.proc.command_log.external_to_array().size(), 2)

	var replay: Fixture = _fx()
	for d: Dictionary in f.proc.command_log.external_to_array():
		replay.proc.submit(GameCommand.from_dict(d))
	replay.proc.process_pending()
	assert_eq(replay.proc.event_log.to_array(), f.proc.event_log.to_array())


# 7
func test_replaying_the_command_log_reproduces_the_event_log() -> void:
	var f: Fixture = _fx()
	f.proc.submit(_echo_cmd(1, 0))
	f.proc.submit(GameCommand.new(FAIL, 1, {}))
	f.proc.submit(GameCommand.new(SET_VALUE, 0, {"value": 5}))
	f.proc.submit(GameCommand.new(SET_VALUE, 0, {"value": -1}))
	f.proc.process_pending()

	var replay: Fixture = _fx()
	for d: Dictionary in f.proc.command_log.to_array():
		replay.proc.submit(GameCommand.from_dict(d))
	replay.proc.process_pending()
	assert_eq(replay.proc.event_log.to_array(), f.proc.event_log.to_array())
	assert_eq(replay.value, 5)


func test_replay_of_chained_commands_uses_external_commands_only() -> void:
	var f: Fixture = _fx()
	f.proc.submit(GameCommand.new(CHAIN, 0, {"n": 7}))
	f.proc.process_pending()
	assert_eq(f.proc.command_log.size(), 2)
	assert_eq(f.proc.command_log.external_to_array().size(), 1)

	var replay: Fixture = _fx()
	for d: Dictionary in f.proc.command_log.external_to_array():
		replay.proc.submit(GameCommand.from_dict(d))
	replay.proc.process_pending()
	assert_eq(replay.proc.event_log.to_array(), f.proc.event_log.to_array())


# 8
func test_command_and_event_dict_round_trip() -> void:
	var cmd: GameCommand = GameCommand.new(
		&"debug.echo", 2, {"ids": [1, 2, 3], "nested": {"ok": true, "s": "x"}}
	)
	var cmd2: GameCommand = GameCommand.from_dict(cmd.to_dict())
	assert_eq(cmd2.to_dict(), cmd.to_dict())
	assert_eq(cmd2.type, &"debug.echo")
	assert_eq(cmd2.slot, 2)

	var ev: GameEvent = GameEvent.new(&"debug.echoed", 4, 3, {"hp": 10, "tags": ["a", "b"]})
	var ev2: GameEvent = GameEvent.from_dict(ev.to_dict())
	assert_eq(ev2.to_dict(), ev.to_dict())
	assert_eq([ev2.seq, ev2.cmd_index], [4, 3])


# Section 2.3: validate before mutating.
func test_rejected_command_does_not_change_state() -> void:
	var f: Fixture = _fx()
	f.proc.submit(GameCommand.new(SET_VALUE, 0, {"value": 5}))
	f.proc.submit(GameCommand.new(SET_VALUE, 0, {"value": -1}))
	f.proc.process_pending()
	assert_eq(f.value, 5, "the rejected command left state alone")
	assert_eq(_types(f.proc), ["debug.value_set", String(EventTypes.COMMAND_REJECTED)])


# Section 2.3: reject after any event is an assert failure. GUT's error tracking sees failed
# assert() calls as engine errors, so assert_engine_error can check it. Assert aborts the call
# before the state changes, so the context must not end up rejected.
func test_reject_after_emit_event_fails_an_assert() -> void:
	var ctx: CommandContext = CommandContext.new(0)
	ctx.emit_event(&"debug.something")
	ctx.reject(&"too_late")
	assert_engine_error("reject after emit_event")
	assert_false(ctx.is_rejected())


func test_reject_before_any_event_is_fine() -> void:
	var ctx: CommandContext = CommandContext.new(0)
	ctx.reject(&"early")
	assert_true(ctx.is_rejected())
	assert_eq(ctx.reject_reason(), &"early")


func test_emit_after_reject_fails_an_assert() -> void:
	var ctx: CommandContext = CommandContext.new(0)
	ctx.reject(&"early")
	ctx.emit_event(&"debug.something")
	assert_engine_error("emit_event after reject")
	assert_eq(ctx.pending_events().size(), 0)


func test_duplicate_registration_fails_an_assert() -> void:
	var f: Fixture = _fx()
	f.proc.register(ECHO, f._echo)
	assert_engine_error("already registered")


func test_float_in_payload_is_refused() -> void:
	assert_false(PlainData.is_plain({"x": 1.5}))
	assert_false(PlainData.is_plain([1, [2, 3.0]]))
	assert_false(PlainData.is_plain({"obj": RefCounted.new()}))
	assert_true(PlainData.is_plain({"a": [1, "s", true, {"k": 2}], 3: &"sn"}))
