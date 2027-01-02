# StringOps/CallOps print-chain harness — inform7-godot#37 (M1 string-on-string
# print chains: funcs.c's pop_callstub_string + the pop_callstub string-restart
# arms, string.c's Filter-mode print routing, the E1 indirect-reference leaves
# 0x08-0x0B).
# Tier: pr-validation — per-spec tag: pr-validation-ig37 (code-specific change
# test; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_chains_test.gd
# Behavior asserted (SC-1, item 1): pop_callstub_string exists on the delivered
# CallOps machinery, the stub fields round-trip, and the pop_callstub restart
# arms (0x10/0x12/0x13/0x14) delegate to the injected strings owner — no
# pending-string fatal. Sections carried by items 2-3 join the tag.
# Reference ground: .tools/ref-terp/src/glulxe/funcs.c 243-311,
# .tools/ref-terp/src/glulxe/string.c — never edited to make an assertion pass.

extends SceneTree

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const StoreTarget := preload("res://addons/glulxe_gd/vm/StoreTarget.gd")
const CallOps := preload("res://addons/glulxe_gd/vm/CallOps.gd")
const ControlFlowOps := preload("res://addons/glulxe_gd/vm/ControlFlowOps.gd")
const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const GlkShim := preload("res://addons/glulxe_gd/glk/GlkShim.gd")

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _set_mem(st: MachineState, arr: Array) -> void:
	st.mem.mem.resize(arr.size())
	for i in range(arr.size()):
		var b: Variant = arr[i]
		st.mem.mem[i] = 0 if b == null else b


## Fabricated MachineState + wired CallOps (the call_ops_test fabricator shape):
## fatal recorded into `fatals`, done recorded into `dones`.
func _fab_calls() -> Dictionary:
	var st: MachineState = MachineState.new()
	st.mem = GlulxMemory.new()
	_set_mem(st, [0xC0, 0, 0])
	st.stack.resize(0x100)
	st.stacksize = 0x100
	st.stackptr = 0
	st.valstackbase = 0
	st.localsbase = 0
	st.frameptr = 0
	st.pc = 0
	var store: StoreTarget = StoreTarget.new(st)
	var calls: CallOps = CallOps.new(st, store)
	calls.control = ControlFlowOps.new(st, st.mem, calls)
	fatals.clear()
	calls.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return {"state": st, "calls": calls}


## Stack-plane word view (big-endian; call_ops_test convention).
func _stk_word(st: MachineState, addr: int) -> int:
	return (st.stack[addr] << 24) | (st.stack[addr + 1] << 16) \
			| (st.stack[addr + 2] << 8) | st.stack[addr + 3]


## The restart-delegation capture stand-in — duck-typed by the untyped
## `strings` injection (the DI capture-callables pattern; the #24 harness
## precedent). Records the restarted stream surface per pop_callstub arm.
class RestartCapture extends RefCounted:
	var restarted: Array = []

	func stream_string(addr: int, inmiddle: int, bitnum: int) -> void:
		restarted.append(["string", addr, inmiddle, bitnum])

	func stream_num(val: int, inmiddle: int, charnum: int) -> void:
		restarted.append(["num", val, inmiddle, charnum])


## The op_glk put_char argument stack (selector id then arg count pop from the
## value stack): peek arg0, glk(SEL_PUT_CHAR, 1), ret — the emitting filter
## body (the C filter's glk_put_char analogue; static one-opcode form).
## 0x51 stkpeek: mode byte 0x81 (load small const, store push), payload 0x01.
## 0x130 glk (two-byte 0x81 0x30): mode byte 0x13 (low nibble = the selector's
## 4-byte-const load — mode 1 sign-extends a 1-byte const, so the selector
## rides mode 3 — high nibble = the arg-count small-const load) and the store
## mode byte 0x00 (discard); payloads 0x00 0x00 0x00 0x80
## (GlkShim.SEL_PUT_CHAR) and 0x01 (nargs).
## 0x31 ret: mode byte 0x01 (small const 0), payload 0x00.
const EMIT_FILTER: Array = [0xC0, 0x00, 0x00,
		0x51, 0x81, 0x01,
		0x81, 0x30, 0x13, 0x00, 0x00, 0x00, 0x00, 0x80, 0x01,
		0x31, 0x01, 0x00]

