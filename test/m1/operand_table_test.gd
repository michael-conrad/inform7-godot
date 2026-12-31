# Operand-table golden comparison — inform7-godot#18 SC-4.
# Tier: pr-validation — per-spec tag: pr-validation-ig18 (code-specific change
# test for the M1 seams unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/operand_table_test.gd
# GOLDEN_TABLE is an extracted constant from a compiled upstream C extraction of
# glulxe operand.c lookup_operandlist (150 opcodes; modeform_Load = 1, modeform_Store
# = 2; FLOAT_SUPPORT/DOUBLE_SUPPORT guards as operand.c carries them), run one-shot
# against the pinned reference build tree. Every opcode row is (opcode →
# [num_ops, arg_size, per-operand modeforms]) — never edited to make an assertion
# pass. Reference ground: reference/upstream/operand.c (vendored verbatim, sha256
# 73246073d2cb831f5ba354edc8070d806274c3d9e3ff59e18e4cc517ba9f157f).

extends SceneTree

const OperandTable := preload("res://addons/glulxe_gd/vm/OperandTable.gd")

## (opcode -> [num_ops, arg_size, modeform...]) — extracted from a compiled upstream
## C extraction of operand.c lookup_operandlist (one-shot scratch generator; see the
## header and reference/upstream/README.md).
const GOLDEN_TABLE := {
	0x0: [0, 4, []],
	0x10: [3, 4, [1, 1, 2]],
	0x11: [3, 4, [1, 1, 2]],
	0x12: [3, 4, [1, 1, 2]],
	0x13: [3, 4, [1, 1, 2]],
	0x14: [3, 4, [1, 1, 2]],
	0x15: [2, 4, [1, 2]],
	0x18: [3, 4, [1, 1, 2]],
	0x19: [3, 4, [1, 1, 2]],
	0x1A: [3, 4, [1, 1, 2]],
	0x1B: [2, 4, [1, 2]],
	0x1C: [3, 4, [1, 1, 2]],
	0x1D: [3, 4, [1, 1, 2]],
	0x1E: [3, 4, [1, 1, 2]],
	0x20: [1, 4, [1]],
	0x22: [2, 4, [1, 1]],
	0x23: [2, 4, [1, 1]],
	0x24: [3, 4, [1, 1, 1]],
	0x25: [3, 4, [1, 1, 1]],
	0x26: [3, 4, [1, 1, 1]],
	0x27: [3, 4, [1, 1, 1]],
	0x28: [3, 4, [1, 1, 1]],
	0x29: [3, 4, [1, 1, 1]],
	0x2A: [3, 4, [1, 1, 1]],
	0x2B: [3, 4, [1, 1, 1]],
	0x2C: [3, 4, [1, 1, 1]],
	0x2D: [3, 4, [1, 1, 1]],
	0x30: [3, 4, [1, 1, 2]],
	0x31: [1, 4, [1]],
	0x32: [2, 4, [2, 1]],
	0x33: [2, 4, [1, 1]],
	0x34: [2, 4, [1, 1]],
	0x40: [2, 4, [1, 2]],
	0x41: [2, 2, [1, 2]],
	0x42: [2, 1, [1, 2]],
	0x44: [2, 4, [1, 2]],
	0x45: [2, 4, [1, 2]],
	0x48: [3, 4, [1, 1, 2]],
	0x49: [3, 4, [1, 1, 2]],
	0x4A: [3, 4, [1, 1, 2]],
	0x4B: [3, 4, [1, 1, 2]],
	0x4C: [3, 4, [1, 1, 1]],
	0x4D: [3, 4, [1, 1, 1]],
	0x4E: [3, 4, [1, 1, 1]],
	0x4F: [3, 4, [1, 1, 1]],
	0x50: [1, 4, [2]],
	0x51: [2, 4, [1, 2]],
	0x52: [0, 4, []],
	0x53: [2, 4, [1, 1]],
	0x54: [1, 4, [1]],
	0x70: [1, 4, [1]],
	0x71: [1, 4, [1]],
	0x72: [1, 4, [1]],
	0x73: [1, 4, [1]],
	0x100: [3, 4, [1, 1, 2]],
	0x101: [1, 4, [1]],
	0x102: [1, 4, [2]],
	0x103: [2, 4, [1, 2]],
	0x104: [1, 4, [1]],
	0x110: [2, 4, [1, 2]],
	0x111: [1, 4, [1]],
	0x120: [0, 4, []],
	0x121: [1, 4, [2]],
	0x122: [0, 4, []],
	0x123: [2, 4, [1, 2]],
	0x124: [2, 4, [1, 2]],
	0x125: [1, 4, [2]],
	0x126: [1, 4, [2]],
	0x127: [2, 4, [1, 1]],
	0x128: [1, 4, [2]],
	0x129: [0, 4, []],
	0x130: [3, 4, [1, 1, 2]],
	0x140: [1, 4, [2]],
	0x141: [1, 4, [1]],
	0x148: [2, 4, [2, 2]],
	0x149: [2, 4, [1, 1]],
	0x150: [8, 4, [1, 1, 1, 1, 1, 1, 1, 2]],
	0x151: [8, 4, [1, 1, 1, 1, 1, 1, 1, 2]],
	0x152: [7, 4, [1, 1, 1, 1, 1, 1, 2]],
	0x160: [2, 4, [1, 2]],
	0x161: [3, 4, [1, 1, 2]],
	0x162: [4, 4, [1, 1, 1, 2]],
	0x163: [5, 4, [1, 1, 1, 1, 2]],
	0x170: [2, 4, [1, 1]],
	0x171: [3, 4, [1, 1, 1]],
	0x178: [2, 4, [1, 2]],
	0x179: [1, 4, [1]],
	0x180: [2, 4, [1, 1]],
	0x181: [2, 4, [1, 1]],
	0x190: [2, 4, [1, 2]],
	0x191: [2, 4, [1, 2]],
	0x192: [2, 4, [1, 2]],
	0x198: [2, 4, [1, 2]],
	0x199: [2, 4, [1, 2]],
	0x1A0: [3, 4, [1, 1, 2]],
	0x1A1: [3, 4, [1, 1, 2]],
	0x1A2: [3, 4, [1, 1, 2]],
	0x1A3: [3, 4, [1, 1, 2]],
	0x1A4: [4, 4, [1, 1, 2, 2]],
	0x1A8: [2, 4, [1, 2]],
	0x1A9: [2, 4, [1, 2]],
	0x1AA: [2, 4, [1, 2]],
	0x1AB: [3, 4, [1, 1, 2]],
	0x1B0: [2, 4, [1, 2]],
	0x1B1: [2, 4, [1, 2]],
	0x1B2: [2, 4, [1, 2]],
	0x1B3: [2, 4, [1, 2]],
	0x1B4: [2, 4, [1, 2]],
	0x1B5: [2, 4, [1, 2]],
	0x1B6: [3, 4, [1, 1, 2]],
	0x1C0: [4, 4, [1, 1, 1, 1]],
	0x1C1: [4, 4, [1, 1, 1, 1]],
	0x1C2: [3, 4, [1, 1, 1]],
	0x1C3: [3, 4, [1, 1, 1]],
	0x1C4: [3, 4, [1, 1, 1]],
	0x1C5: [3, 4, [1, 1, 1]],
	0x1C8: [2, 4, [1, 1]],
	0x1C9: [2, 4, [1, 1]],
	0x200: [3, 4, [1, 2, 2]],
	0x201: [3, 4, [1, 1, 2]],
	0x202: [3, 4, [1, 1, 2]],
	0x203: [3, 4, [1, 2, 2]],
	0x204: [3, 4, [1, 1, 2]],
	0x208: [4, 4, [1, 1, 2, 2]],
	0x209: [4, 4, [1, 1, 2, 2]],
	0x210: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x211: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x212: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x213: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x214: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x215: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x218: [4, 4, [1, 1, 2, 2]],
	0x219: [4, 4, [1, 1, 2, 2]],
	0x21A: [4, 4, [1, 1, 2, 2]],
	0x21B: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x220: [4, 4, [1, 1, 2, 2]],
	0x221: [4, 4, [1, 1, 2, 2]],
	0x222: [4, 4, [1, 1, 2, 2]],
	0x223: [4, 4, [1, 1, 2, 2]],
	0x224: [4, 4, [1, 1, 2, 2]],
	0x225: [4, 4, [1, 1, 2, 2]],
	0x226: [6, 4, [1, 1, 1, 1, 2, 2]],
	0x230: [7, 4, [1, 1, 1, 1, 1, 1, 1]],
	0x231: [7, 4, [1, 1, 1, 1, 1, 1, 1]],
	0x232: [5, 4, [1, 1, 1, 1, 1]],
	0x233: [5, 4, [1, 1, 1, 1, 1]],
	0x234: [5, 4, [1, 1, 1, 1, 1]],
	0x235: [5, 4, [1, 1, 1, 1, 1]],
	0x238: [3, 4, [1, 1, 1]],
	0x239: [3, 4, [1, 1, 1]],
}

