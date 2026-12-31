# Arithmetic/logic golden-vector harness — inform7-godot#19 SC-2.
# Tier: pr-validation — per-spec tag: pr-validation-ig19 (code-specific change
# test; runs on demand via the parent rig, never a default run):
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/arithmetic_test.gd
# Vectors assert each of the 13 ArithmeticOps methods' operand → result against
# the exec.c reference semantics (.tools/ref-terp/src/glulxe/exec.c, op_add..
# op_ushiftr cases) — inputs given as unsign-32 values, never edited to make an
# assertion pass.

extends SceneTree

const ArithmeticOps := preload("res://addons/glulxe_gd/vm/ArithmeticOps.gd")

var checks: int = 0
var failures: int = 0


func check(label: String, got: Variant, want: Variant, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: %s (got %s, want %s)" % [label, str(got), str(want)])


func _initialize() -> void:
	var ar: RefCounted = ArithmeticOps.new()

	# SC-2 value vectors — the masked-add/sub/mul/neg/bit group first.
	check("add(0x7FFFFFFF,1) wraps to 0x80000000",
			ar.add(0x7FFFFFFF, 1), 0x80000000, ar.add(0x7FFFFFFF, 1) == 0x80000000)
	check("add(0xFFFFFFFF,1) wraps to 0",
			ar.add(0xFFFFFFFF, 1), 0, ar.add(0xFFFFFFFF, 1) == 0)
	check("add(1,2) == 3", ar.add(1, 2), 3, ar.add(1, 2) == 3)
	check("sub(5,7) masks to 0xFFFFFFFE",
			ar.sub(5, 7), 0xFFFFFFFE, ar.sub(5, 7) == 0xFFFFFFFE)
	check("sub(3,1) == 2", ar.sub(3, 1), 2, ar.sub(3, 1) == 2)
	check("mul(0x10000,0x10000) wraps to 0",
			ar.mul(0x10000, 0x10000), 0, ar.mul(0x10000, 0x10000) == 0)
	check("mul(3,4) == 12", ar.mul(3, 4), 12, ar.mul(3, 4) == 12)
	check("neg(0) == 0", ar.neg(0), 0, ar.neg(0) == 0)
	check("neg(1) == all ones", ar.neg(1), 0xFFFFFFFF, ar.neg(1) == 0xFFFFFFFF)
	check("neg(0x7FFFFFFF) == 0x80000001",
			ar.neg(0x7FFFFFFF), 0x80000001, ar.neg(0x7FFFFFFF) == 0x80000001)
	check("bitand(0xF0F0F0F0,0x0FF00FF0) == 0x00F000F0",
			ar.bitand(0xF0F0F0F0, 0x0FF00FF0), 0x00F000F0,
			ar.bitand(0xF0F0F0F0, 0x0FF00FF0) == 0x00F000F0)
	check("bitor(0xF0F0F0F0,0x0FF00FF0) == 0xFFF0FFF0",
			ar.bitor(0xF0F0F0F0, 0x0FF00FF0), 0xFFF0FFF0,
			ar.bitor(0xF0F0F0F0, 0x0FF00FF0) == 0xFFF0FFF0)
	check("bitxor(0xF0F0F0F0,0x0FF00FF0) == 0xFF00FF00",
			ar.bitxor(0xF0F0F0F0, 0x0FF00FF0), 0xFF00FF00,
			ar.bitxor(0xF0F0F0F0, 0x0FF00FF0) == 0xFF00FF00)
	check("bitnot(0) == all ones", ar.bitnot(0), 0xFFFFFFFF, ar.bitnot(0) == 0xFFFFFFFF)
	check("bitnot(0xFFFFFFFF) == 0",
			ar.bitnot(0xFFFFFFFF), 0, ar.bitnot(0xFFFFFFFF) == 0)

	# SC-2 value vectors — div/mod, all four sign arms (inputs unsign-32).
	check("div(-7,2) == -3 (0xFFFFFFFD)",
			ar.div(0xFFFFFFF9, 2), 0xFFFFFFFD, ar.div(0xFFFFFFF9, 2) == 0xFFFFFFFD)
	check("div(7,-2) == -3 (0xFFFFFFFD)",
			ar.div(7, 0xFFFFFFFE), 0xFFFFFFFD, ar.div(7, 0xFFFFFFFE) == 0xFFFFFFFD)
	check("div(-7,-2) == 3",
			ar.div(0xFFFFFFF9, 0xFFFFFFFE), 3, ar.div(0xFFFFFFF9, 0xFFFFFFFE) == 3)
	check("div(7,2) == 3", ar.div(7, 2), 3, ar.div(7, 2) == 3)
	check("mod(-7,2) == -1 (all ones)",
			ar.mod(0xFFFFFFF9, 2), 0xFFFFFFFF, ar.mod(0xFFFFFFF9, 2) == 0xFFFFFFFF)
	check("mod(7,-2) == 1",
			ar.mod(7, 0xFFFFFFFE), 1, ar.mod(7, 0xFFFFFFFE) == 1)
	check("mod(-7,-2) == -1 (all ones)",
			ar.mod(0xFFFFFFF9, 0xFFFFFFFE), 0xFFFFFFFF,
			ar.mod(0xFFFFFFF9, 0xFFFFFFFE) == 0xFFFFFFFF)
	check("mod(7,2) == 1", ar.mod(7, 2), 1, ar.mod(7, 2) == 1)

	# SC-2 value vectors — shifts in range.
	check("shiftl(1,31) == 0x80000000",
			ar.shiftl(1, 31), 0x80000000, ar.shiftl(1, 31) == 0x80000000)
	check("ushiftr(0x80000000,31) == 1",
			ar.ushiftr(0x80000000, 31), 1, ar.ushiftr(0x80000000, 31) == 1)
	check("ushiftr(0xFFFFFFF9,1) == 0x7FFFFFFC",
			ar.ushiftr(0xFFFFFFF9, 1), 0x7FFFFFFC,
			ar.ushiftr(0xFFFFFFF9, 1) == 0x7FFFFFFC)
	check("sshiftr(0x80000000,1) == 0xC0000000",
			ar.sshiftr(0x80000000, 1), 0xC0000000,
			ar.sshiftr(0x80000000, 1) == 0xC0000000)
	check("sshiftr(0x7FFFFFFF,1) == 0x3FFFFFFF",
			ar.sshiftr(0x7FFFFFFF, 1), 0x3FFFFFFF,
			ar.sshiftr(0x7FFFFFFF, 1) == 0x3FFFFFFF)
	check("sshiftr(0xFFFFFFF9,1) == 0xFFFFFFFC",
			ar.sshiftr(0xFFFFFFF9, 1), 0xFFFFFFFC,
			ar.sshiftr(0xFFFFFFF9, 1) == 0xFFFFFFFC)

	# SC-3 fatal vectors — the four fatal paths raise exactly one fatal with the
	# exact reference string through the fatal signal, never a silently wrong
	# result (exec.c fatal_error strings; the class returns the masked 0 on a
	# raised fatal — the router never stores after a fatal).
	var fatals: Array = []
	ar.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	ar.div(5, 0)
	check("div(x,0) fatal message", fatals, ["Division by zero."],
			fatals == ["Division by zero."])
	check("div(x,0) returned to the caller", 0, 0, ar.div(5, 0) == 0)
	fatals.clear()
	ar.mod(5, 0)
	check("mod(x,0) fatal message", fatals, ["Division by zero doing remainder."],
			fatals == ["Division by zero doing remainder."])
	fatals.clear()
	ar.div(0x80000000, 0xFFFFFFFF)
	check("div(0x80000000,-1) fatal message", fatals, ["Division overflow."],
			fatals == ["Division overflow."])
	fatals.clear()
	ar.mod(0x80000000, 0xFFFFFFFF)
	check("mod(0x80000000,-1) fatal message", fatals,
			["Division overflow doing remainder."],
			fatals == ["Division overflow doing remainder."])
	fatals.clear()
	check("no stray fatals from the value vectors", 0, 0, fatals.is_empty())

	# SC-4 shift-edge vectors — counts < 0 or >= 32 (R-6): shiftl/ushiftr return
	# 0; sshiftr returns the all-ones word when the value's sign bit is set
	# (counts here as unsign-32: -1 arrives as 0xFFFFFFFF, 32 as 32).
	check("shiftl(1,-1) == 0", ar.shiftl(1, 0xFFFFFFFF), 0, ar.shiftl(1, 0xFFFFFFFF) == 0)
	check("shiftl(1,32) == 0", ar.shiftl(1, 32), 0, ar.shiftl(1, 32) == 0)
	check("ushiftr(1,32) == 0", ar.ushiftr(1, 32), 0, ar.ushiftr(1, 32) == 0)
	check("ushiftr(1,-1) == 0", ar.ushiftr(1, 0xFFFFFFFF), 0,
			ar.ushiftr(1, 0xFFFFFFFF) == 0)
	check("sshiftr(0x80000000,32) == all ones", ar.sshiftr(0x80000000, 32), 0xFFFFFFFF,
			ar.sshiftr(0x80000000, 32) == 0xFFFFFFFF)
	check("sshiftr(0x7FFFFFFF,32) == 0", ar.sshiftr(0x7FFFFFFF, 32), 0,
			ar.sshiftr(0x7FFFFFFF, 32) == 0)
	check("sshiftr(0x80000000,-1) == all ones", ar.sshiftr(0x80000000, 0xFFFFFFFF),
			0xFFFFFFFF, ar.sshiftr(0x80000000, 0xFFFFFFFF) == 0xFFFFFFFF)

	if failures == 0:
		print("ArithmeticTest: %d checks passed" % checks)
		quit(0)
	else:
		print("ArithmeticTest: %d/%d checks FAILED" % [failures, checks])
		quit(1)
