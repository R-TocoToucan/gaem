extends GutTest

const BIG: int = 6364136223846793005


func _sample() -> Dictionary:
	return {
		"seed": BIG,
		"neg": -BIG,
		"name": &"card.strike",
		"text": "hello",
		"flag": true,
		"list": [1, "two", &"three", [4]],
		"nested": {"a": {"b": 5}},
		7: "int key",
	}


func test_round_trip_keeps_64bit_ints_and_stringnames() -> void:
	var data: Dictionary = _sample()
	var r: SaveResult = SaveCodec.decode(SaveCodec.encode("run", 3, data))
	assert_true(r.ok)
	assert_eq(r.kind, "run")
	assert_eq(r.version, 3)
	assert_eq(r.data["seed"], BIG)
	assert_eq(r.data["neg"], -BIG)
	assert_eq(typeof(r.data["name"]), TYPE_STRING_NAME)
	assert_eq(typeof(r.data["list"][2]), TYPE_STRING_NAME)
	assert_eq(StateHash.of(r.data), StateHash.of(data))


func test_round_trip_keeps_rng_state() -> void:
	var rng: RngService = RngService.new(42)
	rng.stream(RngStreams.COMBAT).next_u32()
	var state: Dictionary = rng.save_state()
	var r: SaveResult = SaveCodec.decode(SaveCodec.encode("rng", 1, state))
	assert_true(r.ok)
	assert_eq(StateHash.of(r.data), StateHash.of(state))
	var restored: RngService = RngService.new(0)
	restored.load_state(r.data)
	assert_eq(
		restored.stream(RngStreams.COMBAT).next_u32(), rng.stream(RngStreams.COMBAT).next_u32()
	)


func test_same_data_in_any_key_order_encodes_to_same_bytes() -> void:
	var a: PackedByteArray = SaveCodec.encode("k", 1, {"x": 1, "y": 2})
	var b: PackedByteArray = SaveCodec.encode("k", 1, {"y": 2, "x": 1})
	assert_eq(a, b)


func test_bad_magic() -> void:
	var bytes: PackedByteArray = SaveCodec.encode("k", 1, {})
	bytes[0] = 0x58
	assert_eq(SaveCodec.decode(bytes).error, &"bad_magic")


func test_bad_header_version() -> void:
	var bytes: PackedByteArray = SaveCodec.encode("k", 1, {})
	bytes.encode_u32(4, 99)
	assert_eq(SaveCodec.decode(bytes).error, &"bad_header_version")


func test_empty_and_short_input() -> void:
	assert_eq(SaveCodec.decode(PackedByteArray()).error, &"truncated")
	assert_eq(SaveCodec.decode(PackedByteArray([1, 2, 3])).error, &"truncated")


func test_truncated_body_returns_error() -> void:
	var bytes: PackedByteArray = SaveCodec.encode("k", 1, _sample())
	var cut: PackedByteArray = bytes.slice(0, bytes.size() - 10)
	var r: SaveResult = SaveCodec.decode(cut)
	assert_false(r.ok)
	var header_only: SaveResult = SaveCodec.decode(bytes.slice(0, SaveCodec.HEADER_SIZE))
	assert_false(header_only.ok)
	# Godot logs these while rejecting the bytes; the codec itself returns an error result.
	assert_engine_error_count(3)


func test_non_plain_payload_returns_error() -> void:
	var evil: Dictionary = {
		"kind": "k", "version": 1, "game_version": "", "data": {"f": 1.5, "v": Vector2(1, 2)}
	}
	var bytes: PackedByteArray = _with_header(var_to_bytes(evil))
	assert_eq(SaveCodec.decode(bytes).error, &"not_plain")


func test_crafted_object_payload_returns_error_and_builds_nothing() -> void:
	var obj: Node = Node.new()
	var evil: Dictionary = {"kind": "k", "version": 1, "game_version": "", "data": {"o": obj}}
	var bytes: PackedByteArray = _with_header(var_to_bytes_with_objects(evil))
	obj.free()
	var r: SaveResult = SaveCodec.decode(bytes)
	assert_false(r.ok)
	assert_engine_error_count(3)


func test_bad_envelope_shapes() -> void:
	var cases: Array = [
		[1, 2, 3],
		{"kind": "k", "version": 1, "data": {}},
		{"kind": 5, "version": 1, "game_version": "", "data": {}},
		{"kind": "k", "version": "1", "game_version": "", "data": {}},
		{"kind": "k", "version": 0, "game_version": "", "data": {}},
		{"kind": "k", "version": 1, "game_version": "", "data": [], "extra": 1},
	]
	for envelope: Variant in cases:
		var r: SaveResult = SaveCodec.decode(_with_header(var_to_bytes(envelope)))
		assert_false(r.ok, str(envelope))


func test_debug_json_is_readable_and_survives_bad_input() -> void:
	var json: String = SaveCodec.to_debug_json(SaveCodec.encode("run", 2, {"a": 1}))
	assert_string_contains(json, '"kind": "run"')
	assert_string_contains(SaveCodec.to_debug_json(PackedByteArray()), "truncated")


func _with_header(body: PackedByteArray) -> PackedByteArray:
	var bytes: PackedByteArray = SaveCodec.encode("k", 1, {}).slice(0, SaveCodec.HEADER_SIZE)
	bytes.append_array(body)
	return bytes