## streamstr(stream_addr) + ret, the chain-driving main code.
func _main_streamstr(stream_addr: int) -> Array:
	return [0x72, 0x03, (stream_addr >> 24) & 0xFF, (stream_addr >> 16) & 0xFF,
			(stream_addr >> 8) & 0xFF, stream_addr & 0xFF, 0x31, 0x01, 0x00]


func _w4(vm: GlulxeVM, addr: int, val: int) -> void:
	_w_bytes(vm, addr, [(val >> 24) & 0xFF, (val >> 16) & 0xFF,
			(val >> 8) & 0xFF, val & 0xFF])


func _w_bytes(vm: GlulxeVM, addr: int, bytes: Array) -> void:
	for i in range(bytes.size()):
		vm.state.mem.mem[addr + i] = bytes[i]


## A chain fixture: full VM + memory bytes + iosys Filter with the rock set to
## the filter address + the print-chain wiring both ways.
func _fab_chain_vm(mem_bytes: Array, filter_addr: int, main_pc: int) -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(mem_bytes.size())
	_w_bytes(vm, 0, mem_bytes)
	vm.state.endmem = mem_bytes.size()
	vm.state.origendmem = mem_bytes.size()
	vm.state.stack.resize(0x200)
	vm.state.stacksize = 0x200
	vm.state.pc = main_pc
	# The print-chain wiring: calls.strings (item 1) and string_ops.calls
	# (item 2's print-chain side) — the composition-root contract mirrored by
	# the harness fabricator. The string_ops.calls assignment is gated: the
	# RED run exercises the delivered surface, where the property is absent
	# (the delivered walk fatals at the Filter leaf — the RED's stated reason);
	# post-GREEN the wire rides the same line.
	vm.calls.strings = vm.string_ops
	if "calls" in vm.string_ops:
		vm.string_ops.calls = vm.calls
	# The output context (GlkShim's headless gate): put_char is silent until
	# a TextBuffer window is opened and selected — the harness establishes
	# the fixture's emission door.
	var win := vm.glk.window_open(0, 0, 0, 3, 0)
	vm.glk.set_window(win)
	vm.string_ops.setiosys(1, filter_addr)
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


## The chain driver: dispatch instructions until the machine stops (fatal or
## the empty-stack done) or the bound runs out.
func _run_chain(vm: GlulxeVM, bound: int = 64) -> void:
	for i in bound:
		if vm.stopped:
			return
		vm._execute_instruction()


## The method's load+store parameter count from the delivered script's method
## list (a RED-time surface gate, the absence form of the existence gate).
func _method_arg_count(obj: Object, name: String) -> int:
	for m in obj.get_method_list():
		if m["name"] == name:
			return m["args"].size()
	return -1


