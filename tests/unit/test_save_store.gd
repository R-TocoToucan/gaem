extends GutTest

const DIR: String = "user://test_saves"

var _store: SaveStore
var _path: String


func before_each() -> void:
	_clean()
	_path = DIR.path_join("run.sav")
	_store = SaveStore.new(Migrations.new())


func after_each() -> void:
	_clean()


func _clean() -> void:
	var dir: DirAccess = DirAccess.open(DIR)
	if dir == null:
		return
	for f: String in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(DIR)


func _bytes(n: int) -> PackedByteArray:
	return SaveCodec.encode("run", 1, {"n": n})


func test_write_then_read() -> void:
	assert_eq(_store.write(_path, _bytes(1)), OK)
	var r: SaveResult = _store.read(_path)
	assert_true(r.ok)
	assert_eq(r.data["n"], 1)
	assert_false(r.from_backup)
	assert_false(FileAccess.file_exists(_path + ".tmp"))


func test_second_write_keeps_first_as_bak() -> void:
	_store.write(_path, _bytes(1))
	assert_false(FileAccess.file_exists(_path + ".bak"))
	_store.write(_path, _bytes(2))
	assert_eq(FileAccess.get_file_as_bytes(_path + ".bak"), _bytes(1))
	assert_eq(_store.read(_path).data["n"], 2)
	_store.write(_path, _bytes(3))
	assert_eq(FileAccess.get_file_as_bytes(_path + ".bak"), _bytes(2))


func test_corrupt_main_falls_back_to_bak() -> void:
	_store.write(_path, _bytes(1))
	_store.write(_path, _bytes(2))
	var f: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	var r: SaveResult = _store.read(_path)
	assert_true(r.ok)
	assert_true(r.from_backup)
	assert_eq(r.data["n"], 1)


func test_missing_main_uses_bak() -> void:
	_store.write(_path, _bytes(1))
	_store.write(_path, _bytes(2))
	DirAccess.remove_absolute(_path)
	var r: SaveResult = _store.read(_path)
	assert_true(r.ok)
	assert_true(r.from_backup)


func test_nothing_there_is_an_error() -> void:
	var r: SaveResult = _store.read(_path)
	assert_false(r.ok)
	assert_eq(r.error, &"file_missing")


func test_both_corrupt_returns_main_error() -> void:
	_store.write(_path, _bytes(1))
	_store.write(_path, _bytes(2))
	for p: String in [_path, _path + ".bak"]:
		var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
		f.store_string("garbage!!")
		f.close()
	var r: SaveResult = _store.read(_path)
	assert_false(r.ok)
	assert_eq(r.error, &"bad_magic")


func test_read_upgrades_through_migrations() -> void:
	var m: Migrations = Migrations.new()
	m.register("run", 1, func(d: Dictionary) -> Dictionary: return {"n": d["n"] + 100})
	var store: SaveStore = SaveStore.new(m)
	store.write(_path, _bytes(1))
	var r: SaveResult = store.read(_path)
	assert_eq(r.version, 2)
	assert_eq(r.data["n"], 101)
