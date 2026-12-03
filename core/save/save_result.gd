class_name SaveResult
extends RefCounted
## Outcome of decoding, upgrading, or reading a save. `error` is empty when `ok`.

var ok: bool = false
var error: StringName = &""
var kind: String = ""
var version: int = 0
var data: Dictionary = {}
## True when the main file failed and the .bak file was used instead.
var from_backup: bool = false


static func failure(reason: StringName) -> SaveResult:
	var r: SaveResult = SaveResult.new()
	r.error = reason
	return r


static func success(p_kind: String, p_version: int, p_data: Dictionary) -> SaveResult:
	var r: SaveResult = SaveResult.new()
	r.ok = true
	r.kind = p_kind
	r.version = p_version
	r.data = p_data
	return r
