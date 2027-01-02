class_name CallOps
extends RefCounted
## The funcs.c port's class home (inform7-godot#17 Call/frame row — call frames /
## call stubs). inform7-godot#20 delivers the minimal 0/1 return surface the
## jump/control family's shared PerformJump effect delegates to (spec R-4):
## funcs.c's leave_function() and pop_callstub(), ported verbatim for the
## non-string arms.
## Verbatim behavior (funcs.c 193-280, .tools/ref-terp/src/glulxe/):
##   leave_function  — stackptr = frameptr (pop the current call frame).
##   pop_callstub    — underflow guard (stackptr < 16, exact reference string);
##                     16-byte stub pop, stack-plane big-endian: desttype@+0,
##                     destaddr@+4, newpc@+8, newframeptr@+12; pc/frameptr
##                     restore; valstackbase/localsbase recomputed from the
##                     restored frame; then the desttype switch.
## The string-stream restart arms (desttype 0x10/0x12/0x13/0x14 — the reference
## restarts stream_string/stream_num there) delegate through the injected
## `strings` owner (funcs.c 245-278, delivered with the M1 string-on-string
## print-chain surface, inform7-godot#37); pop_callstub_string (funcs.c
## 282-311) is the string-restart state reader.
## Dependencies are injected from outside (composition root or test fabricator);
## the StoreTarget is the single store_operand surface for the default arm.
## `control` is injected post-construction by the composition root (a plain
## var, not a preload — ControlFlowOps itself preloads CallOps, so a typed
## reference would cycle); catch's branch delegates through it (the shared
## PerformJump mechanic).
## Fatal conditions surface as the fatal signal (the C fatal_error analogue;
## StoreTarget/ArithmeticOps precedent) — the composition root connects it.

signal fatal(message: String)

## The empty-stack return signal — the C done_executing exit analogue for the
## op_return-at-outermost-frame case; the composition root stops normally.
signal done_executing()

const MachineState = preload("res://addons/glulxe_gd/vm/MachineState.gd")
const StoreTarget = preload("res://addons/glulxe_gd/vm/StoreTarget.gd")

var state: MachineState = null
var store: StoreTarget = null

## The shared PerformJump mechanic's owner (ControlFlowOps), injected
## post-construction by the composition root — untyped to avoid the preload
## cycle (ControlFlowOps preloads CallOps); catch's branch delegates through it.
var control = null

## The string.c port's class home (StringOps), injected post-construction by
## the composition root — untyped to avoid the preload cycle (StringOps
## preloads CallOps for its stub pushes); the pop_callstub string-restart
## arms delegate the walk restarts through it (funcs.c 245-278 — the M1
## string-on-string machinery, inform7-godot#37).
var strings = null


func _init(p_state: MachineState = null, p_store: StoreTarget = null) -> void:
	state = p_state
	store = p_store


## The stack-plane Stk4 read (big-endian, glulxe.h macros) — this port's stub
## logic reads the stack plane directly; the mask goes through state.mem.mask32
## only where the C result would wrap (the Stk4 bytes are already < 2^32).
func _stk_read4(addr: int) -> int:
	return (state.stack[addr] << 24) | (state.stack[addr + 1] << 16) \
			| (state.stack[addr + 2] << 8) | state.stack[addr + 3]


## The stack-plane Stk1 read (big-endian, glulxe.h).
func _stk_read1(addr: int) -> int:
	return state.stack[addr]


## The stack-plane StkW1/StkW2/StkW4 writes (big-endian, glulxe.h macros —
## the StoreTarget write-macro parity; the frame machine writes the plane).
func _stk_w1(addr: int, val: int) -> void:
	state.stack[addr] = val & 0xFF


func _stk_w2(addr: int, val: int) -> void:
	state.stack[addr] = (val >> 8) & 0xFF
	state.stack[addr + 1] = val & 0xFF


func _stk_w4(addr: int, val: int) -> void:
	state.stack[addr] = (val >> 24) & 0xFF
	state.stack[addr + 1] = (val >> 16) & 0xFF
	state.stack[addr + 2] = (val >> 8) & 0xFF
	state.stack[addr + 3] = val & 0xFF


