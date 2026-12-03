class_name ReplayFile
extends RefCounted
## "Seed + external commands + final hash": re-run it to reproduce a session exactly.

const KIND: String = "replay"
const VERSION: int = 1


static func to_bytes(session: DebuggableSession) -> PackedByteArray:
	var data: Dictionary = {
		"seed": session.run_seed(),
		"commands": session.processor().command_log.external_to_array(),
		"final_hash": session.state_hash(),
	}
	return SaveCodec.encode(KIND, VERSION, data)


## Decodes and checks the shape. Errors: not_replay, bad_replay, plus the codec's own.
static func from_bytes(bytes: PackedByteArray) -> SaveResult:
	return check(SaveCodec.decode(bytes))


## Same shape check for a result that came from somewhere else (e.g. SaveStore.read).
static func check(result: SaveResult) -> SaveResult:
	if not result.ok:
		return result
	if result.kind != KIND:
		return SaveResult.failure(&"not_replay")
	var d: Dictionary = result.data
	var shaped: bool = (
		result.version == VERSION
		and typeof(d.get("seed")) == TYPE_INT
		and typeof(d.get("commands")) == TYPE_ARRAY
		and typeof(d.get("final_hash")) == TYPE_STRING
	)
	if shaped:
		for cmd: Variant in d["commands"]:
			if typeof(cmd) != TYPE_DICTIONARY or not _is_command(cmd):
				shaped = false
				break
	if not shaped:
		return SaveResult.failure(&"bad_replay")
	return result


## factory: func(seed: int) -> DebuggableSession, a fresh session.
## `matches` is false when the same input produced a different final state.
static func replay(result: SaveResult, factory: Callable) -> Dictionary:
	var checked: SaveResult = check(result)
	if not checked.ok:
		return {"ok": false, "final_hash": "", "matches": false}
	var session: DebuggableSession = factory.call(checked.data["seed"])
	var proc: CommandProcessor = session.processor()
	for d: Dictionary in checked.data["commands"]:
		proc.submit(GameCommand.from_dict(d))
		proc.process_pending()
	var final_hash: String = session.state_hash()
	return {
		"ok": true, "final_hash": final_hash, "matches": final_hash == checked.data["final_hash"]
	}


static func _is_command(d: Dictionary) -> bool:
	return (
		typeof(d.get("type")) == TYPE_STRING
		and typeof(d.get("slot")) == TYPE_INT
		and typeof(d.get("payload")) == TYPE_DICTIONARY
	)
