class_name SaveStore
extends RefCounted
## The only place that touches save files (ADR-005 section 3). Saves live under user://saves/.

var _migrations: Migrations


func _init(migrations: Migrations) -> void:
	_migrations = migrations


## Writes <path>.tmp, keeps the previous file as <path>.bak, then moves the new file into place.
func write(path: String, bytes: PackedByteArray) -> Error:
	var dir_path: String = path.get_base_dir()
	var make_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if make_err != OK:
		return make_err
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.close()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return DirAccess.get_open_error()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			dir.remove(bak_path.get_file())
		var bak_err: Error = dir.rename(path.get_file(), bak_path.get_file())
		if bak_err != OK:
			return bak_err
	return dir.rename(tmp_path.get_file(), path.get_file())


## Decodes and upgrades <path>. If that fails and <path>.bak exists, tries the backup.
func read(path: String) -> SaveResult:
	var primary: SaveResult = _read_one(path)
	if primary.ok:
		return primary
	var bak_path: String = path + ".bak"
	if FileAccess.file_exists(bak_path):
		var backup: SaveResult = _read_one(bak_path)
		if backup.ok:
			backup.from_backup = true
			return backup
	return primary


func _read_one(path: String) -> SaveResult:
	if not FileAccess.file_exists(path):
		return SaveResult.failure(&"file_missing")
	return _migrations.upgrade(SaveCodec.decode(FileAccess.get_file_as_bytes(path)))
