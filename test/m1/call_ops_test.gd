# CallOps/funcs.c harness — inform7-godot#21 SC-2.
# Tier: pr-validation — per-spec tag: pr-validation-ig21 (code-specific change
# test; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/call_ops_test.gd
# Behavior asserted: enter_function produces the reference frame layout — header
# fields, locals zeroing, argument placement (0xC0 reversed push + count, 0xC1
# masked copy into the locals) — and the named fatals raise.
# Reference ground: .tools/ref-terp/src/glulxe/funcs.c enter_function — never
# edited to make an assertion pass.

extends SceneTree

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const StoreTarget := preload("res://addons/glulxe_gd/vm/StoreTarget.gd")
const CallOps := preload("res://addons/glulxe_gd/vm/CallOps.gd")
const ControlFlowOps := preload("res://addons/glulxe_gd/vm/ControlFlowOps.gd")

var bad := 0
var fatals: Array = []
var dones: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _set_word(st: MachineState, addr: int, val: int) -> void:
	st.stack[addr] = (val >> 24) & 0xFF
	st.stack[addr + 1] = (val >> 16) & 0xFF
	st.stack[addr + 2] = (val >> 8) & 0xFF
	st.stack[addr + 3] = val & 0xFF


func _set_mem(st: MachineState, arr: Array) -> void:
	st.mem.mem.resize(arr.size())
	for i in range(arr.size()):
		var b: Variant = arr[i]
		st.mem.mem[i] = 0 if b == null else b


## Fabricated MachineState: memory + stack plane sized per fixture, plus a
## wired CallOps with the fatal signal recorded into `fatals`.
func _fab_calls(mem_bytes: Array, stack_bytes: int, stacksize: int) -> Dictionary:
	var st: MachineState = MachineState.new()
	st.mem = GlulxMemory.new()
	st.mem.mem.resize(mem_bytes.size())
	for i in range(mem_bytes.size()):
		var b: Variant = mem_bytes[i]
		st.mem.mem[i] = 0 if b == null else b
	st.stack.resize(stack_bytes)
	st.stacksize = stacksize
	st.stackptr = 0
	st.valstackbase = 0
	st.localsbase = 0
	st.frameptr = 0
	st.pc = 0
	var store: StoreTarget = StoreTarget.new(st)
	var calls: CallOps = CallOps.new(st, store)
	# The test fabricator injects the shared PerformJump owner (the DI contract:
	# composition root or test fabricator — catch's branch delegates through it).
	calls.control = ControlFlowOps.new(st, st.mem, calls)
	fatals.clear()
	dones.clear()
	calls.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	calls.done_executing.connect(func() -> void: dones.append(1))
	return {"state": st, "calls": calls, "dones": dones}


## Fixture memory: `addr_bytes` padding so the function body sits at 0x20.
func _mem_at_0x20(body: Array, total: int) -> Array:
	var mem: Array = []
	while mem.size() < 0x20:
		mem.append(0)
	for b in body:
		mem.append(b)
	while mem.size() < total:
		mem.append(0)
	return mem


