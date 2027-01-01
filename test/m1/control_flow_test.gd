# Jump/control golden-vector harness — inform7-godot#20.
# Tier: pr-validation — per-spec tag: pr-validation-ig20 (code-specific change
# test; runs on demand via the parent rig, never a default run):
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/control_flow_test.gd
# Vector groups land per plan item: item 1 SC-3/SC-5, item 2 SC-2, item 3 SC-4/SC-1.
# The SC-5 fabrication route (spec-stated): the 16-byte call stub (desttype@+0,
# destaddr@+4, newpc@+8, newframeptr@+12 — funcs.c layout, stack-plane big-endian)
# and the restored frame's first two words are written directly onto the
# MachineState stack plane; push_callstub itself is Not-Included.

extends SceneTree

const MachineState = preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory = preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const StoreTarget = preload("res://addons/glulxe_gd/vm/StoreTarget.gd")
const CallOps = preload("res://addons/glulxe_gd/vm/CallOps.gd")
const ControlFlowOps = preload("res://addons/glulxe_gd/vm/ControlFlowOps.gd")

var checks: int = 0
var failures: int = 0


func check(label: String, got: Variant, want: Variant, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: %s (got %s, want %s)" % [label, str(got), str(want)])


func fab_state(mem_bytes: int = 8192, stack_bytes: int = 4096) -> MachineState:
	var st: MachineState = MachineState.new()
	st.mem = GlulxMemory.new()
	st.mem.mem = PackedByteArray()
	st.mem.mem.resize(mem_bytes)
	st.stack = PackedByteArray()
	st.stack.resize(stack_bytes)
	return st


func stk_w4(st: MachineState, addr: int, val: int) -> void:
	st.stack[addr] = (val >> 24) & 0xFF
	st.stack[addr + 1] = (val >> 16) & 0xFF
	st.stack[addr + 2] = (val >> 8) & 0xFF
	st.stack[addr + 3] = val & 0xFF


## Writes a 16-byte stub ending at addr_top (its sixteen bytes occupy
## addr_top-16 .. addr_top-1) plus the restored frame's first two words at
## frame_addr, per funcs.c: desttype@+0, destaddr@+4, newpc@+8, newframeptr@+12.
func write_stub(st: MachineState, addr_top: int, desttype: int, destaddr: int,
		newpc: int, newframeptr: int) -> void:
	stk_w4(st, addr_top - 16, desttype)
	stk_w4(st, addr_top - 12, destaddr)
	stk_w4(st, addr_top - 8, newpc)
	stk_w4(st, addr_top - 4, newframeptr)


## SC-5 fabrication helper: state with a stub at frameptr-16, stackptr = frameptr,
## and the restored frame's first two words (valstack/locals sizes) at frameptr.
func fab_stubs_state(desttype: int, destaddr: int) -> MachineState:
	var st: MachineState = fab_state()
	const FRAME := 500       # the current frame the jump-return tears down
	const RESTORED := 300    # the frame the stub's newframeptr restores
	st.frameptr = FRAME
	st.stackptr = FRAME
	write_stub(st, FRAME, desttype, destaddr, 4711, RESTORED)
	stk_w4(st, RESTORED, 32)   # restored frame: valstackbase = RESTORED + 32
	stk_w4(st, RESTORED + 4, 16)  # restored frame: localsbase = RESTORED + 16
	return st


const RESTORED := 300


func _initialize() -> void:
	# ---------------- SC-3: branch arithmetic + the 0/1 return convention ----------------
	var st: MachineState = fab_state()
	var calls: RefCounted = CallOps.new(st, StoreTarget.new(st))
	var control: RefCounted = ControlFlowOps.new(st, st.mem, calls)

	# Offset 5: pc = pc + 5 - 2 = pc + 3.
	st.pc = 100
	control.jump(5)
	check("jump(5) sets pc = pc+3", st.pc, 103, st.pc == 103)

	# Offset 0 with a present stub: leave_function() then pop_callstub(0).
	st = fab_state()
	calls = CallOps.new(st, StoreTarget.new(st))
	control = ControlFlowOps.new(st, st.mem, calls)
	st.frameptr = 500
	st.stackptr = 500
	write_stub(st, 500, 1, 1200, 4711, RESTORED)
	stk_w4(st, RESTORED, 32)
	stk_w4(st, RESTORED + 4, 16)
	st.pc = 999  # irrelevant to the return path; the stub's newpc wins
	control.jump(0)
	check("jump(0) pops the stub: pc = stub newpc", st.pc, 4711, st.pc == 4711)
	check("jump(0): leave_function set stackptr from frameptr, stub popped", st.stackptr, 484, st.stackptr == 484)

	# Offset 1 with a present stub: leave_function() then pop_callstub(1) —
	# the return value 1 lands at the stub's destination (desttype 1 = main memory).
	st = fab_state()
	calls = CallOps.new(st, StoreTarget.new(st))
	control = ControlFlowOps.new(st, st.mem, calls)
	st.frameptr = 500
	st.stackptr = 500
	write_stub(st, 500, 1, 1200, 4711, RESTORED)
	stk_w4(st, RESTORED, 32)
	stk_w4(st, RESTORED + 4, 16)
	var done_count: int = 0
	control.done_executing.connect(func() -> void: done_count += 1)
	control.jump(1)
	check("jump(1) pops the stub: pc restored", st.pc, 4711, st.pc == 4711)
	check("jump(1) return value 1 lands at stub destaddr 1200 (mem, big-endian)",
			st.mem.read4(1200), 1, st.mem.read4(1200) == 1)
	check("jump(1) restores frameptr = newframeptr", st.frameptr, 300, st.frameptr == 300)
	check("jump(1) recomputes valstackbase = frameptr + Stk4(frameptr)", st.valstackbase, 332, st.valstackbase == 332)
	check("jump(1) recomputes localsbase = frameptr + Stk4(frameptr+4)", st.localsbase, 316, st.localsbase == 316)
	check("jump(1) with a present stub emits no done_executing", done_count, 0, done_count == 0)

	# Offsets 0/1 with an empty call stack: done_executing, no pop_callstub.
	for off in [0, 1]:
		st = fab_state()
		calls = CallOps.new(st, StoreTarget.new(st))
		control = ControlFlowOps.new(st, st.mem, calls)
		st.frameptr = 0
		st.stackptr = 40
		st.pc = 200
		var fired: Array = []
		control.done_executing.connect(func() -> void: fired.append(true))
		control.jump(off)
		check("jump(%d) empty stack fires done_executing" % off, fired.size(), 1, fired.size() == 1)
		check("jump(%d) empty stack leaves stackptr at 0" % off, st.stackptr, 0, st.stackptr == 0)
		check("jump(%d) empty stack does not touch pc (no pop_callstub)" % off, st.pc, 200, st.pc == 200)

	# Router path: opcode 0x20 (jump) dispatches through GlulxeVM — the wired
	# registration crosses the module boundary (row 0x20, LL form: constant offset).
	const GlulxeVM = preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
	var vm: RefCounted = GlulxeVM.new()
	vm.state.mem.mem.resize(8192)
	vm.state.stack.resize(4096)
	vm.state.pc = 200
	# bytes: opcode 0x20, one operand in mode 3 (4-byte constant): 0x00 0x05.
	vm.state.mem.write1(200, 0x20)
	vm.state.mem.write1(201, 0x03)
	vm.state.mem.write4(202, 5)
	var keep: bool = vm._execute_instruction()
	check("router dispatches op_jump (no stop)", keep, true, keep == true)
	check("router path: parsed pc = 206, jump(5) applied -> 209", vm.state.pc, 209, vm.state.pc == 209)
	check("router path raised no fatal", vm.stopped, false, vm.stopped == false)
	var vm_done: Array = []
	vm.control.done_executing.connect(func() -> void: vm_done.append(true))
	vm.control.done_executing.emit()  # the wiring's normal-stop forwarder
	check("VM done_executing forwarder sets stopped without a fatal", vm.stopped, true, vm.stopped == true)
	vm.stopped = false

	# ---------------- SC-5: the pop_callstub delegation surface (CallOps) ----------------
	# Underflow guard: stackptr < 16 -> exactly one fatal, state unchanged.
	var fatals: Array = []
	st = fab_state()
	var sc: RefCounted = CallOps.new(st, StoreTarget.new(st))
	sc.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	st.stackptr = 12
	sc.pop_callstub(0)
	check("pop_callstub stackptr<16 fatal message", fatals, ["Stack underflow in callstub."],
			fatals == ["Stack underflow in callstub."])
	check("pop_callstub underflow leaves stackptr unchanged", st.stackptr, 12, st.stackptr == 12)

	# Default-arm stub (desttype 1, main memory): field-exact consumption.
	fatals = []
	st = fab_stubs_state(1, 1200)
	sc = CallOps.new(st, StoreTarget.new(st))
	sc.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	sc.pop_callstub(7)
	check("pop_callstub: pc = stub newpc", st.pc, 4711, st.pc == 4711)
	check("pop_callstub: frameptr = stub newframeptr", st.frameptr, RESTORED, st.frameptr == RESTORED)
	check("pop_callstub: valstackbase recompute", st.valstackbase, RESTORED + 32, st.valstackbase == RESTORED + 32)
	check("pop_callstub: localsbase recompute", st.localsbase, RESTORED + 16, st.localsbase == RESTORED + 16)
	check("pop_callstub: stackptr pops 16 bytes", st.stackptr, 484, st.stackptr == 484)
	check("pop_callstub default arm: return value 7 stored at destaddr 1200",
			st.mem.read4(1200), 7, st.mem.read4(1200) == 7)
	check("pop_callstub default arm raised no fatal", fatals, [], fatals.is_empty())

	# 0x11 terminator stub: exact reference fatal string; consume one stub.
	fatals = []
	st = fab_stubs_state(0x11, 0)
	sc = CallOps.new(st, StoreTarget.new(st))
	sc.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	sc.pop_callstub(0)
	check("pop_callstub 0x11 fatal message", fatals, ["String-terminator call stub at end of function call."],
			fatals == ["String-terminator call stub at end of function call."])
	check("pop_callstub 0x11 consumed the stub (pc = newpc)", st.pc, 4711, st.pc == 4711)

	# String-restart arms (0x10/0x12/0x13/0x14): exactly one fatal naming the
	# pending string family (the reference restarts streams there — the arms are
	# unreachable until the string family lands; spec Not-Included + R-4).
	for arm in [0x10, 0x12, 0x13, 0x14]:
		fatals = []
		st = fab_stubs_state(arm, 1)
		sc = CallOps.new(st, StoreTarget.new(st))
		sc.fatal.connect(func(msg: String) -> void: fatals.append(msg))
		sc.pop_callstub(0)
		check("pop_callstub string arm 0x%02X raises exactly one fatal" % arm, fatals.size(), 1, fatals.size() == 1)
		check("pop_callstub string arm 0x%02X: no default-arm store" % arm,
				st.mem.read4(1200), 0, st.mem.read4(1200) == 0)

	# ---------------- SC-2: the full signed/unsigned comparison split ----------------
	# Inputs are unsign-32 values (-1 arrives as 0xFFFFFFFF, per the harness
	# convention); taken -> pc = base + offset - 2; not-taken -> pc unchanged.
	# Each of the eight comparison opcodes is asserted on BOTH a taken and a
	# not-taken path (spec SC-2 instrument), incl. the 0x80000000/1 boundary pair
	# in both directions for both families.
	const CMP_OFFSET := 5
	var cmp_fail_cases := 0

	# Helper per vector: fresh state, pc = 100, call, record (taken, pc).
	# Built inline below via fresh control per case to keep the group readable.
	for pair in [
		["jlt", 0xFFFFFFFF, 0, true, -1],      # signed -1 < 0 -> taken
		["jlt", 0, 0xFFFFFFFF, false, -1],     # signed 0 < -1 -> not
		["jge", 0, 0xFFFFFFFF, true, -1],      # signed 0 >= -1 -> taken
		["jge", 0xFFFFFFFF, 0, false, -1],     # signed -1 >= 0 -> not
		["jgt", 0, 0xFFFFFFFF, true, -1],
		["jgt", 0xFFFFFFFF, 0, false, -1],
		["jle", 0xFFFFFFFF, 0, true, -1],
		["jle", 0, 0xFFFFFFFF, false, -1],
		["jltu", 0, 0xFFFFFFFF, true, -1],     # unsigned 0 < max -> taken
		["jltu", 0xFFFFFFFF, 0, false, -1],    # unsigned max < 0 -> not
		["jgeu", 0xFFFFFFFF, 0, true, -1],
		["jgeu", 0, 0xFFFFFFFF, false, -1],
		["jgtu", 0xFFFFFFFF, 0, true, -1],
		["jgtu", 0, 0xFFFFFFFF, false, -1],
		["jleu", 0, 0xFFFFFFFF, true, -1],
		["jleu", 0xFFFFFFFF, 0, false, -1],
		["jlt", 0x80000000, 1, true, 0],       # signed -2^31 < 1 -> taken
		["jlt", 1, 0x80000000, false, 0],
		["jge", 1, 0x80000000, true, 0],
		["jge", 0x80000000, 1, false, 0],
		["jgt", 1, 0x80000000, true, 0],
		["jgt", 0x80000000, 1, false, 0],
		["jle", 0x80000000, 1, true, 0],
		["jle", 1, 0x80000000, false, 0],
		["jltu", 1, 0x80000000, true, 0],      # unsigned 1 < 2^31 -> taken
		["jltu", 0x80000000, 1, false, 0],
		["jgeu", 0x80000000, 1, true, 0],
		["jgeu", 1, 0x80000000, false, 0],
		["jgtu", 0x80000000, 1, true, 0],
		["jgtu", 1, 0x80000000, false, 0],
		["jleu", 1, 0x80000000, true, 0],
		["jleu", 0x80000000, 1, false, 0],
	]:
		var cstate: MachineState = fab_state()
		var ccalls: RefCounted = CallOps.new(cstate, StoreTarget.new(cstate))
		var cctl: RefCounted = ControlFlowOps.new(cstate, cstate.mem, ccalls)
		var base: int = 100
		cstate.pc = base
		cctl.call(pair[0], pair[1], pair[2], CMP_OFFSET)
		var want: int = base + CMP_OFFSET - 2 if pair[3] else base
		check("%s(%s,%s) %s" % [pair[0], pair[1], pair[2], "taken" if pair[3] else "not-taken"],
				cstate.pc, want, cstate.pc == want)
		if cstate.pc != want:
			cmp_fail_cases += 1
	check("SC-2 comparison vectors all evaluated", cmp_fail_cases, 0, cmp_fail_cases == 0)

	# ---------------- SC-4: equality/zero comparisons + the unconditional/absolute jumps ----------------
	# jeq/jne on both paths; jz/jnz on both paths (zero operand and nonzero) —
	# per the spec instrument's shape: jeq(a,b,offset), jz(cond,offset).
	# taken -> pc = base + offset - 2; not-taken -> pc unchanged.
	for vec in [
		["jeq", [7, 7, CMP_OFFSET], true],
		["jeq", [7, 8, CMP_OFFSET], false],
		["jne", [7, 8, CMP_OFFSET], true],
		["jne", [7, 7, CMP_OFFSET], false],
		["jz", [0, CMP_OFFSET], true],
		["jz", [9, CMP_OFFSET], false],
		["jnz", [9, CMP_OFFSET], true],
		["jnz", [0, CMP_OFFSET], false],
	]:
		var estate: MachineState = fab_state()
		var ecalls: RefCounted = CallOps.new(estate, StoreTarget.new(estate))
		var ectl: RefCounted = ControlFlowOps.new(estate, estate.mem, ecalls)
		estate.pc = 100
		ectl.callv(vec[0], vec[1])
		var ewant: int = 100 + CMP_OFFSET - 2 if vec[2] else 100
		check("%s%s %s" % [vec[0], vec[1], "taken" if vec[2] else "not-taken"],
				estate.pc, ewant, estate.pc == ewant)

	var jstate: MachineState = fab_state()
	var jcalls: RefCounted = CallOps.new(jstate, StoreTarget.new(jstate))
	var jctl: RefCounted = ControlFlowOps.new(jstate, jstate.mem, jcalls)
	jstate.pc = 100
	jctl.jump(5)
	check("jump(5) = pc + offset - 2 (SC-4 contract)", jstate.pc, 103, jstate.pc == 103)
	jstate.pc = 100
	jctl.jumpabs(4242)
	check("jumpabs(4242) sets pc = addr exactly (no -2)", jstate.pc, 4242, jstate.pc == 4242)

	# ---------------- SC-1: the structural class shape ----------------
	# 14 named methods on the RefCounted instance; each mutates MachineState in
	# place (no boolean-return contract — the structural instrument runs the
	# method-surface enumeration here and the agent's file fact check records
	# class_name/extends/in-place routing).
	const EXPECTED_METHODS := [
		"jump", "jumpabs", "jz", "jnz", "jeq", "jne",
		"jlt", "jge", "jgt", "jle", "jltu", "jgeu", "jgtu", "jleu",
	]
	var sstate: MachineState = fab_state()
	var scalls: RefCounted = CallOps.new(sstate, StoreTarget.new(sstate))
	var sctl: RefCounted = ControlFlowOps.new(sstate, sstate.mem, scalls)
	var got_names: Array = []
	for m in EXPECTED_METHODS:
		if sctl.has_method(m):
			got_names.append(m)
	check("SC-1: all 14 named methods present", got_names, EXPECTED_METHODS,
			got_names == EXPECTED_METHODS)
	check("SC-1: ControlFlowOps is a RefCounted instance", sctl is RefCounted, true, sctl is RefCounted)
	# The no-boolean-return contract, exercised: the method's return is nil and
	# the effect applied in place (taken jeq(0,0) mutated pc directly). In the
	# RED state the 14-name enumeration above is the stated failure; this pair
	# becomes exercisable once jeq exists.
	if sctl.has_method("jeq"):
		sstate.pc = 100
		var ret: Variant = sctl.jeq(0, 0, CMP_OFFSET)
		check("SC-1: method returns nil (no boolean-return contract)", ret, null, ret == null)
		check("SC-1: taken jeq(0,0) mutated MachineState.pc in place", sstate.pc, 103, sstate.pc == 103)

	if failures == 0:
		print("ControlFlowTest: %d checks passed" % checks)
		quit(0)
	else:
		print("ControlFlowTest: %d/%d checks FAILED" % [failures, checks])
		quit(1)
