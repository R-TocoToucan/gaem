class_name ContentRegistry
extends RefCounted
## Loads every ContentDef .tres under a folder, indexes it by ID, and reports every problem (ADR-002).
## File access happens only in load_dir() and its two helpers; everything else uses loaded objects.

const RETIRED_FILE: String = "retired_ids.txt"

## One entry per added definition (duplicates included): {"def": ContentDef, "source": String}.
var _entries: Array[Dictionary] = []
var _by_id: Dictionary[StringName, ContentDef] = {}
var _retired: Dictionary[StringName, bool] = {}
var _load_failures: Array[String] = []


## Loads all content under `root` (e.g. "res://data") plus `<root>/retired_ids.txt` if present.
## Paths are sorted before loading, so the result never depends on directory listing order.
func load_dir(root: String) -> void:
	var paths: Array[String] = []
	_collect_tres(root, paths)
	paths.sort()
	for path: String in paths:
		var res: Resource = load(path)
		if res == null:
			_load_failures.append(path)
		elif res is ContentDef:
			add(res, path)
	_read_retired(root.path_join(RETIRED_FILE))


## Registers one definition. `source` is its file path, if it came from a file.
func add(def: ContentDef, source: String = "") -> void:
	assert(def != null, "add: def is null")
	_entries.append({"def": def, "source": source})
	if not _by_id.has(def.id):
		_by_id[def.id] = def


func add_retired(id: StringName) -> void:
	_retired[id] = true


func is_retired(id: StringName) -> bool:
	return _retired.has(id)


func has(id: StringName) -> bool:
	return _by_id.has(id)


func get_def(id: StringName) -> ContentDef:
	assert(_by_id.has(id), "get_def: unknown id '%s'" % id)
	return _by_id[id]


## All definitions of one type (e.g. &"card"), sorted by ID.
func all_of(prefix: StringName) -> Array[ContentDef]:
	# Sort as String: StringName's < is not alphabetical, so sorting StringNames directly is unstable.
	var ids: Array[String] = []
	for id: StringName in _by_id:
		ids.append(String(id))
	ids.sort()
	var out: Array[ContentDef] = []
	for id_text: String in ids:
		var def: ContentDef = _by_id[StringName(id_text)]
		if def.type_prefix() == prefix:
			out.append(def)
	return out


## Every problem, as "<file or id>: <problem>". Empty if the content is valid.
func validate() -> Array[String]:
	var problems: Array[String] = []
	for path: String in _load_failures:
		problems.append("%s: failed to load" % path)

	var counts: Dictionary[StringName, int] = {}
	for entry: Dictionary in _entries:
		var def: ContentDef = entry["def"]
		counts[def.id] = counts.get(def.id, 0) + 1

	for entry: Dictionary in _entries:
		var def: ContentDef = entry["def"]
		var source: String = entry["source"]
		var label: String = source
		if label.is_empty():
			label = String(def.id) if def.id != &"" else "<unnamed %s>" % def.type_prefix()

		var id_issue: String = ContentDef.id_problem(def.id, def.type_prefix())
		if not id_issue.is_empty():
			problems.append("%s: %s" % [label, id_issue])
		elif not source.is_empty():
			var expected: String = String(def.id).split(".")[1]
			if source.get_file().get_basename() != expected:
				problems.append(
					"%s: file name must be '%s.tres' to match id '%s'" % [label, expected, def.id]
				)
		if counts[def.id] > 1:
			problems.append("%s: duplicate id '%s'" % [label, def.id])
		if _retired.has(def.id):
			problems.append("%s: id '%s' is retired and must not be reused" % [label, def.id])
		for problem: String in def.validate(self):
			problems.append("%s: %s" % [label, problem])
	return problems


func _collect_tres(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	assert(dir != null, "load_dir: cannot open '%s'" % dir_path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		var name_no_remap: String = file_name.trim_suffix(".remap")
		if name_no_remap.ends_with(".tres"):
			out.append(dir_path.path_join(name_no_remap))
	for sub: String in dir.get_directories():
		_collect_tres(dir_path.path_join(sub), out)


## One ID per line; text after '#' is a comment; blank lines ignored. Missing file = no retired IDs.
func _read_retired(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	for raw: String in FileAccess.get_file_as_string(path).split("\n"):
		var line: String = raw.split("#")[0].strip_edges()
		if not line.is_empty():
			add_retired(StringName(line))