## funcs.c enter_function(): write a new call frame onto the stack at stackptr;
## frameptr ends pointing at the frame (the original stackptr value). The
## reference's acceleration branch (accel_get_func) is not ported (spec
## inform7-godot#21 Not-Included — every function runs interpreted); every call
## enters the non-accelerated path. The stack/arithmetic guards use plain
## 64-bit GDScript arithmetic (no 32-bit wrap), which fires the reference's
## named fatals in every guarded case, wrap-edge included.
func enter_function(funcaddr: int, argc: int, argv: Array) -> void:
	var addr: int = funcaddr

	## Check the Glulx type identifier byte.
	var functype: int = state.mem.read1(addr)
	if functype != 0xC0 and functype != 0xC1:
		if functype >= 0xC0 and functype <= 0xDF:
			fatal.emit("Call to unknown type of function.")
		else:
			fatal.emit("Call to non-function.")
		return
	addr += 1

	# Bump the frameptr to the top.
	state.frameptr = state.stackptr

	# Go through the function's locals-format list, copying it into the call
	# frame and accumulating locallen with alignment.
	var ix: int = 0
	var locallen: int = 0
	while true:
		var loctype: int = state.mem.read1(addr)
		addr += 1
		var locnum: int = state.mem.read1(addr)
		addr += 1
		_stk_w1(state.frameptr + 8 + 2 * ix, loctype)
		_stk_w1(state.frameptr + 8 + 2 * ix + 1, locnum)
		ix += 1
		if loctype == 0:
			# Make sure ix is even.
			if ix & 1:
				_stk_w1(state.frameptr + 8 + 2 * ix, 0)
				_stk_w1(state.frameptr + 8 + 2 * ix + 1, 0)
				ix += 1
			break
		if loctype == 4:
			while locallen & 3:
				locallen += 1
		elif loctype == 2:
			while locallen & 1:
				locallen += 1
		elif loctype == 1:
			pass  # no padding
		else:
			fatal.emit("Illegal local type in locals-format list.")
			return
		locallen += loctype * locnum

	# Pad the locals to 4-byte alignment.
	while locallen & 3:
		locallen += 1

	# We now know how long the locals-frame and locals segments are.
	state.localsbase = state.frameptr + 8 + 2 * ix
	state.valstackbase = state.localsbase + locallen

	# Test for stack overflow.
	if state.valstackbase >= state.stacksize:
		fatal.emit("Stack overflow in function call.")
		return

	# Fill in the beginning of the stack frame (funcs.c order:
	# locals offset 8+2*ix at frameptr+4; frame size 8+2*ix+locallen at frameptr).
	_stk_w4(state.frameptr + 4, 8 + 2 * ix)
	_stk_w4(state.frameptr, 8 + 2 * ix + locallen)

	# Set the stackptr and PC.
	state.stackptr = state.valstackbase
	state.pc = addr

	# Zero out all the locals.
	for jx in range(locallen):
		_stk_w1(state.localsbase + jx, 0)

	if functype == 0xC0:
		# Push the function arguments on the stack. The locals are zeroed.
		if state.stackptr + 4 * (argc + 1) >= state.stacksize:
			fatal.emit("Stack overflow in function arguments.")
			return
		for ax in range(argc):
			_stk_w4(state.stackptr, argv[argc - 1 - ax])
			state.stackptr += 4
		_stk_w4(state.stackptr, argc)
		state.stackptr += 4
	else:
		# Copy the function arguments into the locals per the frame's copied
		# format list: extras silently dropped, fewer left zeroed.
		var modeaddr: int = state.frameptr + 8
		var opaddr: int = state.localsbase
		var cix: int = 0
		while cix < argc:
			var ctype: int = _stk_read1(modeaddr)
			modeaddr += 1
			var cnum: int = _stk_read1(modeaddr)
			modeaddr += 1
			if ctype == 0:
				break
			if ctype == 4:
				while opaddr & 3:
					opaddr += 1
				while cix < argc and cnum:
					_stk_w4(opaddr, argv[cix])
					opaddr += 4
					cix += 1
					cnum -= 1
			elif ctype == 2:
				while opaddr & 1:
					opaddr += 1
				while cix < argc and cnum:
					_stk_w2(opaddr, argv[cix] & 0xFFFF)
					opaddr += 2
					cix += 1
					cnum -= 1
			elif ctype == 1:
				while cix < argc and cnum:
					_stk_w1(opaddr, argv[cix] & 0xFF)
					opaddr += 1
					cix += 1
					cnum -= 1