var bad := 0


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _initialize() -> void:
	# SC-4 leg 1: the derived golden set has exactly 150 opcodes (opcodes.h's count).
	_check("golden set has 150 opcodes", GOLDEN_TABLE.size() == 150)
	var table: Dictionary = OperandTable.lookup_table()
	_check("ported set has 150 opcodes", table.size() == 150)
	# SC-4 leg 2: the key sets match, then every row (count + per-operand modeform).
	var missing_in_port: Array = GOLDEN_TABLE.keys().filter(func(op) -> bool: return not table.has(op))
	var extra_in_port: Array = table.keys().filter(func(op) -> bool: return not GOLDEN_TABLE.has(op))
	_check("ported key set equals the golden set (no missing)", missing_in_port.is_empty())
	_check("ported key set equals the golden set (no extra)", extra_in_port.is_empty())
	var divergent: Array = []
	for op: int in GOLDEN_TABLE:
		var g: Array = GOLDEN_TABLE[op]
		var p: Array = table.get(op, [])
		if g != p:
			divergent.append("0x%X" % op)
	_check("zero divergence across all 150 rows", divergent.is_empty())
	if not divergent.is_empty():
		printerr("divergent opcodes: %s" % ", ".join(divergent))

	# Spot parities read from the C source (belt with the exhaustive braces):
	_check("op_add(0x10) = LLS", table.get(0x10) == [3, 4, [1, 1, 2]])
	_check("op_nop(0x00) = none", table.get(0x00) == [0, 4, []])
	_check("op_catch(0x32) = SL", table.get(0x32) == [2, 4, [2, 1]])
	_check("op_copys(0x41) = 2LS (storage 2)", table.get(0x41) == [2, 2, [1, 2]])
	_check("op_jump(0x20) = L", table.get(0x20) == [1, 4, [1]])
	_check("float op_numtof(0x190) present", table.has(0x190))
	_check("double op_numtod(0x200) present", table.has(0x200))

	if bad != 0:
		printerr("operand_table_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("OperandTableTest: 150/150 rows, zero divergence; all assertions passed")
	quit(0)
