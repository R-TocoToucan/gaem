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
	return _key_base() + "_NAME"


func desc_key() -> String:
	return _key_base() + "_DESC"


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


## Empty string if `value` is a valid ID of type `prefix` (^[a-z]+\.[a-z0-9_]+$), else the problem.
static func id_problem(value: StringName, prefix: StringName) -> String:
	var parts: PackedStringArray = String(value).split(".")
	if parts.size() != 2:
		return "id '%s' must look like <type>.<name>" % value
	var type_part: String = parts[0]
	var name_part: String = parts[1]
	if type_part.is_empty():
		return "id '%s' has an empty type part" % value
	for i: int in type_part.length():
		var c: int = type_part.unicode_at(i)
		if c < 97 or c > 122:
			return "id '%s': type part must be lowercase letters" % value
	if not is_token(name_part):
		return "id '%s': name part must match [a-z0-9_]+" % value
	if StringName(type_part) != prefix:
		return "id '%s' has type '%s' but this definition is '%s'" % [value, type_part, prefix]
	return ""


func _key_base() -> String:
	return String(id).replace(".", "_").to_upper()