## vm.c pop_arguments() (addr == 0): pop count arguments off the value stack
## into an array, read in reverse order so argv[0] is the first pushed. With
## addr non-0 (the reference's memory variant, vm.c 319-322 — the
## string-indirect-reference route, inform7-godot#37): take count arguments
## forward from that main memory address (array[ix] = Mem4(addr); addr += 4
## per ix) instead of popping the stack; the count parameter stays
## caller-supplied (the leaf call site reads argc from memory). C parity of
## the fatal path: a fatal returns null (the caller executes nothing more —
## fatal_error never returns in the reference); count 0
## returns the empty array (vm.c's early NULL return). The host-side static/
## dynamic array allocation is the reference's argument-array plumbing (the
## port always builds a fresh Array).
func pop_arguments(count: int, addr: int = 0) -> Variant:
	if count & 0x80000000:
		fatal.emit("Argument count is negative")
		return null
	if count == 0:
		return []
	if addr != 0:
		# The memory variant (vm.c 319-322, inform7-godot#37 item 3): the
		# count arguments read forward from main memory (Mem4 at addr, addr
		# += 4 per ix); Mem4 wraps through mask32 at the GlulxMemory boundary.
		var memargs: Array = []
		var argptr: int = addr
		for ix in range(count):
			memargs.append(state.mem.read4(argptr))
			argptr = state.mem.mask32(argptr + 4)
		return memargs
	if state.stackptr < state.valstackbase + 4 * count:
		fatal.emit("Stack underflow in arguments.")
		return null
	state.stackptr -= 4 * count
	var args: Array = []
	for ix in range(count):
		args.append(_stk_read4(state.stackptr + 4 * ((count - 1) - ix)))
	return args


## exec.c op_call: arglist = pop_arguments(argc, 0); push_callstub(desttype,
## destaddr); enter_function(funcaddr, argc, arglist). The Store operand IS the
## stub's saved result destination — no store-operand step is applied.
func op_call(funcaddr: int, argc: int, desttype: int, destaddr: int) -> void:
	var argv: Variant = pop_arguments(argc)
	if argv == null:
		return
	push_callstub(desttype, destaddr)
	enter_function(funcaddr, argc, argv)


## exec.c op_return: leave_function(); done_executing when the stack empties
## (the outermost frame's return); else pop_callstub(value).
func ret(value: int) -> void:
	leave_function()
	if state.stackptr == 0:
		done_executing.emit()
	else:
		pop_callstub(value)


## exec.c op_tailcall: pop_arguments, leave_function, enter_function — the
## current stub is reused (no push_callstub).
func tailcall(funcaddr: int, argc: int) -> void:
	var argv: Variant = pop_arguments(argc)
	if argv == null:
		return
	leave_function()
	enter_function(funcaddr, argc, argv)


## exec.c op_throw: stackptr = the handler-restored stack pointer (direct
## assignment, spec KDD 2); then pop_callstub(value).
func throw(value: int, new_stackptr: int) -> void:
	state.stackptr = new_stackptr
	pop_callstub(value)


## exec.c op_catch, exact order: push_callstub with the Store operand as the
## stub's saved destination; store the post-push stackptr into that same
## Store operand; branch via the shared PerformJump (the C `goto PerformJump`,
## which carries the 0/1 return semantics too).
func catch(desttype: int, destaddr: int, branch: int) -> void:
	push_callstub(desttype, destaddr)
	store.store_operand(desttype, destaddr, state.stackptr)
	control._perform_jump(branch)


## The transparent accel registration opcodes (accel.c): no native acceleration
## exists in this port — every function always runs interpreted. accelfunc
## performs accel_set_func's type-byte check (fatal on a non-function address,
## the check runs before any registration) and then registers nothing — the
## unknown-index no-entry return extended to every index, since no native
## functions are registered. accelparam stores (index, val) pairs host-side
## (accel_set_param's param slots) — never consulted, since nothing accelerates.
var accel_params: Dictionary = {}


func accelfunc(index: int, funcaddr: int) -> void:
	var functype: int = state.mem.read1(funcaddr)
	if functype != 0xC0 and functype != 0xC1:
		fatal.emit("Attempt to accelerate non-function.")
		return


func accelparam(index: int, val: int) -> void:
	accel_params[index] = val


## funcs.c leave_function(): pop the current call frame off the stack.
func leave_function() -> void:
	state.stackptr = state.frameptr