## The SC-3 E1-tree fixture: filter at 0x40, string [0xE1, 0x02] at 0x110,
## main (streamstr 0x110 + ret) at 0x112, table at 0x120 (8 header bytes,
## root ptr at 0x128, 9-byte root branch at 0x12C — left leaf at 0x135, right
## terminator right after it), and `target` laid out at 0x148 (or
## `target_addr` — the leaf's 0x08/0x09 pointer form names 0x148 by default:
## the fixture's leaf pointers use 0x148 for the primary target).
func _sc3_fixture(left_leaf: Array, target: Array) -> Dictionary:
	var left_ptr: int = 0x135
	var term_addr: int = 0x135 + left_leaf.size()
	var mem: Array = []
	while mem.size() < 0x40:
		mem.append(0)
	mem.append_array(EMIT_FILTER)
	while mem.size() < 0x110:
		mem.append(0)
	mem.append_array([0xE1, 0x02])                       # 0x110-0x111
	mem.append_array([0x72, 0x03, 0x00, 0x00, 0x01, 0x10, 0x31, 0x01, 0x00])
	while mem.size() < 0x120:
		mem.append(0)
	mem.append_array([0, 0, 0, 0, 0, 0, 0, 0])           # 0x120-0x127 header
	mem.append_array([0x00, 0x00, 0x01, 0x2C])           # 0x128-0x12B root ptr
	mem.append_array([0x00,
			(left_ptr >> 24) & 0xFF, (left_ptr >> 16) & 0xFF,
			(left_ptr >> 8) & 0xFF, left_ptr & 0xFF,
			(term_addr >> 24) & 0xFF, (term_addr >> 16) & 0xFF,
			(term_addr >> 8) & 0xFF, term_addr & 0xFF])
	while mem.size() < left_ptr:
		mem.append(0)
	mem.append_array(left_leaf)                          # left leaf at 0x135
	mem.append_array([0x01])                             # right terminator leaf
	while mem.size() < 0x148:
		mem.append(0)
	mem.append_array(target)
	var vm := _fab_chain_vm(mem, 0x40, 0x112)
	vm.string_ops.setstringtbl(0x120)
	_run_chain(vm)
	return {"vm": vm, "out": vm.glk.drain()}


## Bytes laid out sparsely: `head` at `head_addr`, `rest` at `rest_addr`
## (the gaps zero-filled) — for 0x09/0x0B double-deref fixtures.
func _array_concat(head: Array, rest: Array, head_addr: int, rest_addr: int) -> Array:
	var out: Array = []
	for i in range(maxi(head_addr, 0)):
		out.append(0)
	out.append_array(head)
	while out.size() < rest_addr:
		out.append(0)
	out.append_array(rest)
	return out


