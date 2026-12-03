extends GutTest

const SCREEN_DIRS: Array[String] = ["res://presentation/screens", "res://presentation/combat"]
const STRINGS_CSV: String = "res://data/localization/strings.csv"
const BUSES: Array[String] = ["Master", "Music", "SFX", "UI"]


func test_every_action_exists_in_the_input_map() -> void:
	for action: StringName in InputActions.all():
		assert_true(InputMap.has_action(action), "missing input action '%s'" % action)
		assert_gt(InputMap.action_get_events(action).size(), 0, "no binding for '%s'" % action)


func test_every_input_map_action_has_a_constant() -> void:
	var known: Array[StringName] = InputActions.all()
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		assert_true(known.has(action), "action '%s' has no constant in input_actions.gd" % action)


func test_audio_buses_exist_and_route_to_master() -> void:
	for bus_name: String in BUSES:
		assert_ne(AudioServer.get_bus_index(bus_name), -1, "missing bus '%s'" % bus_name)
	for bus_name: String in ["Music", "SFX", "UI"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		assert_eq(AudioServer.get_bus_send(idx), &"Master", "%s must send to Master" % bus_name)


func test_percent_to_db() -> void:
	assert_eq(AudioSettings.percent_to_db(0), -80.0)
	assert_almost_eq(AudioSettings.percent_to_db(100), 0.0, 0.001)
	assert_lt(AudioSettings.percent_to_db(50), 0.0)


func test_screen_text_keys_exist_in_string_table() -> void:
	var keys: Dictionary[String, bool] = _csv_keys()
	var found: int = 0
	for screens_dir: String in SCREEN_DIRS:
		var dir: DirAccess = DirAccess.open(screens_dir)
		for file_name: String in dir.get_files():
			if not file_name.ends_with(".tscn"):
				continue
			var text: String = FileAccess.get_file_as_string(screens_dir.path_join(file_name))
			for line: String in text.split("\n"):
				if line.begins_with('text = "'):
					var key: String = line.trim_prefix('text = "').trim_suffix('"')
					found += 1
					assert_true(keys.has(key), "%s: key '%s' not in strings.csv" % [file_name, key])
	assert_gt(found, 0, "no text keys found in screens")


func test_keys_used_in_combat_code_exist_in_string_table() -> void:
	var keys: Dictionary[String, bool] = _csv_keys()
	var pattern: RegEx = RegEx.create_from_string('"((?:UI|EFFECT)_[A-Z_]+)"')
	var dir: DirAccess = DirAccess.open("res://presentation/combat")
	for file_name: String in dir.get_files():
		if not file_name.ends_with(".gd"):
			continue
		var text: String = FileAccess.get_file_as_string(
			"res://presentation/combat".path_join(file_name)
		)
		for m: RegExMatch in pattern.search_all(text):
			assert_true(
				keys.has(m.get_string(1)), "%s: key '%s' missing" % [file_name, m.get_string(1)]
			)


func test_every_test_content_name_and_effect_op_has_a_string() -> void:
	var keys: Dictionary[String, bool] = _csv_keys()
	var reg: ContentRegistry = ContentRegistry.new()
	reg.load_dir("res://data")
	for prefix: StringName in [&"character", &"card", &"enemy"]:
		for def: ContentDef in reg.all_of(prefix):
			assert_true(keys.has(def.name_key()), "missing %s" % def.name_key())
	for op: StringName in EffectLibrary.OPS:
		var key: String = "EFFECT_" + String(op).to_upper()
		assert_true(keys.has(key), "missing %s" % key)


func _csv_keys() -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	var f: FileAccess = FileAccess.open(STRINGS_CSV, FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if not row.is_empty() and not row[0].is_empty():
			out[row[0]] = true
	return out
