extends GutTest


func _v1_to_v2(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	out["gold"] = out.get("coins", 0)
	out.erase("coins")
	return out


func _v2_to_v3(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	out["gold"] = int(out["gold"]) * 10
	return out


func _bad_step(_d: Dictionary) -> Dictionary:
	return {"f": 1.5}


func _result(kind: String, version: int, data: Dictionary) -> SaveResult:
	return SaveCodec.decode(SaveCodec.encode(kind, version, data))


func test_current_version_defaults_to_one() -> void:
	assert_eq(Migrations.new().current_version("run"), 1)


func test_v1_to_v3_runs_both_steps_in_order() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 2, _v2_to_v3)
	m.register("run", 1, _v1_to_v2)
	assert_eq(m.current_version("run"), 3)
	var up: SaveResult = m.upgrade(_result("run", 1, {"coins": 4}))
	assert_true(up.ok)
	assert_eq(up.version, 3)
	assert_eq(up.data, {"gold": 40})


func test_partial_chain_starts_at_saved_version() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, _v1_to_v2)
	m.register("run", 2, _v2_to_v3)
	var up: SaveResult = m.upgrade(_result("run", 2, {"gold": 5}))
	assert_eq(up.version, 3)
	assert_eq(up.data, {"gold": 50})


func test_current_version_save_is_unchanged() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, _v1_to_v2)
	var up: SaveResult = m.upgrade(_result("run", 2, {"gold": 5}))
	assert_true(up.ok)
	assert_eq(up.data, {"gold": 5})


func test_missing_step_is_an_error() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 2, _v2_to_v3)
	var up: SaveResult = m.upgrade(_result("run", 1, {}))
	assert_false(up.ok)
	assert_eq(up.error, &"missing_migration")


func test_newer_version_is_refused() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, _v1_to_v2)
	var up: SaveResult = m.upgrade(_result("run", 5, {}))
	assert_false(up.ok)
	assert_eq(up.error, &"newer_version")


func test_kinds_are_independent() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, _v1_to_v2)
	assert_eq(m.current_version("meta"), 1)
	assert_true(m.upgrade(_result("meta", 1, {})).ok)


func test_non_plain_step_output_is_an_error() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, _bad_step)
	assert_eq(m.upgrade(_result("run", 1, {})).error, &"bad_migration_output")


func test_failed_input_passes_through() -> void:
	var failed: SaveResult = SaveResult.failure(&"bad_magic")
	assert_eq(Migrations.new().upgrade(failed).error, &"bad_magic")
