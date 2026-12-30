class_name GlulxRNG
extends RefCounted
## Seeded PRNG — exact GDScript port of the glulxe RNG section.
## Source of truth: glulxe osdepend.c (MIT) RNG section, lines 230–326, with the
## POSIX native-RNG macro path (fallback block, lines 221–224). The Windows
## rand_s path is NOT ported. Ported verbatim — no algorithmic changes.
## Algorithm: Glulx-spec-pinned xoshiro128** (4x32-bit, output rotl(s1*5,7)*9),
## seeded by SplitMix32. All arithmetic masked & 0xFFFFFFFF (GDScript ints are
## signed 64-bit; C arithmetic here is mod 2^32).

const MASK: int = 0xFFFFFFFF
const GOLDEN: int = 0x9E3779B9
const MIX1: int = 0x85EBCA6B
const MIX2: int = 0xC2B2AE35

## C statics: xo_table (all zeros), use_native (== true).
var xo_table: Array[int] = [0, 0, 0, 0]
var use_native: bool = true


func set_seed(seed: int) -> void:
	if seed == 0:
		use_native = true
		# C: seed = (glui32)time(NULL) — low 32 bits of unix seconds.
		seed = int(Time.get_unix_time_from_system()) & MASK
	else:
		use_native = false
	seed = seed & MASK
	xo_seed_random(seed)


func next_u32() -> int:
	# Both C branches call xo_random() on the POSIX path; use_native does not
	# select a different engine.
	return xo_random()


func get_detstate() -> Dictionary:
	# Copy semantics: callers cannot mutate state through the table.
	return {"use_native": use_native, "table": xo_table.duplicate()}


func set_detstate(flag: bool, table: Array) -> void:
	# C sets the flag unconditionally, even when the table size is wrong, and
	# is silent on malformed input.
	use_native = flag
	if table.size() == 4:
		xo_seed_random_4(table)
	# Wrong size: leave xo_table unchanged, silently.


func xo_seed_random_4(words: Array) -> void:
	# Raw 4-word state load.
	for i in range(4):
		xo_table[i] = int(words[i]) & MASK


func xo_seed_random(seed: int) -> void:
	# SplitMix32 expansion into s0..s3, in order.
	for i in range(4):
		seed = (seed + GOLDEN) & MASK
		var s: int = seed
		s = (s ^ (s >> 15)) & MASK
		s = (s * MIX1) & MASK
		s = (s ^ (s >> 13)) & MASK
		s = (s * MIX2) & MASK
		s = (s ^ (s >> 16)) & MASK
		xo_table[i] = s


func xo_random() -> int:
	# xoshiro128** step, in this exact order (scaffold §3).
	var s0: int = xo_table[0]
	var s1: int = xo_table[1]
	var s2: int = xo_table[2]
	var s3: int = xo_table[3]

	var t1x5: int = (s1 * 5) & MASK
	var result: int = ((((t1x5 << 7) | (t1x5 >> 25)) & MASK) * 9) & MASK
	var t1s9: int = (s1 << 9) & MASK
	s2 ^= s0
	s3 ^= s1
	s1 ^= s2
	s0 ^= s3
	s2 ^= t1s9
	s3 = ((s3 << 11) | (s3 >> 21)) & MASK

	xo_table[0] = s0
	xo_table[1] = s1
	xo_table[2] = s2
	xo_table[3] = s3
	return result