## funcs.c push_callstub(desttype, destaddr): push the magic four values on the
## stack — result destination, PC, and frameptr.
func push_callstub(desttype: int, destaddr: int) -> void:
	if state.stackptr + 16 > state.stacksize:
		fatal.emit("Stack overflow in callstub.")
		return
	_stk_w4(state.stackptr + 0, desttype)
	_stk_w4(state.stackptr + 4, destaddr)
	_stk_w4(state.stackptr + 8, state.pc)
	_stk_w4(state.stackptr + 12, state.frameptr)
	state.stackptr += 16


## funcs.c pop_callstub(returnvalue) ("Remove the magic four values from the
## stack, and use them"): the return value lands at the stub's result
## destination; the pc and frameptr registers are restored from the stub.
func pop_callstub(returnvalue: int) -> void:
	if state.stackptr < 16:
		fatal.emit("Stack underflow in callstub.")
		return
	state.stackptr -= 16
	var popbase: int = state.stackptr
	var desttype: int = _stk_read4(popbase + 0)
	var destaddr: int = _stk_read4(popbase + 4)
	var newpc: int = _stk_read4(popbase + 8)
	var newframeptr: int = _stk_read4(popbase + 12)

	state.pc = newpc
	state.frameptr = newframeptr

	## Recompute valstackbase and localsbase (funcs.c verbatim — reads the
	## restored frame's first two words).
	state.valstackbase = state.frameptr + _stk_read4(state.frameptr)
	state.localsbase = state.frameptr + _stk_read4(state.frameptr + 4)

	match desttype:
		0x11:
			fatal.emit("String-terminator call stub at end of function call.")
		0x10:
			# This call stub was pushed during a string-decoding operation!
			# We have to restart it. (Note that the return value is discarded.)
			# (funcs.c 249-253 — the string-family restart, inform7-godot#37.)
			_restart_stream("string", 0xE1, destaddr)
		0x12:
			# This call stub was pushed during a number-printing operation.
			# Restart that. (Return value discarded — funcs.c 255-259.)
			_restart_stream("num", 0x12, destaddr)
		0x13:
			# Pushed during a C-string printing operation; restart it
			# (funcs.c 261-265).
			_restart_stream("string", 0xE0, destaddr)
		0x14:
			# Pushed during a Unicode printing operation; restart it
			# (funcs.c 267-271).
			_restart_stream("string", 0xE2, destaddr)
		_:
			# Back in the original frame, the return value is stored (C parity:
			# never before resetting frameptr, so a stack result destination
			# cannot go astray).
			store.store_operand(desttype, destaddr, returnvalue)


## The funcs.c 245-278 string-family restart route: the arm delegates to the
## injected strings owner — stream_string(pc, kind, destaddr) (0x10/0x13/0x14)
## or stream_num(pc, 1, destaddr) (0x12). An unwired owner is a composition
## defect surfacing as the fatal signal (the C's global stream_* entry points
## cannot be unwired; this port's injection contract defines the shape).
func _restart_stream(kind: String, inmiddle: int, destaddr: int) -> void:
	if strings == null:
		fatal.emit("Call-stub stream restart arm fired with an unwired strings owner.")
		return
	if kind == "num":
		strings.stream_num(state.pc, 1, destaddr)
	else:
		strings.stream_string(state.pc, inmiddle, destaddr)


## funcs.c pop_callstub_string(): remove the magic four values, interpret them
## as a string-restart state; the termination stub
## (0x11) returns [0, 0]; the 0x10 stub returns [pc, destaddr-bitnum]; other
## desttypes surface the verbatim fatal (the GDScript port returns [0, 0]
## after it — fatal_error never returns in the reference). Port shape: the C's
## out-parameter `int *bitnum` becomes the second array element (GDScript has
## no out parameters; single-return semantics verbatim, inform7-godot#37).
## C parity notes: the pc alone is restored (no frameptr restore, no
## valstackbase/localsbase recompute — funcs.c 287-299 reads pc only).
func pop_callstub_string() -> Array:
	if state.stackptr < 16:
		fatal.emit("Stack underflow in callstub.")
		return [0, 0]
	state.stackptr -= 16
	var popbase: int = state.stackptr
	var desttype: int = _stk_read4(popbase + 0)
	var destaddr: int = _stk_read4(popbase + 4)
	var newpc: int = _stk_read4(popbase + 8)
	state.pc = newpc
	if desttype == 0x11:
		return [0, 0]
	if desttype == 0x10:
		return [state.pc, destaddr]
	fatal.emit("Function-terminator call stub at end of string.")
	return [0, 0]
