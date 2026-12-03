class_name PlainData
extends RefCounted
## Payload type guard (ADR-001: no floats, no object references).
## Allowed: int, String/StringName, bool, Array, Dictionary (keys: String/StringName/int), nested.


static func is_plain(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_ARRAY:
			for item: Variant in value:
				if not is_plain(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in value:
				var kt: int = typeof(key)
				if kt != TYPE_INT and kt != TYPE_STRING and kt != TYPE_STRING_NAME:
					return false
				if not is_plain(value[key]):
					return false
			return true
		_:
			return false
