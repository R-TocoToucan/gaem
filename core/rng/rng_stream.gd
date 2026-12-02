class_name RngStream
extends RefCounted
## One independent random stream: PCG32 (XSH-RR, 64-bit state, 32-bit output), integers only.
## Not Godot's RandomNumberGenerator, so the sequence never depends on the engine version.

const MULT: int = 6364136223846793005
const MASK32: int = 0xFFFFFFFF
const MAX_SPAN: int = 0x100000000
const MASK46: int = 0x3FFFFFFFFFFF

var _state: int = 0
var _inc: int = 0


func _init(initstate: int = 0, initseq: int = 0) -> void:
	seed_stream(initstate, initseq)


## Reset to the start of the sequence for (initstate, initseq).
func seed_stream(initstate: int, initseq: int) -> void:
	_state = 0
	_inc = (initseq << 1) | 1
	_step()
	_state += initstate
	_step()


## 0 <= result < 2^32.
func next_u32() -> int:
	var old: int = _state
	_step()
	# Logical shifts: >> sign-extends on negative values, so mask the extended bits off.
	var xorshifted: int = ((((old >> 18) & MASK46) ^ old) >> 27) & MASK32
	var rot: int = (old >> 59) & 31
	return ((xorshifted >> rot) | (xorshifted << ((32 - rot) & 31))) & MASK32


## lo <= result <= hi, unbiased (rejection sampling). Span must be at most 2^32.
func range_int(lo: int, hi: int) -> int:
	assert(lo <= hi, "range_int: lo must be <= hi")
	return lo + _below(hi - lo + 1)


## True with probability num/den. Always consumes one draw.
func chance(num: int, den: int) -> bool:
	assert(den > 0, "chance: den must be > 0")
	assert(num >= 0, "chance: num must be >= 0")
	return _below(den) < num


## 0 <= result < size.
func pick_index(size: int) -> int:
	assert(size > 0, "pick_index: size must be > 0")
	return _below(size)


## Index chosen in proportion to integer weights. Zero weights are never chosen.
func weighted_index(weights: PackedInt64Array) -> int:
	var total: int = 0
	for w: int in weights:
		assert(w >= 0, "weighted_index: negative weight")
		total += w
	assert(total > 0, "weighted_index: total weight must be > 0")
	var r: int = _below(total)
	for i: int in weights.size():
		if r < weights[i]:
			return i
		r -= weights[i]
	assert(false, "weighted_index: unreachable")
	return -1


## In-place Fisher-Yates shuffle.
func shuffle(items: Array) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = _below(i + 1)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp


func get_state() -> Dictionary:
	return {"state": _state, "inc": _inc}


func set_state(d: Dictionary) -> void:
	assert(d.has("state") and d.has("inc"), "set_state: missing keys")
	_state = d["state"]
	_inc = d["inc"]


func _step() -> void:
	# 64-bit multiply wraps on overflow (ADR-001 section 2).
	_state = _state * MULT + _inc


## Uniform in [0, span), 1 <= span <= 2^32. Rejects the biased low part.
func _below(span: int) -> int:
	assert(span >= 1 and span <= MAX_SPAN, "span out of range")
	if span == MAX_SPAN:
		return next_u32()
	var threshold: int = (MAX_SPAN - span) % span
	var r: int = next_u32()
	while r < threshold:
		r = next_u32()
	return r % span
