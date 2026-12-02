extends GutTest

const REFERENCE: Array[int] = [
	0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e
]


func _draw(s: RngStream, n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in n:
		out.append(s.next_u32())
	return out


func test_matches_pcg_reference_sequence() -> void:
	var s: RngStream = RngStream.new(42, 54)
	assert_eq(_draw(s, 6), REFERENCE)


func test_same_seed_same_sequence_different_seed_differs() -> void:
	var a: Array[int] = _draw(RngService.new(1234).stream(RngStreams.COMBAT), 20)
	var b: Array[int] = _draw(RngService.new(1234).stream(RngStreams.COMBAT), 20)
	var c: Array[int] = _draw(RngService.new(1235).stream(RngStreams.COMBAT), 20)
	assert_eq(a, b)
	assert_ne(a, c)


func test_streams_are_independent() -> void:
	var quiet: RngService = RngService.new(7)
	var expected: Array[int] = _draw(quiet.stream(RngStreams.REWARD), 10)

	var busy: RngService = RngService.new(7)
	_draw(busy.stream(RngStreams.COMBAT), 1000)
	assert_eq(_draw(busy.stream(RngStreams.REWARD), 10), expected)
	assert_ne(_draw(busy.stream(RngStreams.MAP), 10), expected)


func test_stream_creation_order_does_not_matter() -> void:
	var fwd: RngService = RngService.new(99)
	var f1: Array[int] = _draw(fwd.stream(1), 8)
	var f3: Array[int] = _draw(fwd.stream(3), 8)
	var rev: RngService = RngService.new(99)
	var r3: Array[int] = _draw(rev.stream(3), 8)
	var r1: Array[int] = _draw(rev.stream(1), 8)
	assert_eq(f1, r1)
	assert_eq(f3, r3)


func test_stream_save_and_restore() -> void:
	var s: RngStream = RngStream.new(5, 6)
	_draw(s, 13)
	var saved: Dictionary = s.get_state()
	var first: Array[int] = _draw(s, 10)
	s.set_state(saved)
	assert_eq(_draw(s, 10), first)


func test_service_save_and_restore() -> void:
	var svc: RngService = RngService.new(2024)
	_draw(svc.stream(RngStreams.MAP), 5)
	_draw(svc.stream(RngStreams.COMBAT), 9)
	var saved: Dictionary = svc.save_state()
	assert_eq(saved["version"], 1)
	var map_next: Array[int] = _draw(svc.stream(RngStreams.MAP), 10)
	var combat_next: Array[int] = _draw(svc.stream(RngStreams.COMBAT), 10)

	# Same service object, restored in place.
	svc.load_state(saved)
	assert_eq(_draw(svc.stream(RngStreams.MAP), 10), map_next)
	assert_eq(_draw(svc.stream(RngStreams.COMBAT), 10), combat_next)

	# Fresh service built from the save.
	var other: RngService = RngService.new(0)
	other.load_state(saved)
	assert_eq(_draw(other.stream(RngStreams.MAP), 10), map_next)
	assert_eq(_draw(other.stream(RngStreams.COMBAT), 10), combat_next)


func test_range_int_inclusive_bounds_and_no_overflow() -> void:
	var s: RngStream = RngStream.new(3, 3)
	var seen_lo: bool = false
	var seen_hi: bool = false
	for i: int in 10000:
		var v: int = s.range_int(-2, 3)
		assert_between(v, -2, 3)
		seen_lo = seen_lo or v == -2
		seen_hi = seen_hi or v == 3
	assert_true(seen_lo, "lower bound reached")
	assert_true(seen_hi, "upper bound reached")
	assert_eq(s.range_int(4, 4), 4)


func test_weighted_index_skips_zero_and_tracks_ratio() -> void:
	var s: RngStream = RngStream.new(11, 2)
	var weights: PackedInt64Array = PackedInt64Array([1, 0, 3])
	var counts: Array[int] = [0, 0, 0]
	for i: int in 8000:
		counts[s.weighted_index(weights)] += 1
	assert_eq(counts[1], 0)
	# Expected 2000 / 6000; tolerance 5% of the sample (400). The seed is fixed, so this never flakes.
	assert_almost_eq(counts[0], 2000, 400)
	assert_almost_eq(counts[2], 6000, 400)


func test_chance_extremes_and_ratio() -> void:
	var s: RngStream = RngStream.new(8, 8)
	for i: int in 100:
		assert_false(s.chance(0, 5))
		assert_true(s.chance(5, 5))
	var hits: int = 0
	for i: int in 4000:
		if s.chance(1, 4):
			hits += 1
	assert_almost_eq(hits, 1000, 200)


func test_shuffle_keeps_elements_and_is_repeatable() -> void:
	var a: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9]
	var b: Array = a.duplicate()
	RngService.new(31).stream(RngStreams.SHUFFLE).shuffle(a)
	RngService.new(31).stream(RngStreams.SHUFFLE).shuffle(b)
	assert_eq(a, b)
	var sorted_a: Array = a.duplicate()
	sorted_a.sort()
	assert_eq(sorted_a, [1, 2, 3, 4, 5, 6, 7, 8, 9])
	assert_ne(a, [1, 2, 3, 4, 5, 6, 7, 8, 9], "9 elements should move for this seed")

# Invalid-argument failures (lo > hi, size <= 0, den <= 0, zero or negative weights) are plain
# assert() calls. GUT cannot catch a failed assert in a headless run, so they are not tested here.
