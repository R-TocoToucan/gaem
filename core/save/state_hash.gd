class_name StateHash
extends RefCounted
## SHA-256 fingerprint of plain data (ADR-005 section 5). Dictionary key order does not matter;
## values and types do (1 and "1" differ, String and StringName differ).


## SHA-256 hex of the canonicalized value.
static func of(value: Variant) -> String:
	assert(PlainData.is_plain(value), "StateHash.of: value must be plain data")
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes(canonical(value)))
	return ctx.finish().hex_encode()


## Copy of `value` with every dictionary rebuilt in sorted key order (and arrays untyped), so equal
## data always serializes to the same bytes. Keys sort by their text, then by type.
static func canonical(value: Variant) -> Variant:
	match typeof(value):
		TYPE_ARRAY:
			var arr: Array = []
			for item: Variant in value:
				arr.append(canonical(item))
			return arr
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			keys.sort_custom(_key_before)
			var out: Dictionary = {}
			for key: Variant in keys:
				out[key] = canonical(value[key])
			return out
		_:
			return value


static func _key_before(a: Variant, b: Variant) -> bool:
	var ta: String = str(a)
	var tb: String = str(b)
	if ta != tb:
		return ta < tb
	return typeof(a) < typeof(b)
