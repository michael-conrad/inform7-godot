# OperandOps harness — inform7-godot#22 (M1 copy/load/store/stack family).
# Tier: pr-validation — per-spec tag: pr-validation-ig22 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/operand_ops_test.gd
# Behavior asserted (SC-1, item 1): vm/OperandOps.gd exists as a RefCounted with
# the 18 named opcode methods in the value/side-effect split; the router carries
# all 18 rows (16 value/side-effect rows in the handler registry, copys/copyb as
# store-class rows); each of the 18 opcodes dispatches to its family handler —
# never the unregistered-opcode fatal — and the family fatal signal reaches the
# router's shared fatal surface. Delivered families are untouched (0x10 add
# guard). Reference ground: .tools/ref-terp/src/glulxe/exec.c lines 377-547 —
# never edited to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const OperandOps := preload("res://addons/glulxe_gd/vm/OperandOps.gd")

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


## The 18 opcode rows and their methods: hex → [method, registry, stream bytes].
## Streams are minimal: each uses constant-zero loads (mode 0) and discard
## stores (mode 0), so the instruction never reads or writes state — its only
## observable is which fatal the dispatch surfaces.
const ROWS := {
	0x40: ["copy", "families", [0x40, 0x00]],
	0x41: ["copys", "store_families", [0x41, 0x00]],
	0x42: ["copyb", "store_families", [0x42, 0x00]],
	0x44: ["sexs", "families", [0x44, 0x00]],
	0x45: ["sexb", "families", [0x45, 0x00]],
	0x48: ["aload", "families", [0x48, 0x00, 0x00]],
	0x49: ["aloads", "families", [0x49, 0x00, 0x00]],
	0x4A: ["aloadb", "families", [0x4A, 0x00, 0x00]],
	0x4B: ["aloadbit", "families", [0x4B, 0x00, 0x00]],
	0x4C: ["astore", "families", [0x4C, 0x00, 0x00]],
	0x4D: ["astores", "families", [0x4D, 0x00, 0x00]],
	0x4E: ["astoreb", "families", [0x4E, 0x00, 0x00]],
	0x4F: ["astorebit", "families", [0x4F, 0x00, 0x00]],
	0x50: ["stkcount", "families", [0x50, 0x00]],
	0x51: ["stkpeek", "families", [0x51, 0x00]],
	0x52: ["stkswap", "families", [0x52]],
	0x53: ["stkroll", "families", [0x53, 0x00]],
	0x54: ["stkcopy", "families", [0x54, 0x00]],
}


func _fab_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(256)
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	vm.state.pc = 0x40
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


func _dispatch(vm: GlulxeVM, stream: Array) -> void:
	for i in range(stream.size()):
		vm.state.mem.mem[0x40 + i] = stream[i]
	vm.state.pc = 0x40
	fatals.clear()
	vm._execute_instruction()


func operand_ops_of(vm: GlulxeVM) -> OperandOps:
	return vm.operand_ops


