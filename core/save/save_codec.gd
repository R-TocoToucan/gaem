class_name SaveCodec
extends RefCounted
## Save bytes: header + var_to_bytes(envelope) (ADR-005 section 2).
## Header: magic "GAEM" (4 bytes), header format version (u32, little endian).
## Envelope: {kind, version, game_version, data}. Loading uses bytes_to_var only (no objects).

const MAGIC: PackedByteArray = [0x47, 0x41, 0x45, 0x4D]
const HEADER_VERSION: int = 1
const HEADER_SIZE: int = 8
const ENVELOPE_KEYS: Array[String] = ["kind", "version", "game_version", "data"]


static func encode(
	kind: String, version: int, data: Dictionary, game_version: String = ""
) -> PackedByteArray:
	assert(PlainData.is_plain(data), "SaveCodec.encode: data must be plain data")
	assert(version >= 1, "SaveCodec.encode: version must be >= 1")
	var header: PackedByteArray = MAGIC.duplicate()
	header.resize(HEADER_SIZE)
	header.encode_u32(4, HEADER_VERSION)
	var envelope: Dictionary = {
		"kind": kind, "version": version, "game_version": game_version, "data": data
	}
	header.append_array(var_to_bytes(StateHash.canonical(envelope)))
	return header


## Never asserts on bad input; returns a failed SaveResult instead.
static func decode(bytes: PackedByteArray) -> SaveResult:
	if bytes.size() < HEADER_SIZE:
		return SaveResult.failure(&"truncated")
	if bytes.slice(0, 4) != MAGIC:
		return SaveResult.failure(&"bad_magic")
	if bytes.decode_u32(4) != HEADER_VERSION:
		return SaveResult.failure(&"bad_header_version")
	var envelope: Variant = bytes_to_var(bytes.slice(HEADER_SIZE))
	if typeof(envelope) != TYPE_DICTIONARY:
		return SaveResult.failure(&"bad_envelope")
	if not PlainData.is_plain(envelope):
		return SaveResult.failure(&"not_plain")
	var env: Dictionary = envelope
	if env.size() != ENVELOPE_KEYS.size():
		return SaveResult.failure(&"bad_envelope")
	for key: String in ENVELOPE_KEYS:
		if not env.has(key):
			return SaveResult.failure(&"bad_envelope")
	var ok_types: bool = (
		typeof(env["kind"]) == TYPE_STRING
		and typeof(env["version"]) == TYPE_INT
		and typeof(env["game_version"]) == TYPE_STRING
		and typeof(env["data"]) == TYPE_DICTIONARY
	)
	if not ok_types or env["version"] < 1:
		return SaveResult.failure(&"bad_envelope")
	return SaveResult.success(env["kind"], env["version"], env["data"])


## Readable dump for inspection only. Never read back (JSON turns integers into floats).
static func to_debug_json(bytes: PackedByteArray) -> String:
	var r: SaveResult = decode(bytes)
	if not r.ok:
		return JSON.stringify({"error": String(r.error)}, "  ")
	return JSON.stringify({"kind": r.kind, "version": r.version, "data": r.data}, "  ")
