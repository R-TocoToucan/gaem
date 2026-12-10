extends GutTest

const DIR: String = "user://replays"
const NAME: String = "unit_test_replay"

var _console: DebugConsole


func before_each() -> void:
	_console = DebugConsole.new()
	_clean()


func after_each() -> void:
	_clean()


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = DIR.path_join(NAME + ".replay" + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _session() -> CounterGame:
	var g: CounterGame = CounterGame.new(99)
	g.run(CounterGame.script(5))
	return g


func test_split_args() -> void:
	assert_eq(DebugConsole.split_args("  events   3 "), PackedStringArray(["events", "3"]))
	assert_eq(DebugConsole.split_args("a\tb"), PackedStringArray(["a", "b"]))
	assert_eq(DebugConsole.split_args("   "), PackedStringArray())


func test_empty_line_prints_nothing() -> void:
	assert_eq(_console.execute("   "), "")


func test_unknown_command_message() -> void:
	assert_eq(_console.execute("frobnicate 1"), "unknown command: frobnicate (try help)")


func test_help_lists_registered_commands() -> void:
	_console.register("zap", "zap things", func(_a: PackedStringArray) -> String: return "")
	var text: String = _console.execute("help")
	for name: String in ["help", "seed", "hash", "events", "replay_save", "replay_check", "zap"]:
		assert_string_contains(text, name)
	assert_string_contains(text, "zap - zap things")


func test_registered_handler_receives_args() -> void:
	_console.register("echo", "", func(a: PackedStringArray) -> String: return ",".join(a))
	assert_eq(_console.execute("echo x  y"), "x,y")


func test_session_commands_say_no_session_without_one() -> void:
	for line: String in ["seed", "hash", "events", "replay_save a", "replay_check a"]:
		assert_eq(_console.execute(line), "no session", line)


func test_seed_and_hash_with_a_session() -> void:
	var g: CounterGame = _session()
	_console.session = g
	assert_eq(_console.execute("seed"), "99")
	assert_eq(_console.execute("hash"), g.state_hash())


func test_events_prints_the_last_n() -> void:
	var g: CounterGame = _session()
	_console.session = g
	var lines: PackedStringArray = _console.execute("events 2").split("\n")
	assert_eq(lines.size(), 2)
	assert_true(lines[0].begins_with("3 "))
	assert_true(lines[1].begins_with("4 "))
	assert_eq(_console.execute("events").split("\n").size(), 5)
	assert_eq(_console.execute("events 0"), "usage: events [n]")
	assert_eq(_console.execute("events x"), "usage: events [n]")


func test_replay_save_then_check() -> void:
	_console.session = _session()
	_console.session_factory = func(s: int) -> DebuggableSession: return CounterGame.new(s)
	assert_string_contains(_console.execute("replay_save " + NAME), "saved")
	assert_true(FileAccess.file_exists(DIR.path_join(NAME + ".replay")))
	assert_eq(_console.execute("replay_check " + NAME), "hash matches")


func test_replay_check_reports_mismatch_and_missing_file() -> void:
	_console.session = _session()
	# A factory that builds the game with the wrong seed makes the replay diverge.
	_console.session_factory = func(s: int) -> DebuggableSession: return CounterGame.new(s + 1)
	_console.execute("replay_save " + NAME)
	assert_string_contains(_console.execute("replay_check " + NAME), "HASH MISMATCH")
	assert_string_contains(_console.execute("replay_check no_such_file"), "cannot read")


func test_replay_names_cannot_leave_the_folder() -> void:
	_console.session = _session()
	_console.session_factory = func(s: int) -> DebuggableSession: return CounterGame.new(s)
	assert_string_contains(_console.execute("replay_save ../evil"), "usage")
	assert_string_contains(_console.execute("replay_save a/b"), "usage")
	assert_string_contains(_console.execute("replay_check"), "usage")


func test_encounter_command_passes_the_id_to_the_starter() -> void:
	assert_eq(_console.execute("encounter x"), "no session")
	_console.encounter_starter = func(id: StringName) -> String: return "started %s" % id
	assert_eq(
		_console.execute("encounter encounter.sample_hounds"), "started encounter.sample_hounds"
	)
	assert_eq(_console.execute("encounter"), "usage: encounter <id>")
