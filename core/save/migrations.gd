class_name Migrations
extends RefCounted
## Per-kind chains of one-version upgrade steps (ADR-005 section 4).

## kind -> {from_version: Callable}
var _steps: Dictionary[String, Dictionary] = {}


## step: func(data: Dictionary) -> Dictionary, upgrades `from_version` to `from_version + 1`.
func register(kind: String, from_version: int, step: Callable) -> void:
	assert(from_version >= 1, "register: from_version must be >= 1")
	if not _steps.has(kind):
		_steps[kind] = {}
	assert(
		not _steps[kind].has(from_version),
		"migration already registered: %s v%d" % [kind, from_version]
	)
	_steps[kind][from_version] = step


## Highest registered target version, or 1 if the kind has no migrations.
func current_version(kind: String) -> int:
	var highest: int = 1
	if _steps.has(kind):
		for from_version: int in _steps[kind]:
			highest = maxi(highest, from_version + 1)
	return highest


## Applies steps in order up to the current version.
## Errors: newer_version (save is newer than the game), missing_migration, bad_migration_output.
func upgrade(result: SaveResult) -> SaveResult:
	if not result.ok:
		return result
	var current: int = current_version(result.kind)
	if result.version > current:
		return SaveResult.failure(&"newer_version")
	var version: int = result.version
	var data: Dictionary = result.data
	while version < current:
		if not _steps.has(result.kind) or not _steps[result.kind].has(version):
			return SaveResult.failure(&"missing_migration")
		var step: Callable = _steps[result.kind][version]
		var out: Variant = step.call(data)
		if typeof(out) != TYPE_DICTIONARY or not PlainData.is_plain(out):
			return SaveResult.failure(&"bad_migration_output")
		data = out
		version += 1
	var upgraded: SaveResult = SaveResult.success(result.kind, version, data)
	upgraded.from_backup = result.from_backup
	return upgraded
