extends GutTest

const SEED: int = 777


func _factory(run_seed: int) -> DebuggableSession:
	return CounterGame.new(run_seed)


func _played() -> CounterGame:
	var g: CounterGame = CounterGame.new(SEED)
	g.run(CounterGame.script(20))
	return g


func test_round_trip_through_bytes() -> void:
	var g: CounterGame = _played()
	var r: SaveResult = ReplayFile.from_bytes(ReplayFile.to_bytes(g))
	assert_true(r.ok)
	assert_eq(r.kind, "replay")
	assert_eq(r.data["seed"], SEED)
	assert_eq(r.data["commands"].size(), 20)
	assert_eq(r.data["final_hash"], g.state_hash())


func test_replay_of_the_test_game_matches() -> void:
	var g: CounterGame = _played()
	var out: Dictionary = ReplayFile.replay(ReplayFile.from_bytes(ReplayFile.to_bytes(g)), _factory)
	assert_true(out["ok"])
	assert_true(out["matches"])
	assert_eq(out["final_hash"], g.state_hash())


func test_tampered_command_does_not_match() -> void:
	var r: SaveResult = ReplayFile.from_bytes(ReplayFile.to_bytes(_played()))
	r.data["commands"][0]["type"] = String(CounterGame.SHUFFLE)
	var out: Dictionary = ReplayFile.replay(ReplayFile.from_bytes(_reencode(r)), _factory)
	assert_true(out["ok"])
	assert_false(out["matches"])


func test_tampered_seed_does_not_match() -> void:
	var r: SaveResult = ReplayFile.from_bytes(ReplayFile.to_bytes(_played()))
	r.data["seed"] = SEED + 1
	var out: Dictionary = ReplayFile.replay(ReplayFile.from_bytes(_reencode(r)), _factory)
	assert_false(out["matches"])


func test_non_replay_save_is_rejected() -> void:
	var other: PackedByteArray = SaveCodec.encode("run", 1, {"seed": 1})
	var r: SaveResult = ReplayFile.from_bytes(other)
	assert_false(r.ok)
	assert_eq(r.error, &"not_replay")
	assert_false(ReplayFile.replay(SaveCodec.decode(other), _factory)["ok"])


func test_bad_shape_is_rejected() -> void:
	var cases: Array[Dictionary] = [
		{},
		{"seed": "1", "commands": [], "final_hash": ""},
		{"seed": 1, "commands": [5], "final_hash": ""},
		{"seed": 1, "commands": [{"type": "x"}], "final_hash": ""},
		{"seed": 1, "commands": [], "final_hash": 3},
	]
	for data: Dictionary in cases:
		var r: SaveResult = ReplayFile.from_bytes(SaveCodec.encode("replay", 1, data))
		assert_eq(r.error, &"bad_replay", str(data))


func test_garbage_bytes_are_rejected() -> void:
	assert_false(ReplayFile.from_bytes(PackedByteArray([1, 2, 3])).ok)


func _reencode(r: SaveResult) -> PackedByteArray:
	return SaveCodec.encode("replay", 1, r.data)
