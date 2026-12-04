class_name ContentDef
extends Resource
## Base of every piece of game content (ADR-002). Stored as a .tres file under data/.
## Numeric fields in subclasses are int only (ADR-001).

## Fixed ID in the form "<type>.<name>", e.g. card.knight_strike. Never changes once merged.
@export var id: StringName = &""
## Free-form filter tags (e.g. starter, boss). Lowercase letters, digits, underscore.
@export var tags: Array[StringName] = []


## "card" for CardDef, etc. Overridden by each subclass.
func type_prefix() -> StringName:
	return &""


## String-table key for the display name: card.knight_strike -> CARD_KNIGHT_STRIKE_NAME.
func name_key() -> String:
	return name_key_of(id)


## Subclass hook: every problem found, empty if valid. Subclasses call super() and append.
func validate(_registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = []
	for tag: StringName in tags:
		if not is_token(String(tag)):
			problems.append("tag '%s' must match [a-z0-9_]+" % tag)
	return problems


## True for a non-empty string of a-z, 0-9, underscore (^[a-z0-9_]+$).
static func is_token(text: String) -> bool:
	if text.is_empty():
		return false
	for i: int in text.length():
		var c: int = text.unicode_at(i)
		var ok: bool = (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95
		if not ok:
			return false
	return true


## True for IDs like card.knight_strike (^[a-z]+\.[a-z0-9_]+$, ADR-002).
static func is_id(value: StringName) -> bool:
	var parts: PackedStringArray = String(value).split(".")
	if parts.size() != 2 or parts[0].is_empty():
		return false
	for i: int in parts[0].length():
		var c: int = parts[0].unicode_at(i)
		if c < 97 or c > 122:
			return false
	return is_token(parts[1])


## String-table key for the display name of `id`: card.knight_strike -> CARD_KNIGHT_STRIKE_NAME.
static func name_key_of(id: StringName) -> String:
	return String(id).replace(".", "_").to_upper() + "_NAME"


## Empty string if `value` is a valid ID of type `prefix`, else the problem.
static func id_problem(value: StringName, prefix: StringName) -> String:
	if not is_id(value):
		return "id '%s' must look like <type>.<name> with [a-z] type and [a-z0-9_] name" % value
	var type_part: String = String(value).split(".")[0]
	if StringName(type_part) != prefix:
		return "id '%s' has type '%s' but this definition is '%s'" % [value, type_part, prefix]
	return ""
