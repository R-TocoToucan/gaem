class_name DebugConsole
extends RefCounted
## Console command logic (no UI). Handlers return the text to print.
## Anything that changes game state must submit a GameCommand through the session's processor.

const REPLAY_DIR: String = "user://replays"
const DEFAULT_EVENT_COUNT: int = 20
const NO_SESSION: String = "no session"

## Set by whoever owns a game session.
var session: DebuggableSession = null
## func(seed: int) -> DebuggableSession, used by replay_check.
var session_factory: Callable = Callable()
## func(encounter_id: StringName) -> String, used by `encounter`; set by the combat screen.
var encounter_starter: Callable = Callable()

var _commands: Dictionary[String, Dictionary] = {}
var _store: SaveStore = SaveStore.new(Migrations.new())


func _init() -> void:
	register("help", "list commands", _help)
	register("seed", "print the session seed", _seed)
	register("hash", "print the state hash", _hash)
	register("events", "events [n]: print the last n events", _events)
	register("replay_save", "replay_save <name>: write a replay file", _replay_save)
	register("replay_check", "replay_check <name>: re-run a replay file", _replay_check)
	register(
		"encounter", "encounter <id>: start a new combat (e.g. encounter.sample_hounds)", _encounter
	)


## handler: func(args: PackedStringArray) -> String
func register(command: String, help: String, handler: Callable) -> void:
	assert(not _commands.has(command), "console command already registered: %s" % command)
	_commands[command] = {"help": help, "handler": handler}


static func split_args(line: String) -> PackedStringArray:
	return line.strip_edges().replace("\t", " ").split(" ", false)


## Runs one input line and returns the output text.
func execute(line: String) -> String:
	var parts: PackedStringArray = split_args(line)
	if parts.is_empty():
		return ""
	var command: String = parts[0]
	if not _commands.has(command):
		return "unknown command: %s (try help)" % command
	return _commands[command]["handler"].call(parts.slice(1))


func _help(_args: PackedStringArray) -> String:
	var names: Array = _commands.keys()
	names.sort()
	var lines: PackedStringArray = []
	for command: String in names:
		lines.append("%s - %s" % [command, _commands[command]["help"]])
	return "\n".join(lines)


func _seed(_args: PackedStringArray) -> String:
	return NO_SESSION if session == null else str(session.run_seed())


func _hash(_args: PackedStringArray) -> String:
	return NO_SESSION if session == null else session.state_hash()


func _events(args: PackedStringArray) -> String:
	if session == null:
		return NO_SESSION
	var count: int = DEFAULT_EVENT_COUNT
	if not args.is_empty():
		if not args[0].is_valid_int() or args[0].to_int() < 1:
			return "usage: events [n]"
		count = args[0].to_int()
	var log: EventLog = session.processor().event_log
	var lines: PackedStringArray = []
	for i: int in range(maxi(0, log.size() - count), log.size()):
		var event: GameEvent = log.at(i)
		lines.append("%d %s %s" % [event.seq, event.type, JSON.stringify(event.payload)])
	return "\n".join(lines)


func _encounter(args: PackedStringArray) -> String:
	if not encounter_starter.is_valid():
		return NO_SESSION
	if args.is_empty():
		return "usage: encounter <id>"
	return encounter_starter.call(StringName(args[0]))


func _replay_save(args: PackedStringArray) -> String:
	if session == null:
		return NO_SESSION
	var path: String = _replay_path(args)
	if path.is_empty():
		return "usage: replay_save <name> (letters, digits, _ and -)"
	var err: Error = _store.write(path, ReplayFile.to_bytes(session))
	return "saved %s" % path if err == OK else "write failed (error %d)" % err


func _replay_check(args: PackedStringArray) -> String:
	if not session_factory.is_valid():
		return NO_SESSION
	var path: String = _replay_path(args)
	if path.is_empty():
		return "usage: replay_check <name> (letters, digits, _ and -)"
	var result: SaveResult = ReplayFile.check(_store.read(path))
	if not result.ok:
		return "cannot read %s: %s" % [path, result.error]
	var outcome: Dictionary = ReplayFile.replay(result, session_factory)
	return "hash matches" if outcome["matches"] else "HASH MISMATCH: %s" % outcome["final_hash"]


## Empty when the name is missing or has characters that could leave the replay folder.
func _replay_path(args: PackedStringArray) -> String:
	if args.is_empty():
		return ""
	var name: String = args[0]
	for i: int in name.length():
		var c: String = name[i]
		if not (c.is_valid_identifier() or c == "-" or c.is_valid_int()):
			return ""
	return REPLAY_DIR.path_join(name + ".replay")
