# StoreTarget dest-mode harness — inform7-godot#18 SC-2/SC-3.
# Tier: pr-validation — per-spec tag: pr-validation-ig18 (code-specific change
# test for the M1 seams unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/store_target_test.gd
# Behavior asserted: StoreTarget.store_operand writes each dest mode exactly as
# operand.c (discard no-op, MemW4, StkW4 at localsbase+addr, StkW4 at stackptr
# then stackptr += 4, overflow + unknown-desttype fatales).
# Reference ground: .tools/ref-terp/src/glulxe/operand.c lines 601-693 — never
# edited to make an assertion pass.

extends SceneTree

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const StoreTarget := preload("res://addons/glulxe_gd/vm/StoreTarget.gd")

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


## Fabricated MachineState: 256-byte memory, 256-byte stack plane, localsbase 0x40,
## stacksize 0x100, stackptr 0.
func _fab_state() -> MachineState:
	var st: MachineState = MachineState.new()
	st.mem = GlulxMemory.new()
	st.mem.mem.resize(256)
	st.stack.resize(0x100)
	st.localsbase = 0x40
	st.stacksize = 0x100
	st.stackptr = 0
	return st


func _fab_store() -> Dictionary:
	var st := _fab_state()
	var store: StoreTarget = StoreTarget.new(st)
	fatals.clear()
	store.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return {"state": st, "store": store}


func _stk_bytes(st: MachineState, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(st.stack[addr + i])
	return out


func _mem_bytes(st: MachineState, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(st.mem.mem[addr + i])
	return out


func _initialize() -> void:
	# --- SC-2: dest mode 0 — discard: no-op (memory and stack untouched).
	var f := _fab_store()
	f.store.store_operand(0, 0x80, 0xDEADBEEF)
	_check("mode 0 discards (memory)", _mem_bytes(f.state, 0x80, 4) == [0, 0, 0, 0])
	_check("mode 0 discards (stack)", _stk_bytes(f.state, 0, 4) == [0, 0, 0, 0])
	_check("mode 0 discards (stackptr)", f.state.stackptr == 0)

	# --- SC-2: dest mode 1 — main memory, MemW4 big-endian at destaddr.
	f = _fab_store()
	f.store.store_operand(1, 0x80, 0xDEADBEEF)
	_check("mode 1 MemW4 bytes", _mem_bytes(f.state, 0x80, 4) == [0xDE, 0xAD, 0xBE, 0xEF])
	_check("mode 1 stackptr unchanged", f.state.stackptr == 0)

	# --- SC-2: dest mode 2 — locals: StkW4 at localsbase + destaddr.
	f = _fab_store()
	f.store.store_operand(2, 0x04, 0x11223344)
	_check("mode 2 StkW4 at localsbase+addr", _stk_bytes(f.state, 0x40 + 0x04, 4) == [0x11, 0x22, 0x33, 0x44])
	_check("mode 2 stackptr unchanged", f.state.stackptr == 0)

	# --- SC-2: dest mode 3 — push: StkW4 at stackptr, stackptr += 4.
	f = _fab_store()
	f.state.stackptr = 0x20
	f.store.store_operand(3, 0, 0xAABBCCDD)
	_check("mode 3 pushes at stackptr", _stk_bytes(f.state, 0x20, 4) == [0xAA, 0xBB, 0xCC, 0xDD])
	_check("mode 3 stackptr += 4", f.state.stackptr == 0x24)

	# --- SC-2 edge: stack overflow (mode 3 with stackptr+4 > stacksize) is fatal.
	f = _fab_store()
	f.state.stackptr = f.state.stacksize - 3
	f.store.store_operand(3, 0, 0xFFFFFFFF)
	_check("mode 3 overflow is fatal", fatals.size() == 1 and fatals[0] == "Stack overflow in store operand.")
	_check("mode 3 overflow pushes nothing (in-bounds bytes)", _stk_bytes(f.state, f.state.stackptr, 3) == [0, 0, 0])
	_check("mode 3 overflow stackptr unchanged", f.state.stackptr == f.state.stacksize - 3)

	# --- SC-2 edge: exact fit is NOT an overflow (stackptr+4 == stacksize pushes).
	f = _fab_store()
	f.state.stackptr = f.state.stacksize - 4
	f.store.store_operand(3, 0, 0x01020304)
	_check("mode 3 exact-fit push succeeds", fatals.is_empty() and f.state.stackptr == f.state.stacksize)

	# --- SC-2 edge: unknown desttype (>3) is fatal.
	f = _fab_store()
	f.store.store_operand(4, 0x80, 0xDEADBEEF)
	_check("unknown desttype is fatal", fatals.size() == 1 and fatals[0] == "Unknown destination type in store operand.")

	# --- SC-3: _s masks to 16-bit.
	f = _fab_store()
	f.state.stackptr = 0x10
	f.store.store_operand_s(3, 0, 0x1FFFF)
	_check("_s mode 3 pushes 0xFFFF", _stk_bytes(f.state, 0x10, 4) == [0x00, 0x00, 0xFF, 0xFF])
	_check("_s mode 3 pushes 4 bytes", f.state.stackptr == 0x14)

	f = _fab_store()
	f.store.store_operand_s(1, 0x80, 0x1FFFF)
	_check("_s mode 1 writes 2 bytes of 0xFFFF", _mem_bytes(f.state, 0x80, 4) == [0xFF, 0xFF, 0, 0])

	# --- SC-3: _b masks to 8-bit.
	f = _fab_store()
	f.store.store_operand_b(1, 0x80, 0x1FF)
	_check("_b mode 1 writes 1 byte of 0xFF", _mem_bytes(f.state, 0x80, 4) == [0xFF, 0, 0, 0])

	f = _fab_store()
	f.state.stackptr = 0x10
	f.store.store_operand_b(3, 0, 0x1FF)
	_check("_b mode 3 pushes 4 bytes of 0xFF", _stk_bytes(f.state, 0x10, 4) == [0x00, 0x00, 0x00, 0xFF])
	_check("_b mode 3 pushes 4 bytes (stackptr)", f.state.stackptr == 0x14)

	# --- _s/_b discard + unknown-desttype fatal parity.
	f = _fab_store()
	f.store.store_operand_s(0, 0, 0x1FFFF)
	f.store.store_operand_b(0, 0, 0x1FF)
	_check("_s/_b mode 0 discard", _stk_bytes(f.state, 0, 8) == [0, 0, 0, 0, 0, 0, 0, 0])
	f = _fab_store()
	f.store.store_operand_s(9, 0x80, 0)
	f.store.store_operand_b(9, 0x80, 0)
	_check("_s/_b unknown desttype is fatal", fatals.size() == 2)

	if bad != 0:
		printerr("store_target_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("StoreTargetTest: all assertions passed")
	quit(0)
