class_name RngService
extends RefCounted
## Run seed -> independent RngStream per purpose (see RngStreams). Saves and restores all of them.

const SAVE_VERSION: int = 1

var _seed: int = 0
var _streams: Dictionary[int, RngStream] = {}


func _init(run_seed: int) -> void:
	_seed = run_seed


## Stream for `id`, created on first request. Same seed + id gives the same sequence in any order.
func stream(id: int) -> RngStream:
	assert(id >= 1, "stream id must be >= 1")
	if not _streams.has(id):
		_streams[id] = RngStream.new(_seed, id)
	return _streams[id]


func save_state() -> Dictionary:
	var ids: Array = _streams.keys()
	ids.sort()
	var list: Array[Dictionary] = []
	for id: int in ids:
		var s: Dictionary = _streams[id].get_state()
		list.append({"id": id, "state": s["state"], "inc": s["inc"]})
	return {"version": SAVE_VERSION, "seed": _seed, "streams": list}


## Restores in place: stream objects already handed out stay valid.
## Streams missing from the save go back to their start for the saved seed.
func load_state(d: Dictionary) -> void:
	assert(d.get("version", 0) == SAVE_VERSION, "load_state: unsupported version")
	_seed = d["seed"]
	var saved: Dictionary[int, Dictionary] = {}
	for entry: Dictionary in d["streams"]:
		saved[entry["id"]] = entry
	for id: int in _streams.keys():
		if not saved.has(id):
			_streams[id].seed_stream(_seed, id)
	for id: int in saved.keys():
		stream(id).set_state(saved[id])
