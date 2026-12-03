extends GutTest
## CI replay-hash gate (ADR-001 section 5): run, save/load, and replay all reach the same state.

const SEED: int = 20260312
const N: int = 60


func _fresh() -> CounterGame:
	return CounterGame.new(SEED)


func test_run_save_load_and_replay_reach_the_same_hash() -> void:
	var cmds: Array[GameCommand] = CounterGame.script(N)

	# 1. Straight run.
	var a: CounterGame = _fresh()
	a.run(cmds)
	var hash_a: String = a.state_hash()

	# 2. Run half, save to bytes, load into a fresh game, run the rest.
	var half: CounterGame = _fresh()
	half.run(cmds.slice(0, N / 2))
	var bytes: PackedByteArray = SaveCodec.encode(CounterGame.KIND, 1, half.to_dict())
	var loaded: SaveResult = SaveCodec.decode(bytes)
	assert_true(loaded.ok)
	var b: CounterGame = CounterGame.new(0)
	b.from_dict(loaded.data)
	b.run(cmds.slice(N / 2))
	var hash_b: String = b.state_hash()

	# 3. Replay the first run's external commands into a fresh game.
	var c: CounterGame = _fresh()
	c.replay(a.proc.command_log.external_to_array())
	var hash_c: String = c.state_hash()

	assert_eq(hash_b, hash_a, "save/load run differs from straight run")
	assert_eq(hash_c, hash_a, "replay differs from straight run")


func test_state_actually_changes_and_depends_on_seed() -> void:
	var cmds: Array[GameCommand] = CounterGame.script(10)
	var a: CounterGame = _fresh()
	var before: String = a.state_hash()
	a.run(cmds)
	assert_ne(a.state_hash(), before)
	var other: CounterGame = CounterGame.new(SEED + 1)
	other.run(cmds)
	assert_ne(other.state_hash(), a.state_hash())
	assert_eq(a.proc.command_log.size(), 10)
	assert_eq(a.proc.event_log.size(), 10)


func test_loaded_game_continues_logs_without_gaps() -> void:
	var cmds: Array[GameCommand] = CounterGame.script(12)
	var half: CounterGame = _fresh()
	half.run(cmds.slice(0, 6))
	var b: CounterGame = CounterGame.new(0)
	b.from_dict(SaveCodec.decode(SaveCodec.encode("k", 1, half.to_dict())).data)
	b.run(cmds.slice(6))
	assert_eq(b.proc.command_log.size(), 12)
	assert_eq(b.proc.event_log.size(), 12)
	assert_eq(b.proc.event_log.at(11).seq, 11)
