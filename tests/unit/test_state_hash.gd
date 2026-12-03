extends GutTest


func test_key_order_does_not_matter() -> void:
	var a: Dictionary = {"x": 1, "y": 2, "z": 3}
	var b: Dictionary = {"z": 3, "x": 1, "y": 2}
	assert_eq(StateHash.of(a), StateHash.of(b))


func test_nested_dictionaries_are_canonicalized() -> void:
	var a: Dictionary = {"outer": {"p": 1, "q": [{"m": 1, "n": 2}]}, "k": true}
	var b: Dictionary = {"k": true, "outer": {"q": [{"n": 2, "m": 1}], "p": 1}}
	assert_eq(StateHash.of(a), StateHash.of(b))


func test_different_values_differ() -> void:
	assert_ne(StateHash.of({"a": 1}), StateHash.of({"a": 2}))
	assert_ne(StateHash.of([1, 2]), StateHash.of([2, 1]))


func test_types_matter() -> void:
	assert_ne(StateHash.of({"a": 1}), StateHash.of({"a": "1"}))
	assert_ne(StateHash.of({"a": "x"}), StateHash.of({"a": &"x"}))
	assert_ne(StateHash.of({1: "v"}), StateHash.of({"1": "v"}))


func test_typed_and_untyped_arrays_hash_the_same() -> void:
	var typed: Array[int] = [1, 2, 3]
	var untyped: Array = [1, 2, 3]
	assert_eq(StateHash.of(typed), StateHash.of(untyped))


func test_result_is_sha256_hex() -> void:
	var h: String = StateHash.of({})
	assert_eq(h.length(), 64)
	assert_eq(h, StateHash.of({}))


func test_non_plain_values_are_detected_before_hashing() -> void:
	# StateHash.of asserts on these inputs (GUT cannot catch an assert, so check the guard it uses).
	assert_false(PlainData.is_plain({"f": 1}.merged({"g": 1.5})))
	assert_false(PlainData.is_plain([Vector2.ZERO]))
	assert_true(PlainData.is_plain({"a": [1, &"b", {2: true}]}))
