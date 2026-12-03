class_name ControllerHub
extends RefCounted
## Routes decision_needed events to each slot's controller and checks who may submit what.
## Accepted commands go to the processor as ordinary external commands (recorded, replayable).
## The caller still runs processor.process_pending() after a UI or network submission.

## Player number of the person at this machine.
var local_player: int = 0

var _processor: CommandProcessor
var _slots: SlotTable
var _controllers: Dictionary[StringName, Controller] = {}
var _awaiting_local: Array[int] = []


func _init(processor: CommandProcessor, slots: SlotTable) -> void:
	_processor = processor
	_slots = slots
	_controllers[ControllerKinds.LOCAL] = LocalController.new()
	_controllers[ControllerKinds.AI] = AiController.new()
	_controllers[ControllerKinds.REMOTE] = RemoteController.new()
	_processor.bus.subscribe(_on_event)


## Replaces the controller used for one kind (e.g. a test AI).
func set_controller(kind: StringName, controller: Controller) -> void:
	assert(ControllerKinds.is_valid(kind), "set_controller: unknown kind '%s'" % kind)
	_controllers[kind] = controller


## Slots waiting for the local player, in the order they were announced.
func awaiting_local() -> Array[int]:
	return _awaiting_local.duplicate()


func add_awaiting_local(slot: int) -> void:
	if not _awaiting_local.has(slot):
		_awaiting_local.append(slot)


## UI entry point. Accepted only for a local slot of the local player.
func submit_local(cmd: GameCommand) -> bool:
	if not _slots.has_slot(cmd.slot):
		return false
	if _slots.kind_of(cmd.slot) != ControllerKinds.LOCAL:
		return false
	if _slots.player_of(cmd.slot) != local_player:
		return false
	_awaiting_local.erase(cmd.slot)
	_processor.submit(cmd)
	return true


## Network entry point. Accepted only if `player` controls the remote slot.
func submit_remote(player: int, cmd: GameCommand) -> bool:
	if not _slots.has_slot(cmd.slot):
		return false
	if _slots.kind_of(cmd.slot) != ControllerKinds.REMOTE:
		return false
	if _slots.player_of(cmd.slot) != player:
		return false
	_processor.submit(cmd)
	return true


## AI entry point: only for the AI's own slot.
func submit_ai(slot: int, cmd: GameCommand) -> bool:
	if cmd.slot != slot or not _slots.has_slot(slot):
		return false
	if _slots.kind_of(slot) != ControllerKinds.AI:
		return false
	_processor.submit(cmd)
	return true


func _on_event(event: GameEvent) -> void:
	if event.type != ControlEvents.DECISION_NEEDED:
		return
	var slot: int = event.payload["slot"]
	if not _slots.has_slot(slot):
		return
	_controllers[_slots.kind_of(slot)].on_decision_needed(slot, self)