func _run_sc2_sc3() -> void:
	# --- SC-2: E0 unencoded string in Filter mode, emitting filter ---
	# string.c 594-620 (the E0 Filter arm) + the filio route 108-119; the
	# machine stops at the main stream's trailing ret (the walk's 0x11
	# termination stub carries the machine's instruction pc — funcs.c
	# pop_callstub_string/string.c 656-669 interplay).
	var m0: Array = []
	while m0.size() < 0x40:
		m0.append(0)
	m0.append_array(EMIT_FILTER)
	while m0.size() < 0x100:
		m0.append(0)
	m0.append_array([0xE0, 0x48, 0x69, 0x00])
	m0.append_array(_main_streamstr(0x100))
	var vm0 := _fab_chain_vm(m0, 0x40, 0x104)
	_run_chain(vm0)
	_check("SC-2 E0: the chain surfaces no fatal", fatals.is_empty())
	_check("SC-2 E0: the machine stops at the trailing ret",
			vm0.stopped and fatals.is_empty())
	_check("SC-2 E0: the filter emitted the two chars in order ('H', 'i')",
			vm0.glk.drain().slice(0, 2) == PackedByteArray([0x48, 0x69]))

	# --- SC-2: E1 compressed string in Filter mode, emitting filter ---
	# The plain-branch walk (string.c 423-592 is the landing path): root
	# non-leaf 0x00, left leaf 0x02 'A', right leaf 0x01 terminator; the
	# string's data byte 0x02 walks bit0 -> left ('A'), bit1 -> right (term).
	# Layout: filter 0x40; string 0x110 [0xE1, 0x02]; table 0x120 root
	# [0x00, ptr 0x124, ptr 0x12A], left leaf [0x02, 0x41] at 0x124, right
	# leaf [0x01] at 0x12A; main at 0x112.
	var m1: Array = []
	while m1.size() < 0x40:
		m1.append(0)
	m1.append_array(EMIT_FILTER)
	while m1.size() < 0x110:
		m1.append(0)
	m1.append_array([0xE1, 0x02])
	# main at 0x112: streamstr with the 4-byte const 0x110
	var main1: Array = [0x72, 0x03, 0x00, 0x00, 0x01, 0x10, 0x31, 0x01, 0x00]
	while m1.size() < 0x112:
		m1.append(0)
	m1.append_array(main1)
	while m1.size() < 0x120:
		m1.append(0)
	# table at 0x120: 8 header bytes, then the root ADDRESS (a 4-byte pointer)
	# at 0x128 — the walk reads node = Mem4(stringtable + 8) — then the root
	# node at 0x12C (branch, left 0x135 'A', right 0x137 terminator).
	while m1.size() < 0x120:
		m1.append(0)
	m1.append_array([0, 0, 0, 0, 0, 0, 0, 0])          # 0x120-0x127 header
	m1.append_array([0x00, 0x00, 0x01, 0x2C])          # 0x128-0x12B root addr
	m1.append_array([0x00, 0x00, 0x00, 0x01, 0x35, 0x00, 0x00, 0x01, 0x37])
	m1.append_array([0x02, 0x41])   # left leaf at 0x135: 0x02 'A'
	m1.append_array([0x01])         # right leaf at 0x137: terminator
	var vm1 := _fab_chain_vm(m1, 0x40, 0x112)
	vm1.string_ops.setstringtbl(0x120)
	_run_chain(vm1)
	_check("SC-2 E1: the chain surfaces no fatal", fatals.is_empty())
	_check("SC-2 E1: the machine stops at the trailing ret", vm1.stopped)
	_check("SC-2 E1: the filter emitted the walk's char ('A')",
			vm1.glk.drain().slice(0, 1) == PackedByteArray([0x41]))

	# --- SC-2: streamnum in Filter mode — the 0x12 digit-restart chain ---
	# string.c 171-195: the 0x11 push, pc = val (the restart-address quirk),
	# the 0x12 stub, the filter call per digit, and the tail pop. The emitting
	# filter emits '5' (0x35) — one filter call — and the tail's
	# pop_callstub_string finds the 0x11 stub: the number completes, res == 0,
	# no string-on-string fatal. Main at 0x100: streamnum 5, ret.
	var m2: Array = []
	while m2.size() < 0x40:
		m2.append(0)
	m2.append_array(EMIT_FILTER)
	while m2.size() < 0x100:
		m2.append(0)
	m2.append_array([0x71, 0x03, 0x00, 0x00, 0x00, 0x05, 0x31, 0x01, 0x00])
	var vm2 := _fab_chain_vm(m2, 0x40, 0x100)
	_run_chain(vm2)
	_check("SC-2 num: the chain surfaces no fatal", fatals.is_empty())
	_check("SC-2 num: the machine stops at the trailing ret", vm2.stopped)
	_check("SC-2 num: the digit chain emitted '5' through the filter",
			vm2.glk.drain().slice(0, 1) == PackedByteArray([0x35]))

	# --- SC-2 signature gate: stream_num carries (val, inmiddle, charnum) ---
	_check("SC-2: stream_num carries the reference's 3-parameter shape",
			_method_arg_count(vm2.string_ops, "stream_num") == 3)
	if _method_arg_count(vm2.string_ops, "stream_num") == 3:
		# R-4 edge (string.c 190-194): a restart pass with no digits left pops
		# via pop_callstub_string; a 0x10 stub below surfaces the verbatim
		# fatal; a 0x11 stub completes the number silently.
		var mr := _fab_chain_vm(m2, 0x40, 0x100)
		mr.calls.push_callstub(0x10, 7)
		mr.string_ops.callv("stream_num", [5, 1, 1])
		_check("SC-2 R-4: string-on-string tail pops the verbatim fatal",
				fatals.size() == 1
				and "String-on-string call stub while printing number." in fatals[0])
		mr = _fab_chain_vm(m2, 0x40, 0x100)
		mr.calls.push_callstub(0x11, 0)
		mr.string_ops.callv("stream_num", [5, 1, 1])
		_check("SC-2 R-4: the 0x11 tail pops to termination — no fatal",
				fatals.is_empty())

	# --- SC-3 (item 3): the E1 indirect-reference leaves 0x08-0x0B ---
	# string.c 541-582 (the plain-branch arms): the deref rules, the otype
	# split at the referenced object's type byte, the nested-string restart,
	# and the function-call chain (0x0A/0x0B's argument-walking
	# pop_arguments). Layout per fixture: filter at 0x40 (EMIT_FILTER);
	# string at 0x110 [0xE1, 0x02]; main streamstr at 0x112; table at 0x120
	# (8 header bytes, root ptr at 0x128, root branch at 0x12C — left child
	# = the leaf under test at 0x135, right child = terminator leaf); the
	# leaf's referenced-object region laid out from 0x148.
	var run3 := _sc3_fixture(
			[0x08, 0x00, 0x00, 0x01, 0x48],
			[0xE0, 0x5A, 0x00])
	_check("SC-3 0x08: the nested-string leaf emits the referenced string ('Z')",
			run3["out"].slice(0, 1) == PackedByteArray([0x5A]))
	_check("SC-3 0x08: the chain surfaces no fatal", fatals.is_empty())
	_check("SC-3 0x08: the machine stops at the trailing ret", run3["vm"].stopped)

	# 0x09 double-dereference: the leaf's pointer names a pointer (relative
	# layout against the 0x148 target base: the middle pointer rides 0x148,
	# the referenced 0xE0 string at 0x150); the referenced string 'Y'.
	run3 = _sc3_fixture(
			[0x09, 0x00, 0x00, 0x01, 0x48],
			_array_concat([0x00, 0x00, 0x01, 0x50], [0xE0, 0x59, 0x00], 0, 8))
	_check("SC-3 0x09: the double-deref leaf emits the referenced string ('Y')",
			run3["out"].slice(0, 1) == PackedByteArray([0x59]))
	_check("SC-3 0x09: the chain surfaces no fatal", fatals.is_empty())

	# 0x0A function-call leaf with the argument-walking form: argc at node+4,
	# args at node+8 — the walk enters the referenced 0xC0 function (the
	# EMIT_FILTER at 0x40) with the fabricated argument table ('A').
	run3 = _sc3_fixture(
			[0x0A, 0x00, 0x00, 0x00, 0x40, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x41],
			[])
	_check("SC-3 0x0A: the function leaf entered the function with its args ('A')",
			run3["out"].slice(0, 1) == PackedByteArray([0x41]))
	_check("SC-3 0x0A: the chain surfaces no fatal", fatals.is_empty())

	# 0x0B double-dereference function-call leaf: pointer -> EMIT_FILTER at
	# 0x40; args walk as in 0x0A ('B').
	run3 = _sc3_fixture(
			[0x0B, 0x00, 0x00, 0x01, 0x48, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x42],
			[0x00, 0x00, 0x00, 0x40])
	_check("SC-3 0x0B: the double-deref function leaf entered with its args ('B')",
			run3["out"].slice(0, 1) == PackedByteArray([0x42]))
	_check("SC-3 0x0B: the chain surfaces no fatal", fatals.is_empty())

	# Unknown otype: the leaf's referenced byte is neither string nor
	# function — the verbatim fatal (string.c 580).
	run3 = _sc3_fixture(
			[0x08, 0x00, 0x00, 0x01, 0x48],
			[0x55, 0x00])
	_check("SC-3 unknown otype: the verbatim fatal surfaces",
			fatals.size() == 1
			and "Unknown object while decoding string indirect reference." in fatals[0])

	quit(1 if bad > 0 else 0)


