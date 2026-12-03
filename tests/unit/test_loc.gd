extends GutTest

const LocScript: GDScript = preload("res://app/loc.gd")

var _loc: Node
var _translation: Translation


func before_each() -> void:
	_loc = LocScript.new()
	_translation = Translation.new()
	_translation.locale = "ko"
	_translation.add_message("TEST_PLAIN", "그냥 문장")
	_translation.add_message("TEST_HIT", "{target:을} 공격한다. 피해 {amount}")
	_translation.add_message("CARD_KNIGHT_STRIKE_NAME", "기사의 일격")
	_translation.add_message("CARD_SHIELD_NAME", "방패")
	_translation.add_message("TEST_USE", "{card:으로} 막는다")
	TranslationServer.add_translation(_translation)
	TranslationServer.set_locale("ko")


func after_each() -> void:
	TranslationServer.remove_translation(_translation)
	_loc.free()


func test_plain_key_is_translated() -> void:
	assert_eq(_loc.text("TEST_PLAIN"), "그냥 문장")


func test_placeholders_are_filled() -> void:
	assert_eq(_loc.text("TEST_HIT", {"target": "슬라임", "amount": 5}), "슬라임을 공격한다. 피해 5")


func test_content_id_is_replaced_by_content_name() -> void:
	assert_eq(_loc.text("TEST_USE", {"card": &"card.knight_strike"}), "기사의 일격으로 막는다")
	assert_eq(_loc.text("TEST_USE", {"card": &"card.shield"}), "방패로 막는다")


func test_plain_string_is_not_treated_as_content_id() -> void:
	assert_eq(_loc.text("TEST_USE", {"card": "card.shield"}), "card.shield(으)로 막는다")


func test_particle_after_hangul_with_and_without_final_consonant() -> void:
	assert_eq(_loc.particle("책", "을"), "을")
	assert_eq(_loc.particle("사과", "을"), "를")
	assert_eq(_loc.particle("책", "이"), "이")
	assert_eq(_loc.particle("사과", "이"), "가")
	assert_eq(_loc.particle("책", "은"), "은")
	assert_eq(_loc.particle("사과", "은"), "는")
	assert_eq(_loc.particle("책", "으로"), "으로")
	assert_eq(_loc.particle("사과", "으로"), "로")


func test_final_rieul_takes_ro() -> void:
	assert_eq(_loc.particle("칼", "으로"), "로")
	assert_eq(_loc.particle("칼", "을"), "을")


func test_digits_follow_korean_reading() -> void:
	for d: String in ["0", "3", "6"]:
		assert_eq(_loc.particle(d, "을"), "을", d)
		assert_eq(_loc.particle(d, "으로"), "으로", d)
	for d: String in ["1", "7", "8"]:
		assert_eq(_loc.particle(d, "을"), "을", d)
		assert_eq(_loc.particle(d, "으로"), "로", d)
	for d: String in ["2", "4", "5", "9"]:
		assert_eq(_loc.particle(d, "을"), "를", d)
		assert_eq(_loc.particle(d, "으로"), "로", d)


func test_other_characters_write_both_forms() -> void:
	assert_eq(_loc.particle("Slime", "을"), "을(를)")
	assert_eq(_loc.particle("Slime", "이"), "이(가)")
	assert_eq(_loc.particle("Slime", "은"), "은(는)")
	assert_eq(_loc.particle("Slime", "으로"), "(으)로")
	assert_eq(_loc.particle("★", "을"), "을(를)")


func test_particle_uses_the_last_character_of_the_inserted_text() -> void:
	assert_eq(_loc.text("TEST_HIT", {"target": "HP 3", "amount": 1}), "HP 3을 공격한다. 피해 1")


func test_missing_key_returns_the_key() -> void:
	assert_eq(_loc.text("NO_SUCH_KEY"), "NO_SUCH_KEY")
	assert_eq(_loc.text("NO_SUCH_KEY"), "NO_SUCH_KEY")