func _mem_slice(vm: GlulxeVM, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(vm.state.mem.mem[addr + i])
	return out


func _stk_slice(vm: GlulxeVM, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(vm.state.stack[addr + i])
	return out


func _stk_word_at(vm: GlulxeVM, addr: int) -> int:
	return (vm.state.stack[addr] << 24) | (vm.state.stack[addr + 1] << 16) \
			| (vm.state.stack[addr + 2] << 8) | vm.state.stack[addr + 3]


func _initialize() -> void:
	# --- Structural fact check (SC-1): RefCounted carrying the 18 named methods.
	var ops: OperandOps = OperandOps.new()
	_check("OperandOps is a RefCounted", ops is RefCounted)
	for key: int in ROWS:
		_check("method present: %s" % ROWS[key][0], ops.has_method(ROWS[key][0]))

	# --- Router row registration (SC-1): all 18 rows landed in the right registry
	# — the value/side-effect split observable through the two registries
	# (copys/copyb as store-class rows per R-2's clamped store variants).
	var vm := _fab_vm()
	for key: int in ROWS:
		var registry: String = ROWS[key][1]
		var present: bool = vm.get(registry).has(key)
		var other: String = "families" if registry == "store_families" else "store_families"
		_check("opcode %02X registered as %s" % [key, registry], present)
		_check("opcode %02X not in %s" % [key, other], not vm.get(other).has(key))

	# --- Dispatch (SC-1): every row reaches its family handler — the surfaced
	# fatal is never the unregistered-opcode fatal (at the scaffold the family's
	# unimplemented fatal surfaces; once a body lands, the row completes
	# cleanly — the invariant is "no Illegal-or-unimplemented").
	for key: int in ROWS:
		var v2 := _fab_vm()
		_dispatch(v2, ROWS[key][2])
		var reached: bool = not fatals.any(
				func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented"))
		_check("opcode %02X (%s) dispatched to its handler (no unregistered-opcode fatal)"
				% [key, ROWS[key][0]], reached)

	# --- Guard: delivered families untouched — op_add (0x10, from #19) still
	# dispatches and stores through the router.
	var vg := _fab_vm()
	var code := [0x10, 0x11, 0x05, 0x07, 0x09, 0x80]
	for i in range(code.size()):
		vg.state.mem.mem[0x40 + i] = code[i]
	vg.state.pc = 0x40
	fatals.clear()
	_check("guard: delivered op_add row ran without fatal", vg._execute_instruction() and fatals.is_empty())
	_check("guard: op_add stored 16 to 0x80",
			[vg.state.mem.mem[0x80], vg.state.mem.mem[0x81], vg.state.mem.mem[0x82], vg.state.mem.mem[0x83]] == [0, 0, 0, 16])

	# --- SC-2 (item 2): memory address arithmetic, width, sign extension, and
	# the copy family. Reference ground: exec.c 377-460.
	var m := _fab_vm()
	m.state.mem.mem[0x80] = 0xAA; m.state.mem.mem[0x81] = 0xBB
	m.state.mem.mem[0x82] = 0xCC; m.state.mem.mem[0x83] = 0xDD
	m.state.mem.mem[0x84] = 0xEE; m.state.mem.mem[0x85] = 0xFF
	m.state.mem.mem[0x86] = 0x11; m.state.mem.mem[0x87] = 0x22
	var mv := operand_ops_of(m)
	_check(" aload scale 4: reads Mem4 big-endian", mv.aload(0x80, 0) == 0xAABBCCDD)
	_check(" aload scale 4 index 1: base + 4*index", mv.aload(0x80, 1) == 0xEEFF1122)
	_check(" aloads scale 2: reads Mem2", mv.aloads(0x80, 0) == 0xAABB)
	_check(" aloads scale 2 index 2: base + 2*index", mv.aloads(0x80, 2) == 0xEEFF)
	_check(" aloadb scale 1: reads Mem1", mv.aloadb(0x80, 0) == 0xAA)
	_check(" aloadb index 5", mv.aloadb(0x80, 5) == 0xFF)

	# --- SC-2: astore family writes MemW4/W2/W1 at base + scale*index.
	# (fresh state per write so expectations stay independent)
	m = _fab_vm()
	mv = operand_ops_of(m)
	mv.astore(0x80, 1, 0xDEADBEEF)
	_check(" astore MemW4 at base + 4*index",
			_mem_slice(m, 0x84, 4) == [0xDE, 0xAD, 0xBE, 0xEF])
	_check(" astore leaves the base byte untouched", _mem_slice(m, 0x80, 4) == [0, 0, 0, 0])
	m = _fab_vm()
	mv = operand_ops_of(m)
	mv.astores(0x80, 2, 0x1234)
	_check(" astores MemW2 at base + 2*index writes 2 bytes only",
			_mem_slice(m, 0x84, 4) == [0x12, 0x34, 0, 0])
	m = _fab_vm()
	mv = operand_ops_of(m)
	mv.astoreb(0x80, 7, 0x5A)
	_check(" astoreb MemW1 at base + index", _mem_slice(m, 0x87, 1) == [0x5A])

	# --- SC-2: sexs/sexb sign extension returns the extended value.
	m = _fab_vm()
	mv = operand_ops_of(m)
	_check(" sexs 0xFF80 sign-extends 16 bits", mv.sexs(0xFF80) == 0xFFFFFF80)
	_check(" sexs 0x007F stays positive", mv.sexs(0x007F) == 0x0000007F)
	_check(" sexs 0x8000 is negative", mv.sexs(0x8000) == 0xFFFF8000)
	_check(" sexb 0x80 sign-extends 8 bits", mv.sexb(0x80) == 0xFFFFFF80)
	_check(" sexb 0x7F stays positive", mv.sexb(0x7F) == 0x0000007F)

	# --- SC-2: copy returns the value; the router applies store_operand.
	m = _fab_vm()
	mv = operand_ops_of(m)
	_check(" copy returns its load", mv.copy(0x11223344) == 0x11223344)
	# Decoded crossing: op_copy (0x40, LS) — load mode 3 (4-byte const), store
	# mode 7 (4-byte main-memory addr): [mode byte 0x73] const 12345678 addr 80.
	_dispatch(m, [0x40, 0x73, 0x12, 0x34, 0x56, 0x78, 0, 0, 0, 0x80])
	_check(" decoded op_copy stores 0x12345678 to 0x80",
			_mem_slice(m, 0x80, 4) == [0x12, 0x34, 0x56, 0x78])

	# --- SC-2: copys/copyb apply the clamped store variants (desttype 1 → MemW2
	# /MemW1; desttype 2 → StkW2/StkW1 at localsbase; desttype 3 → 4-byte push).
	m = _fab_vm()
	mv = operand_ops_of(m)
	mv.copys(0x1FFFF, [1, 0x80])
	_check(" copys desttype 1 masks and writes 2 bytes",
			_mem_slice(m, 0x80, 4) == [0xFF, 0xFF, 0, 0])
	m.state.stackptr = 0x10
	mv.copys(0x1FFFF, [3, 0])
	_check(" copys desttype 3 pushes 4 bytes of the masked value",
			_stk_slice(m, 0x10, 4) == [0x00, 0x00, 0xFF, 0xFF] and m.state.stackptr == 0x14)
	m.state.stackptr = 0x10
	m.state.localsbase = 0x40
	mv.copys(0x1FFFF, [2, 4])
	_check(" copys desttype 2 writes StkW2 at localsbase+addr",
			_stk_slice(m, 0x40 + 4, 2) == [0xFF, 0xFF] and m.state.stackptr == 0x10)
	m = _fab_vm()
	mv = operand_ops_of(m)
	mv.copyb(0x1FF, [1, 0x80])
	_check(" copyb desttype 1 masks and writes 1 byte",
			_mem_slice(m, 0x80, 2) == [0xFF, 0])
	m.state.stackptr = 0x10
	mv.copyb(0x1FF, [3, 0])
	_check(" copyb desttype 3 pushes 4 bytes",
			_stk_slice(m, 0x10, 4) == [0x00, 0x00, 0x00, 0xFF] and m.state.stackptr == 0x14)

	# Decoded crossings: op_copys (0x41, LS) — load mode 2 (two-byte constant
	# 0x1234), store mode 7 (4-byte main-mem addr): MemW2 big-endian at 0x80.
	m = _fab_vm()
	_dispatch(m, [0x41, 0x72, 0x12, 0x34, 0, 0, 0, 0x80])
	_check(" decoded op_copys stores the 2-byte clamped value to 0x80",
			_mem_slice(m, 0x80, 3) == [0x12, 0x34, 0])
	# op_copyb (0x42, LS) — load mode 1 (one-byte constant 0x12), store mode 7:
	# MemW1 big-endian at 0x80.
	m = _fab_vm()
	_dispatch(m, [0x42, 0x71, 0x12, 0, 0, 0, 0x80])
	_check(" decoded op_copyb stores the 1-byte clamped value to 0x80",
			_mem_slice(m, 0x80, 2) == [0x12, 0])

	# Decoded crossings: op_sexs/op_sexb (LS) — load const 0xFF80 / 0x80, store
	# push (desttype 3): the pushed word carries the sign-extended value.

	# Decoded crossings: op_sexs (0x44, LS) — load mode 2 (two-byte constant
	# 0xFF80), store push (desttype 3): the pushed word carries the sign-
	# extended value.
	var m2 := _fab_vm()
	m2.state.valstackbase = 0x80
	m2.state.stackptr = 0x80
	_dispatch(m2, [0x44, 0x82, 0xFF, 0x80])
	_check(" decoded op_sexs pushes 0xFFFFFF80",
			_stk_slice(m2, 0x80, 4) == [0xFF, 0xFF, 0xFF, 0x80] and m2.state.stackptr == 0x84)
	# op_sexb (0x45) — load mode 1 (one-byte constant 0x80), store push.
	m2 = _fab_vm()
	m2.state.valstackbase = 0x80
	m2.state.stackptr = 0x80
	_dispatch(m2, [0x45, 0x81, 0x80])
	_check(" decoded op_sexb pushes 0xFFFFFF80",
			_stk_slice(m2, 0x80, 4) == [0xFF, 0xFF, 0xFF, 0x80] and m2.state.stackptr == 0x84)

	# Decoded crossing: op_aload (0x48, LLS) — base (4-byte const 0x80), index
	# (const-zero), store mode 7 — mode bytes: op0|op1<<4 = 0x03, then op2's
	# mode in the second byte's LOW nibble (0x07): 4-byte main-mem addr 0x80 —
	# reads the word big-endian and stores it back into 0x80.
	m2 = _fab_vm()
	m2.state.mem.mem[0x80] = 0xDE; m2.state.mem.mem[0x81] = 0xAD
	m2.state.mem.mem[0x82] = 0xBE; m2.state.mem.mem[0x83] = 0xEF
	_dispatch(m2, [0x48, 0x03, 0x07, 0x00, 0x00, 0x00, 0x80, 0x00, 0x00, 0x00, 0x80])
	_check(" decoded op_aload stores 0xDEADBEEF to 0x80",
			_mem_slice(m2, 0x80, 4) == [0xDE, 0xAD, 0xBE, 0xEF])

	# Decoded crossing: op_astore (0x4C, LLL, three loads) — base (4-byte const
	# 0x80), index (one-byte const 1), value (4-byte const 0x090A0B0C): MemW4
	# at base + 4*index. Mode bytes: op0 | op1<<4 = 0x13, then op2's low
	# nibble = 0x03.
	m2 = _fab_vm()
	_dispatch(m2, [0x4C, 0x13, 0x03, 0x00, 0x00, 0x00, 0x80, 0x01, 0x09, 0x0A, 0x0B, 0x0C])
	_check(" decoded op_astore writes 0x090A0B0C at 0x84",
			_mem_slice(m2, 0x84, 4) == [0x09, 0x0A, 0x0B, 0x0C])

	# --- SC-3 (item 3): bit-indexed variants. Reference ground: exec.c 429-476.
	# Byte 0x80 = 0xB2 (bits 1, 4, 5, 7 set).
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.mem.mem[0x80] = 0xB2
	for i in range(8):
		_check(" aloadbit bit %d of 0xB2 = %d" % [i, (0xB2 >> i) & 1],
				mv.aloadbit(0x80, i) == (0xB2 >> i) & 1)
	# Negative vals0: signed >> 3 byte offset — -9 → base - 2, bit 7.
	m.state.mem.mem[0x7E] = 0x80
	_check(" aloadbit vals0 -9 reads base-2 bit 7 (set)", mv.aloadbit(0x80, -9) == 1)
	m.state.mem.mem[0x7E] = 0x00
	_check(" aloadbit vals0 -9 reads base-2 bit 7 (clear)", mv.aloadbit(0x80, -9) == 0)
	_check(" aloadbit vals0 -8: bit 0 of base-1",
			(mv.aloadbit(0x80, -8) == 1) == ((m.state.mem.mem[0x7F] & 1) == 1))

	# astorebit: set and clear one bit, sibling bits intact; set-then-clear
	# restores the original byte.
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.mem.mem[0x80] = 0x01
	mv.astorebit(0x80, 4, 1)
	_check(" astorebit sets bit 4, siblings intact", _mem_slice(m, 0x80, 1) == [0x11])
	mv.astorebit(0x80, 0, 0)
	_check(" astorebit clears bit 0, siblings intact", _mem_slice(m, 0x80, 1) == [0x10])
	# set-then-clear restores the original byte (fresh byte — the earlier
	# clear assert consumed its bit 0).
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.mem.mem[0x81] = 0x01
	mv.astorebit(0x81, 1, 1)
	mv.astorebit(0x81, 1, 0)
	_check(" astorebit set-then-clear restores the original byte",
			_mem_slice(m, 0x81, 1) == [0x01])
	# astorebit on negative vals0: bit 7 of base-2.
	m.state.mem.mem[0x7E] = 0x00
	mv.astorebit(0x80, -9, 1)
	_check(" astorebit vals0 -9 sets bit 7 at base-2", _mem_slice(m, 0x7E, 1) == [0x80])

	# Decoded crossing: op_aloadbit (0x4B, LLS) — the wrapper applies the
	# glsi32 view to the bit operand: a 4-byte constant 0xFFFFFFF8 (the signed
	# view -8) reads bit 0 of base-1. Base = const 0x80, bit operand = const
	# 0xFFFFFFF8, store = push (desttype 3).
	m = _fab_vm()
	m.state.mem.mem[0x7F] = 0x01
	_dispatch(m, [0x4B, 0x33, 0x08, 0x00, 0x00, 0x00, 0x80, 0xFF, 0xFF, 0xFF, 0xF8])
	_check(" decoded op_aloadbit (const 0xFFFFFFF8 -> -8) returns bit 0 of 0x7F",
			_stk_slice(m, 0, 4) == [0, 0, 0, 1] and m.state.stackptr == 4)

	# --- SC-4 (item 4): stack operations. Reference ground: exec.c 478-547.
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
	_check(" stkcount counts the frame's words", mv.stkcount() == 2)
	m.state.stackptr = 0x80
	_check(" stkcount is 0 on an empty frame", mv.stkcount() == 0)

	# stkpeek: the top word (offset 0) and deeper offsets; the range fatal;
	# the *4 wrap fires the same message through the vals0 < 0 leg (masked
	# direct call — the decoded wrapper view).
	m.state.stackptr = 0x88
	_check(" stkpeek(0) reads the top word", mv.stkpeek(0) == 0x22222222)
	_check(" stkpeek(1) reads the word below", mv.stkpeek(1) == 0x11111111)
	fatals.clear()
	mv.stkpeek(2)
	_check(" stkpeek(2) out of range is fatal", fatals == ["Stkpeek outside current stack range."])
	fatals.clear()
	mv.stkpeek(0xFFFFFFFF)
	_check(" stkpeek(decoded 0xFFFFFFFF) fires the range fatal", fatals == ["Stkpeek outside current stack range."])

	# stkswap: the top two words exchange places; the underflow guard.
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
	fatals.clear()
	mv.stkswap()
	_check(" stkswap exchanges the top two words",
			mv._signed_32(_stk_word_at(m, 0x80)) == 0x22222222 and mv._signed_32(_stk_word_at(m, 0x84)) == 0x11111111)
	_check(" stkswap leaves stackptr unchanged", m.state.stackptr == 0x88)
	m.state.stackptr = 0x84
	fatals.clear()
	mv.stkswap()
	_check(" stkswap underflow (1 word) is fatal", fatals == ["Stack underflow in stkswap."])

	# stkcopy: the top N words duplicate at the top; stackptr advances.
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
	fatals.clear()
	mv.stkcopy(2)
	_check(" stkcopy(2) duplicates the top two words",
			_stk_word_at(m, 0x88) == 0x11111111 and _stk_word_at(m, 0x8C) == 0x22222222
			and m.state.stackptr == 0x90)
	fatals.clear()
	mv.stkcopy(0)
	_check(" stkcopy(0) is a no-op", fatals.is_empty() and m.state.stackptr == 0x90)
	m.state.stackptr = 0x84
	fatals.clear()
	mv.stkcopy(2)
	_check(" stkcopy underflow is fatal (reference order: before overflow)",
			fatals == ["Stack underflow in stkcopy."])
	m.state.stackptr = 0xFC
	fatals.clear()
	mv.stkcopy(2)
	_check(" stkcopy overflow is fatal", fatals == ["Stack overflow in stkcopy."])
	m.state.stackptr = 0x88
	fatals.clear()
	mv.stkcopy(-1)
	_check(" stkcopy(-1) fires its negative-operand fatal", fatals == ["Negative operand in stkcopy."])

	# stkroll: the two-case % arithmetic; block content asserts.
	# Block of 3 words A,B,C at 0x80 (stackptr 0x8C):
	#   roll(3, 1) → [C, A, B]  (roll up 1);
	#   roll(3, -1) → mask32(1) % 3 = 1 → the same [C, A, B];
	#   roll(3, 3) → full rotation, block unchanged.
	#   roll(3, -2) → mask32(2) % 3 = 2 → [C, A, B].
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x8C
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]  # A @0x80
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]  # B @0x84
		m.state.stack[0x88 + i] = [0x33, 0x33, 0x33, 0x33][i]  # C @0x88
	fatals.clear()
	mv.stkroll(3, 1)
	_check(" stkroll(3, 1) rolls the block up to [C, A, B]",
			_stk_word_at(m, 0x80) == 0x33333333 and _stk_word_at(m, 0x84) == 0x11111111
			and _stk_word_at(m, 0x88) == 0x22222222 and m.state.stackptr == 0x8C)
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x8C
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
		m.state.stack[0x88 + i] = [0x33, 0x33, 0x33, 0x33][i]
	mv.stkroll(3, -1)
	_check(" stkroll(3, -1): mask32(-vals1) % vals0 branch (rolled 1) → [B, C, A]",
			_stk_word_at(m, 0x80) == 0x22222222 and _stk_word_at(m, 0x84) == 0x33333333
			and _stk_word_at(m, 0x88) == 0x11111111)
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x8C
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
		m.state.stack[0x88 + i] = [0x33, 0x33, 0x33, 0x33][i]
	mv.stkroll(3, 3)
	_check(" stkroll(3, 3): full rotation leaves the block unchanged",
			_stk_word_at(m, 0x80) == 0x11111111 and _stk_word_at(m, 0x84) == 0x22222222
			and _stk_word_at(m, 0x88) == 0x33333333)
	m = _fab_vm()
	mv = operand_ops_of(m)
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x8C
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
		m.state.stack[0x88 + i] = [0x33, 0x33, 0x33, 0x33][i]
	mv.stkroll(3, -2)
	_check(" stkroll(3, -2): mask32(2) % 3 branch → [C, A, B]",
			_stk_word_at(m, 0x80) == 0x33333333 and _stk_word_at(m, 0x84) == 0x11111111
			and _stk_word_at(m, 0x88) == 0x22222222)
	fatals.clear()
	mv.stkroll(-1, 0)
	_check(" stkroll(-1) fires its negative-operand fatal", fatals == ["Negative operand in stkroll."])
	m.state.stackptr = 0x84
	fatals.clear()
	mv.stkroll(2, 1)
	_check(" stkroll underflow is fatal (before the vals0 == 0 no-op)",
			fatals == ["Stack underflow in stkroll."])

	# Decoded crossings: stkcount (0x50, S — store-only), stkpeek (0x51, LS),
	# stkcopy (0x54) via decoded 0xFFFFFFFF (the wrapper's glsi32 view),
	# stkroll (0x53) via decoded 0xFFFFFFFE roll amount.
	m = _fab_vm()
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
	_dispatch(m, [0x50, 0x08])
	_check(" decoded op_stkcount pushes 2", _stk_word_at(m, 0x88) == 2 and m.state.stackptr == 0x8C)
	m = _fab_vm()
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
	_dispatch(m, [0x51, 0x81, 0x01])
	_check(" decoded op_stkpeek(1) pushes 0x11111111",
			_stk_word_at(m, 0x88) == 0x11111111 and m.state.stackptr == 0x8C)
	m = _fab_vm()
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x88
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
	_dispatch(m, [0x54, 0x03, 0xFF, 0xFF, 0xFF, 0xFF])
	_check(" decoded op_stkcopy(const 0xFFFFFFFF) fires its negative-operand fatal",
			fatals == ["Negative operand in stkcopy."])
	m = _fab_vm()
	m.state.valstackbase = 0x80
	m.state.stackptr = 0x8C
	for i in range(4):
		m.state.stack[0x80 + i] = [0x11, 0x11, 0x11, 0x11][i]
		m.state.stack[0x84 + i] = [0x22, 0x22, 0x22, 0x22][i]
		m.state.stack[0x88 + i] = [0x33, 0x33, 0x33, 0x33][i]
	_dispatch(m, [0x53, 0x33, 0x00, 0x00, 0x00, 0x03, 0xFF, 0xFF, 0xFF, 0xFE])
	_check(" decoded op_stkroll(3, const 0xFFFFFFFE) rolls to [C, A, B]",
			_stk_word_at(m, 0x80) == 0x33333333 and _stk_word_at(m, 0x84) == 0x11111111
			and _stk_word_at(m, 0x88) == 0x22222222)

	if bad != 0:
		printerr("operand_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("OperandOpsTest: all assertions passed")
	quit(0)