func _initialize() -> void:
	# --- SC-1 (item 1): pop_callstub_string + the restart arms ---
	# funcs.c 282-311 (pop_callstub_string) and the 243-279 arms.
	var f := _fab_calls()
	var calls: CallOps = f.calls
	var st: MachineState = f.state
	# RED-time existence gate: the absent method/property is the stated failure
	# reason, surfaced as clean FAIL checks (a crash-hang is not a RED form).
	var surface_ready: bool = calls.has_method("pop_callstub_string") \
			and "strings" in calls
	if surface_ready:
		# Round-trip, restart form: push a 0x10-desttype stub from a known
		# pc/destaddr, pop it, assert the stub fields read back and the pop
		# returns the (restart addr, bitnum) pair with pc restored.
		st.pc = 0x1234
		st.frameptr = 0x80
		calls.push_callstub(0x10, 5)
		_check("stub 0x10 layout: desttype", _stk_word(st, 0) == 0x10)
		_check("stub 0x10 layout: destaddr", _stk_word(st, 4) == 5)
		_check("stub 0x10 layout: saved pc", _stk_word(st, 8) == 0x1234)
		_check("stub 0x10 layout: saved frameptr", _stk_word(st, 12) == 0x80)
		st.frameptr = 0x80  # pop_callstub_string must not move frameptr (C parity)
		var res: Array = calls.pop_callstub_string()
		_check("pop_callstub_string 0x10 returns [pc, bitnum]",
				res.size() == 2 and res[0] == 0x1234 and res[1] == 5)
		_check("pop_callstub_string 0x10 restores pc", st.pc == 0x1234)
		_check("pop_callstub_string pops the stub (stackptr 16 back to 0)",
				st.stackptr == 0)
		_check("pop_callstub_string leaves frameptr untouched (C parity)",
				st.frameptr == 0x80)
		# Round-trip, termination form: a 0x11 stub pops to the termination
		# marker (funcs.c 301-303).
		st.pc = 0x5678
		calls.push_callstub(0x11, 9)
		res = calls.pop_callstub_string()
		_check("pop_callstub_string 0x11 returns the termination marker",
				res.size() == 2 and res[0] == 0 and res[1] == 0)
		_check("pop_callstub_string 0x11 restores pc", st.pc == 0x5678)
		st.pc = 0x5678
		# Non-string desttype: the verbatim fatal (funcs.c 309).
		calls.push_callstub(0x00, 3)
		var fcount: int = fatals.size()
		res = calls.pop_callstub_string()
		_check("pop_callstub_string non-string desttype returns zeros after the fatal",
				res.size() == 2 and res[0] == 0)
		_check("pop_callstub_string non-string desttype surfaces the verbatim fatal",
				fatals.size() == fcount + 1
				and "Function-terminator call stub at end of string." in fatals[fcount])
		# Underflow guard (funcs.c 291-292).
		st.stackptr = 0
		fcount = fatals.size()
		res = calls.pop_callstub_string()
		_check("pop_callstub_string underflow surfaces the reference fatal",
				fatals.size() == fcount + 1
				and "Stack underflow in callstub." in fatals[fcount])
	else:
		_check("pop_callstub_string exists on CallOps", false)
		_check("the restart arms' strings-owner surface exists (untyped strings var)",
				"strings" in calls)
	if surface_ready:
		# The restart arms delegate to the injected strings owner
		# (funcs.c 245-278): 0x10 -> stream_string(pc, 0xE1, destaddr);
		# 0x12 -> stream_num(pc, 1, destaddr); 0x13 -> stream_string(pc, 0xE0,
		# destaddr); 0x14 -> stream_string(pc, 0xE2, destaddr).
		var arms: Array = [[0x10, "string", 0xE1], [0x12, "num", 1],
				[0x13, "string", 0xE0], [0x14, "string", 0xE2]]
		for arm in arms:
			var ft := _fab_calls()
			var fcalls: CallOps = ft.calls
			var fcap := RestartCapture.new()
			fcalls.strings = fcap
			ft.state.pc = 0xABC0
			fcalls.push_callstub(arm[0], 7)
			fatals.clear()
			fcalls.pop_callstub(0)
			_check("restart arm 0x%02X delegates (no pending fatal), fatals empty" % arm[0],
					fatals.is_empty())
			_check("restart arm 0x%02X restarts pc to the stub's saved pc" % arm[0],
					ft.state.pc == 0xABC0)
			var want: Array = [arm[1], 0xABC0, arm[2], 7]
			_check("restart arm 0x%02X routes to %s(stream, %s, destaddr)" %\
					[arm[0], arm[1], str(arm[2])],
					fcap.restarted.size() == 1 and fcap.restarted[0] == want)
	# --- SC-2 (item 2): Filter-mode print routing ---
	_run_sc2_sc3()
	quit(1 if bad > 0 else 0)
