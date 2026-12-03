extends Node
## Autoload `Loc`: string-table lookup, {placeholder} filling, Korean particle selection.

## Particle placeholder -> [form after a final consonant, form after a vowel, form when unknown].
const PARTICLES: Dictionary[String, Array] = {
	"을": ["을", "를", "을(를)"],
	"이": ["이", "가", "이(가)"],
	"은": ["은", "는", "은(는)"],
	"으로": ["으로", "로", "(으)로"],
}
const HANGUL_FIRST: int = 0xAC00
const HANGUL_LAST: int = 0xD7A3
const JONG_RIEUL: int = 8
## Digits whose Korean reading ends in a consonant.
const DIGITS_WITH_FINAL: String = "013678"
## Digits (1, 7, 8: il, chil, pal) ending in ㄹ.
const DIGITS_RIEUL: String = "178"

var _warned: Dictionary[String, bool] = {}


## Translates `key`, then fills `{name}` and `{name:particle}` from `args`.
func text(key: String, args: Dictionary = {}) -> String:
	var translated: String = String(TranslationServer.translate(key))
	if translated == key and not key.is_empty() and not _warned.has(key):
		_warned[key] = true
		push_warning("Loc: missing string key '%s'" % key)
	if args.is_empty():
		return translated
	return _fill(translated, args)


## Particle form for `particle` ("을", "이", "은", "으로") after `word`.
func particle(word: String, particle_name: String) -> String:
	var forms: Array = PARTICLES[particle_name]
	var state: int = _final_state(word)
	if state == 0:
		return forms[2]
	if particle_name == "으로" and state == 2:
		return forms[1]
	return forms[0] if state > 0 else forms[1]


## 1 = final consonant, -1 = none, 2 = final ㄹ (consonant), 0 = unknown (not Hangul or digit).
func _final_state(word: String) -> int:
	if word.is_empty():
		return 0
	var ch: String = word.substr(word.length() - 1, 1)
	var code: int = ch.unicode_at(0)
	if code >= HANGUL_FIRST and code <= HANGUL_LAST:
		var jong: int = (code - HANGUL_FIRST) % 28
		if jong == 0:
			return -1
		return 2 if jong == JONG_RIEUL else 1
	if DIGITS_WITH_FINAL.contains(ch):
		return 2 if DIGITS_RIEUL.contains(ch) else 1
	if "2459".contains(ch):
		return -1
	return 0


func _fill(template: String, args: Dictionary) -> String:
	var out: String = ""
	var pos: int = 0
	while pos < template.length():
		var open: int = template.find("{", pos)
		var close: int = template.find("}", open + 1) if open >= 0 else -1
		if open < 0 or close < 0:
			break
		out += template.substr(pos, open - pos)
		var token: String = template.substr(open + 1, close - open - 1)
		var parts: PackedStringArray = token.split(":", true, 1)
		var arg_name: String = parts[0]
		if args.has(arg_name):
			var value: String = _value_text(args[arg_name])
			out += value
			if parts.size() > 1 and PARTICLES.has(parts[1]):
				out += particle(value, parts[1])
		else:
			push_warning("Loc: no value for placeholder '%s'" % arg_name)
			out += "{%s}" % token
		pos = close + 1
	return out + template.substr(pos)


func _value_text(value: Variant) -> String:
	if value is StringName and _is_content_id(value):
		var def: ContentDef = ContentDef.new()
		def.id = value
		return text(def.name_key())
	return str(value)


## True for IDs like card.knight_strike (^[a-z]+\.[a-z0-9_]+$, ADR-002).
func _is_content_id(value: StringName) -> bool:
	var parts: PackedStringArray = String(value).split(".")
	if parts.size() != 2 or parts[0].is_empty():
		return false
	for i: int in parts[0].length():
		var c: int = parts[0].unicode_at(i)
		if c < 97 or c > 122:
			return false
	return ContentDef.is_token(parts[1])
