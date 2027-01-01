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
## restarts stream_string/stream_num there; unreachable in this issue's port,
## which pushes no such stub) surface the fatal signal naming the pending string
## family (spec R-4, Not-Included) — a divergence the string family sub-spec
## replaces with the real restarts.
## Dependencies are injected from outside (composition root or test fabricator);
## the StoreTarget is the single store_operand surface for the default arm.
## Fatal conditions surface as the fatal signal (the C fatal_error analogue;
## StoreTarget/ArithmeticOps precedent) — the composition root connects it.

signal fatal(message: String)

const MachineState = preload("res://addons/glulxe_gd/vm/MachineState.gd")
const StoreTarget = preload("res://addons/glulxe_gd/vm/StoreTarget.gd")

var state: MachineState = null
var store: StoreTarget = null


func _init(p_state: MachineState = null, p_store: StoreTarget = null) -> void:
	state = p_state
	store = p_store


## The stack-plane Stk4 read (big-endian, glulxe.h macros) — this port's stub
## logic reads the stack plane directly; the mask goes through state.mem.mask32
## only where the C result would wrap (the Stk4 bytes are already < 2^32).
func _stk_read4(addr: int) -> int:
	return (state.stack[addr] << 24) | (state.stack[addr + 1] << 16) \
			| (state.stack[addr + 2] << 8) | state.stack[addr + 3]


## funcs.c leave_function(): pop the current call frame off the stack.
func leave_function() -> void:
	state.stackptr = state.frameptr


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
		0x10, 0x12, 0x13, 0x14:
			# The string-family stream restarts (stream_string/stream_num) are
			# not ported (M1 umbrella item 7); no ported construct pushes such
			# a stub. Surface the pending-port fatal, never a silent skip.
			fatal.emit("Call-stub stream restart not ported — lands with the string family (inform7-godot#20 R-4).")
		_:
			# Back in the original frame, the return value is stored (C parity:
			# never before resetting frameptr, so a stack result destination
			# cannot go astray).
			store.store_operand(desttype, destaddr, returnvalue)
