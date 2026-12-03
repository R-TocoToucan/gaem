extends GutTest

const REQUEST: StringName = &"test.request_decision"
const ACT: StringName = &"test.act"


## AI that always plays "act" with its own slot number as the amount.
class TestAi:
	extends AiController

	func decide(slot: int) -> GameCommand:
		return GameCommand.new(ACT, slot, {"amount": slot * 10})


## Processor, slot table (5 slots), and hub, with test-only handlers.
class Rig:
	extends RefCounted
	var proc: CommandProcessor = CommandProcessor.new()
	var slots: SlotTable = SlotTable.new()
	var hub: ControllerHub
	var acted: Array[int] = []

	func _init(with_hub: bool = true) -> void:
		slots.set_slot(0, ControllerKinds.LOCAL, 0)
		slots.set_slot(1, ControllerKinds.AI, 0)
		slots.set_slot(2, ControllerKinds.REMOTE, 1)
		slots.set_slot(3, ControllerKinds.LOCAL, 0)
		slots.set_slot(4, ControllerKinds.REMOTE, 1)
		proc.register(REQUEST, _request)
		proc.register(ACT, _act)
		if with_hub:
			hub = ControllerHub.new(proc, slots)
			hub.set_controller(ControllerKinds.AI, TestAi.new())

	func _request(cmd: GameCommand, ctx: CommandContext) -> void:
		ctx.emit_event(ControlEvents.DECISION_NEEDED, {"slot": cmd.payload["slot"]})

	func _act(cmd: GameCommand, ctx: CommandContext) -> void:
		acted.append(cmd.slot)
		ctx.emit_event(&"test.acted", {"slot": cmd.slot, "amount": cmd.payload["amount"]})

	func request(slot: int) -> void:
		proc.submit(GameCommand.new(REQUEST, -1, {"slot": slot}))
		proc.process_pending()

	func act(slot: int) -> GameCommand:
		return GameCommand.new(ACT, slot, {"amount": 1})


func test_slot_table_kinds_players_and_ordering() -> void:
	var t: SlotTable = Rig.new(false).slots
	assert_eq(t.slots(), [0, 1, 2, 3, 4])
	assert_eq(t.kind_of(0), ControllerKinds.LOCAL)
	assert_eq(t.kind_of(1), ControllerKinds.AI)
	assert_eq(t.kind_of(4), ControllerKinds.REMOTE)
	assert_eq(t.player_of(2), 1)
	assert_eq(t.slots_of_player(0), [0, 1, 3])
	assert_eq(t.slots_of_player(1), [2, 4])
	assert_eq(t.slots_of_player(9), [])


func test_slot_table_round_trip_through_codec() -> void:
	var t: SlotTable = Rig.new(false).slots
	var decoded: SaveResult = SaveCodec.decode(SaveCodec.encode("slots", 1, t.to_dict()))
	assert_true(decoded.ok)
	var copy: SlotTable = SlotTable.new()
	copy.load_dict(decoded.data)
	assert_eq(copy.to_dict(), t.to_dict())
	assert_eq(copy.kind_of(3), ControllerKinds.LOCAL)
	assert_eq(copy.slots_of_player(1), [2, 4])


func test_slot_table_is_not_limited_to_three_or_five_slots() -> void:
	var t: SlotTable = SlotTable.new()
	for i: int in 8:
		t.set_slot(i, ControllerKinds.AI, 0)
	assert_eq(t.slots().size(), 8)


func test_ai_decision_runs_through_the_processor() -> void:
	var rig: Rig = Rig.new()
	rig.request(1)
	assert_eq(rig.acted, [1])
	assert_eq(rig.proc.event_log.at(rig.proc.event_log.size() - 1).payload["amount"], 10)
	assert_eq(rig.hub.awaiting_local(), [])


func test_local_decision_waits_then_submit_is_accepted() -> void:
	var rig: Rig = Rig.new()
	rig.request(0)
	rig.request(3)
	assert_eq(rig.hub.awaiting_local(), [0, 3])
	assert_eq(rig.acted, [])
	assert_true(rig.hub.submit_local(rig.act(3)))
	rig.proc.process_pending()
	assert_eq(rig.acted, [3])
	assert_eq(rig.hub.awaiting_local(), [0])


func test_submit_local_refuses_wrong_slots_and_logs_nothing() -> void:
	var rig: Rig = Rig.new()
	var before: int = rig.proc.command_log.size()
	assert_false(rig.hub.submit_local(rig.act(1)), "ai slot")
	assert_false(rig.hub.submit_local(rig.act(2)), "remote slot")
	assert_false(rig.hub.submit_local(rig.act(99)), "unknown slot")
	rig.hub.local_player = 1
	assert_false(rig.hub.submit_local(rig.act(0)), "another player's slot")
	rig.proc.process_pending()
	assert_eq(rig.proc.command_log.size(), before)
	assert_eq(rig.acted, [])


func test_submit_remote_checks_player_and_kind() -> void:
	var rig: Rig = Rig.new()
	assert_true(rig.hub.submit_remote(1, rig.act(2)))
	assert_false(rig.hub.submit_remote(0, rig.act(2)), "wrong player")
	assert_false(rig.hub.submit_remote(1, rig.act(0)), "local slot")
	assert_false(rig.hub.submit_remote(1, rig.act(1)), "ai slot")
	assert_false(rig.hub.submit_remote(1, rig.act(99)), "unknown slot")
	rig.proc.process_pending()
	assert_eq(rig.acted, [2])
	assert_eq(rig.proc.command_log.size(), 1)


func test_remote_decision_does_nothing_until_network_submits() -> void:
	var rig: Rig = Rig.new()
	rig.request(4)
	assert_eq(rig.acted, [])
	assert_eq(rig.hub.awaiting_local(), [])


func test_ai_cannot_submit_for_another_slot() -> void:
	var rig: Rig = Rig.new()
	assert_false(rig.hub.submit_ai(1, rig.act(3)))
	assert_false(rig.hub.submit_ai(0, rig.act(0)), "not an ai slot")


func test_replay_without_hub_gives_same_event_log() -> void:
	var rig: Rig = Rig.new()
	rig.request(0)
	rig.hub.submit_local(rig.act(0))
	rig.proc.process_pending()
	rig.request(1)
	rig.request(2)
	rig.hub.submit_remote(1, rig.act(2))
	rig.proc.process_pending()
	rig.request(3)
	rig.hub.submit_local(rig.act(3))
	rig.proc.process_pending()

	var fresh: Rig = Rig.new(false)
	for d: Dictionary in rig.proc.command_log.external_to_array():
		fresh.proc.submit(GameCommand.from_dict(d))
		fresh.proc.process_pending()

	assert_gt(rig.proc.event_log.size(), 6)
	assert_eq(fresh.proc.event_log.to_array(), rig.proc.event_log.to_array())
	assert_eq(fresh.acted, rig.acted)
