# RNG golden-vector harness — GlulxRNG (issue #11).
# Tier: harness (test-discipline mark-on-creation). Runs on demand via the
# parent rig, never a default-suite run:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd
# Vectors are extracted constants from a compiled upstream C extraction of
# glulxe osdepend.c RNG section (scaffold docs/spec/glulx-rng.md §6) — never
# edited to make an assertion pass.

extends SceneTree

const GlulxRNG := preload("res://addons/glulxe_gd/vm/GlulxRNG.gd")
const MASK: int = 0xFFFFFFFF

## scaffold §6 — 16 consecutive next_u32() values per seed.
const GOLDEN_STREAMS := {
	1: [
		0x443636e7, 0x4ce753de, 0xd9a8ad4a, 0x2550aade, 0xd5910424, 0x05f46eb6,
		0x7db5cafa, 0x28bf8c15, 0xef7f9583, 0x3dbb643c, 0x35cf826b, 0xf3bf9030,
		0xb5b27aae, 0x9085e8d7, 0xfb797a74, 0xe23f5105,
	],
	2: [
		0x58234d59, 0x38326fab, 0xa869b277, 0xdc1da3e0, 0xc642d569, 0xd84ea08a,
		0xa8a516c5, 0x9732649c, 0x3002bd7a, 0xeb3a1636, 0xef8fe1de, 0x3199ab55,
		0x9fbd35b0, 0x672b0c34, 0x395ba9ad, 0x677e680d,
	],
	42: [
		0xd1801309, 0x900e347e, 0x6cbee4c2, 0xe9ee8a5b, 0x709909a5, 0x4a88ebbb,
		0x4f033f3d, 0xc96647ec, 0x61663901, 0xe86453e7, 0x66646cae, 0x4e95b112,
		0x098ade71, 0xfa23108f, 0xa71f62a8, 0xce36672d,
	],
	12345: [
		0x7ae3a926, 0x9b13cc03, 0x24852372, 0xf3170055, 0xf1d3131f, 0xe54e9f02,
		0xc91ef642, 0x3c30036b, 0x401c8200, 0xe1a3d5ae, 0x39814d4c, 0xe3f530b6,
		0x30586393, 0x82a8bd8e, 0x412f2fef, 0x46b47bd9,
	],
	0xDEADBEEF: [
		0x4e30a7be, 0x28469351, 0xa81c23fb, 0x474e6bff, 0xad78f0bd, 0xda2c056b,
		0x04e8afa7, 0x5e27e093, 0xe45a0bf8, 0xc58557e2, 0x4110b22c, 0x4e4fa505,
		0x6065eba7, 0x32bc1aed, 0x660f9773, 0xabb25a2a,
	],
	0xFFFFFFFF: [
		0x96cc60bc, 0x08367171, 0x74a85ef8, 0x18494b04, 0x76738da0, 0xfda11098,
		0xbefd5939, 0x8bcc9c27, 0x78fff5a4, 0xb6766501, 0xcca46d81, 0xaeda7744,
		0x66a3a35f, 0x575dccf4, 0x19c9f63b, 0xd7a18088,
	],
	0x7FFFFFFF: [
		0xead663b6, 0xa8d3619a, 0xf5f24173, 0x3a094e55, 0xe5661231, 0xa97fa0ec,
		0x27a89bd3, 0xb7c26412, 0xd6c98568, 0x889c9db7, 0x4640f2f4, 0xb1656c68,
		0x5b92fad3, 0x0189b36d, 0xe8361c90, 0x99dc0a0d,
	],
}

var checks: int = 0
var failures: int = 0


