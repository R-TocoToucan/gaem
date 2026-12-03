class_name CounterGame
extends DebuggableSession
## Test-only game (state-serialization spec 2.6): real RngService + CommandProcessor and a few ints.

const ADD: StringName = &"game.add"
const SHUFFLE: StringName = &"game.shuffle"
const KIND: String = "counter_game"

var proc: CommandProcessor = CommandProcessor.new()
var rng: RngService
var total: int = 0
var items: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
var _seed: int = 0


func _init(run_seed: int) -> void:
	_seed = run_seed
	rng = RngService.new(run_seed)
	proc.register(ADD, _add)
	proc.register(SHUFFLE, _shuffle)


## Commands for a run of `n` steps: every third one shuffles, the rest add.
static func script(n: int) -> Array[GameCommand]:
	var out: Array[GameCommand] = []
	for i: int in n:
		out.append(GameCommand.new(SHUFFLE if i % 3 == 2 else ADD, i % 3, {}))
	return out


func run(cmds: Array[GameCommand]) -> void:
	for cmd: GameCommand in cmds:
		proc.submit(cmd)
		proc.process_pending()


## Feeds recorded commands (CommandLog.external_to_array output).
func replay(recorded: Array[Dictionary]) -> void:
	var cmds: Array[GameCommand] = []
	for d: Dictionary in recorded:
		cmds.append(GameCommand.from_dict(d))
	run(cmds)


func to_dict() -> Dictionary:
	return {
		"total": total,
		"items": items.duplicate(),
		"rng": rng.save_state(),
		"commands": proc.command_log.to_dict(),
		"events": proc.event_log.to_array(),
	}


func from_dict(d: Dictionary) -> void:
	total = d["total"]
	items.assign(d["items"])
	_seed = d["rng"]["seed"]
	rng.load_state(d["rng"])
	proc.command_log.load_dict(d["commands"])
	proc.event_log.load_array(d["events"])


func run_seed() -> int:
	return _seed


func processor() -> CommandProcessor:
	return proc


func state_hash() -> String:
	return StateHash.of(to_dict())


func _add(_cmd: GameCommand, ctx: CommandContext) -> void:
	var amount: int = rng.stream(RngStreams.COMBAT).range_int(1, 100)
	total += amount
	ctx.emit_event(&"game.added", {"amount": amount, "total": total})


func _shuffle(_cmd: GameCommand, ctx: CommandContext) -> void:
	rng.stream(RngStreams.SHUFFLE).shuffle(items)
	ctx.emit_event(&"game.shuffled", {"order": items.duplicate()})