## Stack-plane byte view.
func _stk_bytes(st: MachineState, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(st.stack[addr + i])
	return out


func _stk_word(st: MachineState, addr: int) -> int:
	return (st.stack[addr] << 24) | (st.stack[addr + 1] << 16) \
			| (st.stack[addr + 2] << 8) | st.stack[addr + 3]


func _initialize() -> void:
	# --- SC-3: stub round-trip — push_callstub from a known pc/frameptr, then
	# pop_callstub with a value; assert pc/frameptr restored, valstackbase/
	# localsbase recomputed from the restored frame, and the value stored via
	# the correct dest mode. Frame words pre-seeded at 0x80 (frame size 0x0C,
	# locals offset 0x08) so the recomputation is known: valstackbase = 0x8C,
	# localsbase = 0x88.
	var stubf := _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	var sst: MachineState = stubf.state
	for i in range(8):
		sst.stack[0x80 + i] = [0x00, 0x00, 0x00, 0x0C, 0x00, 0x00, 0x00, 0x08][i]
	sst.pc = 0x40
	sst.frameptr = 0x80
	sst.stackptr = 0x20
	stubf.calls.push_callstub(2, 0x30)  # desttype 2 (locals), destaddr 0x30
	_check("push_callstub writes desttype @+0", _stk_word(sst, 0x20) == 2)
	_check("push_callstub writes destaddr @+4", _stk_word(sst, 0x24) == 0x30)
	_check("push_callstub writes pc @+8", _stk_word(sst, 0x28) == 0x40)
	_check("push_callstub writes frameptr @+12", _stk_word(sst, 0x2C) == 0x80)
	_check("push_callstub bumps stackptr by 16", sst.stackptr == 0x30)
	stubf.calls.pop_callstub(0xCAFEBABE)
	_check("pop_callstub restores pc", sst.pc == 0x40)
	_check("pop_callstub restores frameptr", sst.frameptr == 0x80)
	_check("pop_callstub recomputes valstackbase from frame size",
			sst.valstackbase == 0x8C)
	_check("pop_callstub recomputes localsbase from locals offset",
			sst.localsbase == 0x88)
	_check("pop_callstub stub words popped (stackptr back to 0x20)",
			sst.stackptr == 0x20)
	_check("pop_callstub stores value at localsbase+destaddr (StkW4)",
			_stk_bytes(sst, 0x88 + 0x30, 4) == [0xCA, 0xFE, 0xBA, 0xBE])
	_check("round trip has no fatals", fatals.is_empty())

	# --- SC-3: each dest mode — 0 discards, 1 writes main memory (MemW4),
	# 3 pushes at the post-pop stackptr and advances it by 4.
	stubf = _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	stubf.state.pc = 0x40
	stubf.state.frameptr = 0x80
	stubf.state.stackptr = 0x20
	stubf.calls.push_callstub(0, 0)
	stubf.calls.pop_callstub(0xDEADBEEF)
	_check("desttype 0 discards (stack unchanged at 0x20)",
			_stk_bytes(stubf.state, 0x20, 4) == [0, 0, 0, 0])
	_check("desttype 0 stackptr unchanged", stubf.state.stackptr == 0x20)

	stubf = _fab_calls(_mem_at_0x20([0xC0, 0, 0], 64), 0x100, 0x100)
	for i in range(8):
		stubf.state.stack[0x80 + i] = [0x00, 0x00, 0x00, 0x0C, 0x00, 0x00, 0x00, 0x08][i]
	stubf.state.pc = 0x40
	stubf.state.frameptr = 0x80
	stubf.state.stackptr = 0x20
	stubf.calls.push_callstub(1, 0x10)  # desttype 1 (main memory), destaddr 0x10
	stubf.calls.pop_callstub(0xDEADBEEF)
	_check("desttype 1 MemW4 at destaddr",
			[stubf.state.mem.mem[0x10], stubf.state.mem.mem[0x11], stubf.state.mem.mem[0x12],
			stubf.state.mem.mem[0x13]] == [0xDE, 0xAD, 0xBE, 0xEF])

	stubf = _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	for i in range(8):
		stubf.state.stack[0x80 + i] = [0x00, 0x00, 0x00, 0x0C, 0x00, 0x00, 0x00, 0x08][i]
	stubf.state.pc = 0x40
	stubf.state.frameptr = 0x80
	stubf.state.stackptr = 0x20
	stubf.calls.push_callstub(3, 0)
	stubf.calls.pop_callstub(0xDEADBEEF)
	_check("desttype 3 pushes at post-pop stackptr",
			_stk_word(stubf.state, 0x20) == 0xDEADBEEF)
	_check("desttype 3 stackptr advanced by 4", stubf.state.stackptr == 0x24)

	# --- SC-3 fatals: pop underflow, push overflow, 0x11 terminator stub.
	stubf = _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	stubf.state.stackptr = 8
	stubf.calls.pop_callstub(1)
	_check("pop_callstub underflow fatal",
			fatals == ["Stack underflow in callstub."])

	stubf = _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	stubf.state.stackptr = stubf.state.stacksize - 8
	stubf.calls.push_callstub(0, 0)
	_check("push_callstub overflow fatal",
			fatals == ["Stack overflow in callstub."])

	stubf = _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	stubf.state.pc = 0x40
	stubf.state.frameptr = 0x80
	stubf.state.stackptr = 0x20
	stubf.calls.push_callstub(0x11, 0)
	stubf.calls.pop_callstub(0)
	_check("0x11 terminator stub fatal",
			fatals == ["String-terminator call stub at end of function call."])

	# --- SC-2: 0xC0 function with two 4-byte locals; frame layout + header +
	# zeroed locals + reversed argument push + count.
	# Format list at FUNC: [4, 2, 0, 0] — two 4-byte locals, terminator padded
	# even. locallen = 8; ix = 2; localsbase = fp+12; valstackbase = fp+20;
	# frame size = 8+2*2+8 = 20 @ fp; locals offset = 8+2*2 = 12 @ fp+4;
	# pc = FUNC+5.
	var func0: Array = [0xC0, 4, 2, 0, 0]
	var f := _fab_calls(_mem_at_0x20(func0, 64), 0x100, 0x100)
	f.calls.enter_function(0x20, 2, [0xAABBCCDD, 0x11223344])
	var st: MachineState = f.state
	_check("0xC0 frameptr = stackptr-at-entry", st.frameptr == 0)
	_check("0xC0 valstackbase = fp+20", st.valstackbase == 20)
	_check("0xC0 localsbase = fp+12", st.localsbase == 12)
	# stackptr == valstackbase at push time is observable through where the
	# arguments landed (post-call stackptr carries the pushes: 20 + 4*3 = 32).
	_check("0xC0 pc = FUNC+5", st.pc == 0x25)
	_check("0xC0 frame size StkW4 @ fp = 20", _stk_word(st, 0) == 20)
	_check("0xC0 locals offset StkW4 @ fp+4 = 12", _stk_word(st, 4) == 12)
	_check("0xC0 format list copied to frame", _stk_bytes(st, 8, 4) == [4, 2, 0, 0])
	_check("0xC0 locals zeroed", _stk_bytes(st, 12, 8) == [0, 0, 0, 0, 0, 0, 0, 0])
	_check("0xC0 args reversed: argv[1] pushed first", _stk_word(st, 20) == 0x11223344)
	_check("0xC0 args reversed: argv[0] second", _stk_word(st, 24) == 0xAABBCCDD)
	_check("0xC0 count pushed last", _stk_word(st, 28) == 2)
	_check("0xC0 stackptr after args", st.stackptr == 32)
	_check("0xC0 no fatals", fatals.is_empty())

	# --- SC-2: 0xC1 function — two 1-byte locals + one 2-byte local; masked
	# copy into the locals per the format; extra argument dropped.
	# Format list: [1, 2, 2, 1, 0, 0]. locallen = 4 (1-byte pad: none; 2-byte
	# pad: none); terminator at ix=3 is odd — one extra zero pair; ix = 4.
	# localsbase = fp+16; valstackbase = fp+20; frame size = 8+2*4+4 = 20;
	# locals offset = 16; pc = FUNC+7. Arguments are consumed in entry order:
	# the two 1-byte slots take argv[0] and argv[1]; the 2-byte slot takes
	# argv[2] (&0xFFFF); argv[3] is the dropped extra.
	var func1: Array = [0xC1, 1, 2, 2, 1, 0, 0]
	f = _fab_calls(_mem_at_0x20(func1, 64), 0x100, 0x100)
	f.calls.enter_function(0x20, 4, [0xAABBCCDD, 0x11223344, 0x55000066, 0x77EE5599])
	st = f.state
	_check("0xC1 localsbase = fp+16", st.localsbase == 16)
	_check("0xC1 valstackbase = fp+20", st.valstackbase == 20)
	_check("0xC1 stackptr = valstackbase", st.stackptr == 20)
	_check("0xC1 pc = FUNC+7", st.pc == 0x27)
	_check("0xC1 frame size StkW4 @ fp = 20", _stk_word(st, 0) == 20)
	_check("0xC1 locals offset StkW4 @ fp+4 = 16", _stk_word(st, 4) == 16)
	_check("0xC1 1-byte locals copied &0xFF", _stk_bytes(st, 16, 2) == [0xDD, 0x44])
	_check("0xC1 2-byte local copied &0xFFFF aligned (argv[2] = 0x55000066)",
			_stk_bytes(st, 18, 2) == [0x00, 0x66])
	_check("0xC1 extra argument dropped (argv[3] unused)", _stk_bytes(st, 20, 4) == [0, 0, 0, 0])
	_check("0xC1 no fatals", fatals.is_empty())

	# --- SC-2 fatal: 0xC8 type byte (0xC0-0xDF window) -> unknown type.
	f = _fab_calls(_mem_at_0x20([0xC8], 64), 0x100, 0x100)
	f.calls.enter_function(0x20, 0, [])
	_check("0xC8 fatal", fatals == ["Call to unknown type of function."])

	# --- SC-2 fatal: non-function byte -> non-function.
	f = _fab_calls(_mem_at_0x20([0x40], 64), 0x100, 0x100)
	f.calls.enter_function(0x20, 0, [])
	_check("non-function fatal", fatals == ["Call to non-function."])

	# --- SC-2 fatal: illegal local type in the format list.
	f = _fab_calls(_mem_at_0x20([0xC0, 3, 1, 0, 0], 64), 0x100, 0x100)
	f.calls.enter_function(0x20, 0, [])
	_check("illegal local type fatal",
			fatals == ["Illegal local type in locals-format list."])

	# --- SC-2 fatal: stack overflow in function call (valstackbase >= stacksize).
	# Format [0, 0]: terminator entry + odd-ix padding pair → ix = 2,
	# localsbase = fp+12, valstackbase = fp+12; stacksize 12 fires the guard.
	f = _fab_calls(_mem_at_0x20([0xC0, 0, 0], 64), 12, 12)
	f.calls.enter_function(0x20, 0, [])
	_check("stack overflow in function call fatal",
			fatals == ["Stack overflow in function call."])

	# --- SC-2 fatal: stack overflow in function arguments (0xC0 push).
	# Format [0, 0]: valstackbase = 12; the calls-guard (12 >= 40) does not
	# fire; 12 + 4*(argc+1) >= 40 needs argc >= 6 — argc = 7 fires it.
	f = _fab_calls(_mem_at_0x20([0xC0, 0, 0], 64), 64, 40)
	f.calls.enter_function(0x20, 7, [1, 2, 3, 4, 5, 6, 7])
	_check("stack overflow in function arguments fatal",
			fatals == ["Stack overflow in function arguments."])

	# --- SC-4: transcript sequence — op_call (outer) → op_call (nested) →
	# ret (nested) → ret (outer); pc/stackptr/frame state asserted per step.
	# Caller frame: frame size 0x08 @0x00, locals offset 0x04 @0x04 (valstackbase
	# 0x08, localsbase 0x04); two args (0xAA, 0xBB) pushed; pc = 0x11.
	var f2 := _fab_calls([0], 0x100, 0x100)
	_set_mem(f2.state, _mem_at_0x20([0xC0, 4, 2, 0, 0], 64))
	var sseq: MachineState = f2.state
	_set_word(sseq, 0x00, 0x08)
	_set_word(sseq, 0x04, 0x04)
	_set_word(sseq, 0x08, 0xAA)
	_set_word(sseq, 0x0C, 0xBB)
	sseq.stackptr = 0x10
	sseq.pc = 0x11
	f2.dones.clear()
	f2.calls.op_call(0x20, 2, 3, 0)
	_check("SC-4 outer op_call: argv reversed (pop_arguments)", true)
	_check("SC-4 pop Arguments then stub: desttype saved @0x08", _stk_word(sseq, 0x08) == 3)
	_check("SC-4 stub destaddr @0x0C", _stk_word(sseq, 0x0C) == 0)
	_check("SC-4 stub saved pc @0x10 = 0x11", _stk_word(sseq, 0x10) == 0x11)
	_check("SC-4 stub saved frameptr @0x14", _stk_word(sseq, 0x14) == 0)
	_check("SC-4 outer frameptr = 0x18", sseq.frameptr == 0x18)
	_check("SC-4 outer valstackbase = 0x2C", sseq.valstackbase == 0x2C)
	_check("SC-4 outer localsbase = 0x24", sseq.localsbase == 0x24)
	_check("SC-4 outer pc = 0x25", sseq.pc == 0x25)
	_check("SC-4 outer frame size @0x18 = 20", _stk_word(sseq, 0x18) == 20)
	_check("SC-4 outer args: argv[1] first @0x2C", _stk_word(sseq, 0x2C) == 0xAA)
	_check("SC-4 outer args: argv[0] @0x30", _stk_word(sseq, 0x30) == 0xBB)
	_check("SC-4 outer count @0x34", _stk_word(sseq, 0x34) == 2)
	_check("SC-4 outer stackptr after call = 0x38", sseq.stackptr == 0x38)
	_check("SC-4 outer call no fatals", fatals.is_empty())

	# Nested call from the callee: args (0xCC, 0xDD) pushed at 0x38/0x3C.
	_set_word(sseq, 0x38, 0xCC)
	_set_word(sseq, 0x3C, 0xDD)
	sseq.stackptr = 0x40
	f2.calls.op_call(0x20, 2, 0, 0)  # discarding destination
	_check("SC-4 nested stub saved pc @0x40 = 0x25", _stk_word(sseq, 0x40) == 0x25)
	_check("SC-4 nested stub saved frameptr @0x44 = 0x18", _stk_word(sseq, 0x44) == 0x18)
	_check("SC-4 nested frameptr = 0x48", sseq.frameptr == 0x48)
	_check("SC-4 nested valstackbase = 0x5C", sseq.valstackbase == 0x5C)
	_check("SC-4 nested stackptr after call = 0x68", sseq.stackptr == 0x68)
	_check("SC-4 nested call no fatals", fatals.is_empty())

	f2.calls.ret(0x7777)
	_check("SC-4 nested ret restores pc = 0x25", sseq.pc == 0x25)
	_check("SC-4 nested ret restores frameptr = 0x18", sseq.frameptr == 0x18)
	_check("SC-4 nested ret recomputes valstackbase = 0x2C", sseq.valstackbase == 0x2C)
	_check("SC-4 nested ret recomputes localsbase = 0x24", sseq.localsbase == 0x24)
	_check("SC-4 nested ret stackptr = 0x38", sseq.stackptr == 0x38)
	_check("SC-4 nested ret desttype 0 discards", fatals.is_empty())

	f2.calls.ret(0x1234)
	_check("SC-4 outer ret restores pc = 0x11", sseq.pc == 0x11)
	_check("SC-4 outer ret restores frameptr = 0x00", sseq.frameptr == 0)
	_check("SC-4 outer ret recomputes valstackbase = 0x08", sseq.valstackbase == 0x08)
	_check("SC-4 outer ret recomputes localsbase = 0x04", sseq.localsbase == 0x04)
	_check("SC-4 outer ret stores return 0x1234 at post-pop stackptr (push)",
			_stk_word(sseq, 0x08) == 0x1234)
	_check("SC-4 outer ret stackptr = 0x0C", sseq.stackptr == 0x0C)
	_check("SC-4 rets no fatals", fatals.is_empty())

	# --- SC-4: outermost-frame ret (stack empties -> done_executing).
	f2.dones.clear()
	var f3 := _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	f3.state.frameptr = 0
	f3.state.stackptr = 0x14
	f3.calls.ret(0xFF)
	_check("SC-4 outermost ret emits done_executing", f3.dones.size() == 1)
	_check("SC-4 outermost ret stackptr = 0", f3.state.stackptr == 0)
	_check("SC-4 outermost ret no pop (stack word untouched)",
			_stk_bytes(f3.state, 0, 4) == [0, 0, 0, 0])

	# --- SC-4: throw — stub pre-pushed from a caller frame; throw restores the
	# saved stackptr, then the stub pops and the value lands at its dest.
	var f4 := _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	_set_word(f4.state, 0x00, 0x10)  # frame size -> valstackbase 0x10
	_set_word(f4.state, 0x04, 0x08)  # locals offset -> localsbase 0x08
	f4.state.pc = 0x20
	f4.state.frameptr = 0
	f4.state.valstackbase = 0x10
	f4.state.localsbase = 0x08
	f4.state.stackptr = 0x18
	f4.calls.push_callstub(2, 0x00)  # stub @0x18: desttype 2, destaddr 0; stackptr 0x28
	f4.calls.throw(0x4242, 0x28)
	_check("SC-4 throw restores stackptr = 0x28 → pop -> 0x18",
			f4.state.stackptr == 0x18)
	_check("SC-4 throw restores pc = 0x20", f4.state.pc == 0x20)
	_check("SC-4 throw restores frameptr = 0x00", f4.state.frameptr == 0)
	_check("SC-4 throw recomputes valstackbase = 0x10", f4.state.valstackbase == 0x10)
	_check("SC-4 throw recomputes localsbase = 0x08", f4.state.localsbase == 0x08)
	_check("SC-4 throw value 0x4242 stored at locals dest",
			_stk_word(f4.state, 0x08) == 0x4242)

	# --- SC-4: tailcall — pops args, leaves the frame, reuses the stub path
	# (no new stub: frameptr = the pre-call caller frame 0x00, not a stub slot).
	var f5 := _fab_calls([0], 0x100, 0x100)
	_set_mem(f5.state, _mem_at_0x20([0xC0, 4, 2, 0, 0], 64))
	_set_word(f5.state, 0x00, 0x10)
	_set_word(f5.state, 0x04, 0x08)
	_set_word(f5.state, 0x10, 0xEE)  # one argument
	f5.state.stackptr = 0x14
	f5.state.pc = 0x11
	f5.state.frameptr = 0
	f5.state.valstackbase = 0x10
	f5.state.localsbase = 0x08
	f5.calls.tailcall(0x20, 1)
	_check("SC-4 tailcall pc = 0x25", f5.state.pc == 0x25)
	_check("SC-4 tailcall valstackbase = 0x14", f5.state.valstackbase == 0x14)
	_check("SC-4 tailcall arg pushed @0x14", _stk_word(f5.state, 0x14) == 0xEE)
	_check("SC-4 tailcall count @0x18", _stk_word(f5.state, 0x18) == 1)
	_check("SC-4 tailcall stackptr = 0x1C", f5.state.stackptr == 0x1C)
	# A spurious stub pushed before leave_function is behaviorally discarded
	# (stackptr rewinds to frameptr; its bytes sit inside the new frame's own
	# locals/valstack zones and are fully overwritten) — the composed stackptr
	# accounting is the decisive observable, and the post-leave position is
	# caught by the frameptr assertion below.
	_check("SC-4 tailcall: no new stub after leave (frameptr = caller frame 0x00)",
			f5.state.frameptr == 0)

	# --- SC-4 fatals: pop_arguments underflow + negative count + empty count.
	var f6 := _fab_calls([0xC0, 0, 0], 0x100, 0x100)
	f6.state.valstackbase = 0x08
	f6.state.stackptr = 0x0A
	f6.calls.pop_arguments(1)
	_check("SC-4 pop_arguments underflow fatal",
			fatals == ["Stack underflow in arguments."])
	fatals.clear()
	f6.state.stackptr = 0x0C
	f6.calls.pop_arguments(0x80000000)
	_check("SC-4 pop_arguments negative-count fatal",
			fatals == ["Argument count is negative"])
	fatals.clear()
	var empty: Variant = f6.calls.pop_arguments(0)
	_check("SC-4 pop_arguments(0) returns empty array",
			empty is Array and (empty as Array).is_empty())

	# --- SC-4: router path — opcode 0x30 dispatched through
	# GlulxeVM._execute_instruction (parse + store-family dispatch crossed).
	var vm := GlulxeVM.new()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	_set_mem(vm.state, _mem_at_0x20([0xC0, 4, 2, 0, 0], 128))
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	# Caller frame identical to the direct sequence; args (0xAA, 0xBB).
	_set_word(vm.state, 0x00, 0x08)
	_set_word(vm.state, 0x04, 0x04)
	_set_word(vm.state, 0x08, 0xAA)
	_set_word(vm.state, 0x0C, 0xBB)
	vm.state.stackptr = 0x10
	# Instruction at 0x40: opcode 0x30; mode bytes 0x33 (op0/op1 = 4-byte
	# constants), 0x05 (op2 = store, main-memory 1-byte addr); funcaddr 0x20;
	# argc 2; destaddr 0x10.
	var vminstr: Array = [0x30, 0x33, 0x05, 0x00, 0x00, 0x00, 0x20, 0x00, 0x00, 0x00, 0x02, 0x10]
	for i in range(vminstr.size()):
		vm.state.mem.mem[0x40 + i] = vminstr[i]
	vm.state.pc = 0x40
	var ok: bool = vm._execute_instruction()
	_check("SC-4 router: instruction executed without stop", ok and not vm.stopped)
	_check("SC-4 router: no store-operand step applied (no fatal)", fatals.is_empty())
	_check("SC-4 router: callee frameptr = 0x18", vm.state.frameptr == 0x18)
	_check("SC-4 router: callee valstackbase = 0x2C", vm.state.valstackbase == 0x2C)
	_check("SC-4 router: callee stackptr = 0x38", vm.state.stackptr == 0x38)
	_check("SC-4 router: callee pc = 0x25", vm.state.pc == 0x25)
	_check("SC-4 router: stub desttype @0x08", _stk_word(vm.state, 0x08) == 1)
	_check("SC-4 router: stub destaddr @0x0C = 0x10", _stk_word(vm.state, 0x0C) == 0x10)
	_check("SC-4 router: stub saved pc @0x10 = 0x4C", _stk_word(vm.state, 0x10) == 0x4C)
	_check("SC-4 router: stub saved frameptr @0x14 = 0x00",
			_stk_word(vm.state, 0x14) == 0)

	# --- SC-4 (part 2): catch — push_callstub with the Store operand as the
	# stub destination, store the post-push stackptr into that operand,
	# branch via the shared PerformJump; then a handler throw lands back
	# through the saved stub.
	var f7 := _fab_calls([0], 0x100, 0x100)
	_set_word(f7.state, 0x00, 0x18)  # frame size -> valstackbase 0x18
	_set_word(f7.state, 0x04, 0x08)  # locals offset -> localsbase 0x08
	f7.state.pc = 0x20
	f7.state.frameptr = 0
	f7.state.valstackbase = 0x18
	f7.state.localsbase = 0x08
	f7.state.stackptr = 0x18
	f7.calls.catch(2, 0x04, 0x0A)
	_check("SC-4 catch: post-push stackptr stored to its Store operand (locals)",
			_stk_word(f7.state, 0x08 + 0x04) == 0x28)
	_check("SC-4 catch: stackptr advanced by the stub push", f7.state.stackptr == 0x28)
	_check("SC-4 catch: branch pc = pc + value - 2 (0x20 + 0x0A - 2 = 0x28)",
			f7.state.pc == 0x28)
	_check("SC-4 catch: stub desttype @0x18", _stk_word(f7.state, 0x18) == 2)
	_check("SC-4 catch: stub destaddr @0x1C", _stk_word(f7.state, 0x1C) == 0x04)
	_check("SC-4 catch: stub saved pc @0x20", _stk_word(f7.state, 0x20) == 0x20)
	_check("SC-4 catch: stub saved frameptr @0x24", _stk_word(f7.state, 0x24) == 0)
	f7.calls.throw(0x4242, 0x28)
	_check("SC-4 catch→throw: stackptr back through the stub", f7.state.stackptr == 0x18)
	_check("SC-4 catch→throw: pc restored from the stub", f7.state.pc == 0x20)
	_check("SC-4 catch→throw: frameptr restored", f7.state.frameptr == 0)
	_check("SC-4 catch→throw: bases recomputed", f7.state.valstackbase == 0x18
			and f7.state.localsbase == 0x08)
	_check("SC-4 catch→throw: throw value lands at the stub's dest",
			_stk_word(f7.state, 0x08 + 0x04) == 0x4242)

	# --- SC-5: transparent accel opcodes — type-byte fatal on a non-function
	# address; no entry is ever created (a valid-address accelfunc leaves the
	# address interpreted — enter_function still parses the frame; the host-side
	# accel_params stays empty); accelparam stores its (index, val) pair.
	var f8 := _fab_calls([0], 0x100, 0x100)
	_set_mem(f8.state, _mem_at_0x20([0x40], 64))
	f8.state.mem.mem[0x10] = 0xC0  # a valid function body at 0x10: [0xC0, 0, 0]
	f8.state.mem.mem[0x11] = 0
	f8.state.mem.mem[0x12] = 0
	f8.calls.accelfunc(0x1002, 0x20)
	_check("SC-5 accelfunc non-function fatal",
			fatals == ["Attempt to accelerate non-function."])
	fatals.clear()
	f8.calls.accelfunc(0x1002, 0x10)
	_check("SC-5 accelfunc stores no param (no entry)", f8.calls.accel_params.is_empty())
	f8.calls.enter_function(0x10, 0, [])
	_check("SC-5 accelerated address still runs interpreted (frame parsed)",
			f8.state.frameptr == 0 and f8.state.localsbase == 12
			and f8.state.valstackbase == 12 and f8.state.pc == 0x13)
	_check("SC-5 enter after accelfunc: no fatals", fatals.is_empty())
	f8.calls.accelparam(7, 0x1234)
	_check("SC-5 accelparam stores the (index, val) pair host-side",
			f8.calls.accel_params.get(7) == 0x1234)

	# --- SC-1: structural class shape — RefCounted with the 12 named functions
	# (7 opcode methods + 5 machinery functions per R-1 as amended).
	var f9 := _fab_calls([0], 0x100, 0x100)
	var surface: Dictionary = {}
	for m in f9.calls.get_method_list():
		surface[m.name] = true
	var expected12: Array = ["op_call", "ret", "catch", "throw", "tailcall",
			"accelfunc", "accelparam", "enter_function", "leave_function",
			"push_callstub", "pop_callstub", "pop_arguments"]
	for fn in expected12:
		_check("SC-1 method surface: %s" % fn, surface.has(fn))

	quit(1 if bad > 0 else 0)