func check(label: String, got: Variant, want: Variant, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: %s (got %s, want %s)" % [label, str(got), str(want)])


func seq_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if int(a[i]) != int(b[i]):
			return false
	return true


func _initialize() -> void:
	var rng: RefCounted = GlulxRNG.new()

	# 1. Golden streams — 7 seeds x 16 draws (7 checks).
	for seed: int in GOLDEN_STREAMS:
		rng.set_seed(seed)
		var seq: Array = []
		for i in range(16):
			seq.append(rng.next_u32())
		check(
			"golden stream seed %s" % seed,
			seq,
			GOLDEN_STREAMS[seed],
			seq_equal(seq, GOLDEN_STREAMS[seed]),
		)

	# 2. Reseed reproducibility (2 checks).
	rng.set_seed(5)
	var t1: Array = [rng.next_u32(), rng.next_u32(), rng.next_u32()]
	rng.set_seed(5)
	var t2: Array = [rng.next_u32(), rng.next_u32(), rng.next_u32()]
	var want_triple: Array = [0x9eec3204, 0xe169c216, 0x07877a4b]
	check("reseed identity", t1, t2, seq_equal(t1, t2))
	check("seed-5 triple", t1, want_triple, seq_equal(t1, want_triple))

	# 3. State after 10 draws, seed 42 (2 checks).
	rng.set_seed(42)
	for i in range(10):
		rng.next_u32()
	var d10: Dictionary = rng.get_detstate()
	check("seed-42 use_native", d10["use_native"], false, d10["use_native"] == false)
	check(
		"seed-42 table after 10",
		d10["table"],
		[0x4d80db0a, 0xe5f92c49, 0xcf1dc369, 0xfc7d2fe8],
		seq_equal(d10["table"], [0x4d80db0a, 0xe5f92c49, 0xcf1dc369, 0xfc7d2fe8]),
	)

	# 4. Detstate at 0 draws, seed 7 (2 checks).
	rng.set_seed(7)
	var d7: Dictionary = rng.get_detstate()
	check("seed-7 use_native", d7["use_native"], false, d7["use_native"] == false)
	check(
		"seed-7 table at 0",
		d7["table"],
		[0x43c86665, 0x419df187, 0x54c1e0f0, 0xaceebb58],
		seq_equal(d7["table"], [0x43c86665, 0x419df187, 0x54c1e0f0, 0xaceebb58]),
	)

	# 5. Raw 4-word restore (1 check).
	rng.set_detstate(false, [0x01234567, 0x89ABCDEF, 0xFEDCBA98, 0x76543210])
	var rst: Array = []
	for i in range(8):
		rst.append(rng.next_u32())
	check(
		"raw restore next 8",
		rst,
		[0x99998498, 0x6666695f, 0xcce4f862, 0xc6698edf, 0x95259c18, 0xd659c6f7, 0xe0450a43, 0xddef3452],
		seq_equal(rst, [0x99998498, 0x6666695f, 0xcce4f862, 0xc6698edf, 0x95259c18, 0xd659c6f7, 0xe0450a43, 0xddef3452]),
	)

	# 6. Wrong-size detstate: flag flips, table untouched (2 checks).
	rng.set_seed(9)
	rng.set_detstate(true, [0x11111111, 0x22222222, 0x33333333])
	var d9: Dictionary = rng.get_detstate()
	check("wrong-size flag set", d9["use_native"], true, d9["use_native"] == true)
	var w9: Array = []
	for i in range(4):
		w9.append(rng.next_u32())
	check(
		"wrong-size table untouched",
		w9,
		[0x198b5699, 0x5b68c045, 0xbf49dbaf, 0x24221a6f],
		seq_equal(w9, [0x198b5699, 0x5b68c045, 0xbf49dbaf, 0x24221a6f]),
	)

	# 7. Seed 0 — time-seeded native branch (2 checks, nondeterministic value).
	rng.set_seed(0)
	var d0: Dictionary = rng.get_detstate()
	check("seed-0 use_native", d0["use_native"], true, d0["use_native"] == true)
	var v0: int = rng.next_u32()
	check("seed-0 range", v0, "0..0xFFFFFFFF", v0 >= 0 and v0 <= MASK)

	# 8. Range discipline — seed 123, 1000 draws (1 check).
	rng.set_seed(123)
	var in_range: bool = true
	for i in range(1000):
		var v: int = rng.next_u32()
		if v < 0 or v > MASK:
			in_range = false
			break
	check("1000-draw range discipline", "all draws", "in 0..0xFFFFFFFF", in_range)

	# 9. Fresh instance — C statics (2 checks).
	var fresh: RefCounted = GlulxRNG.new()
	var df: Dictionary = fresh.get_detstate()
	check("fresh use_native", df["use_native"], true, df["use_native"] == true)
	check("fresh zero table", df["table"], [0, 0, 0, 0], seq_equal(df["table"], [0, 0, 0, 0]))

	# 10. Copy semantics (1 check).
	var c1: Dictionary = rng.get_detstate()
	var c2: Dictionary = rng.get_detstate()
	c1["table"][0] = 0xdeadbeef
	c2["table"][0] = 0xdeadbeef
	var c3: Dictionary = rng.get_detstate()
	check("get_detstate copy", c3["table"][0], rng.xo_table[0], c3["table"][0] == rng.xo_table[0])

	# 11. Distinct streams (1 check).
	var distinct: bool = not seq_equal(GOLDEN_STREAMS[1], GOLDEN_STREAMS[2])
	check("seed-1 vs seed-2 streams distinct", "distinct", "different sequences", distinct)

	# Summary contract (scaffold §7).
	if failures == 0:
		print("RngTest: %d checks passed" % checks)
		quit(0)
	else:
		print("RngTest: %d/%d checks FAILED" % [failures, checks])
		quit(1)
