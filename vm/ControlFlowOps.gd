class_name ControlFlowOps
extends RefCounted
## The M1 jump/control opcode family (inform7-godot#20): one method per opcode —
## op_jump (0x20), op_jz/op_jnz/op_jeq/op_jne/op_jlt/op_jge/op_jgt/op_jle/
## op_jltu/op_jgeu/op_jgtu/op_jleu (0x22-0x2D), op_jumpabs (0x104); 14 total.
## Composition shape (inform7-godot#17 R-3..R-5, spec R-1): each method computes
## its condition and, when taken, applies the shared PerformJump effect in place
## (_perform_jump) — mutating MachineState per umbrella R-5 (a no-Store-operand
## opcode mutates in place; no boolean-return contract; exec.c PerformJump).
## Signed comparisons use the signed 32-bit view (_signed32, the vals* casts);
## the _u variants use the unsigned 32-bit masked view (val*) — the C
## signed/unsigned split, never a silent re-interpretation (landmine #1).
## The 0/1 return convention delegates to vm/CallOps.gd (funcs.c
## leave_function/pop_callstub — the minimal funcs.c return surface delivered by
## this issue, spec R-4). done_executing is the empty-stack return signal — the
## C done_executing exit analogue; the composition root stops the loop normally
## (no fatal).
## Dependencies are injected from outside (composition root or test fabricator);
## the mask goes through the canonical GlulxMemory.mask32 home (umbrella R-7).

signal done_executing()

const MachineState = preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory = preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const CallOps = preload("res://addons/glulxe_gd/vm/CallOps.gd")

var state: MachineState = null
var mem: GlulxMemory = null
var calls: CallOps = null


func _init(p_state: MachineState = null, p_mem: GlulxMemory = null, p_calls: CallOps = null) -> void:
	state = p_state
	mem = p_mem
	calls = p_calls


## The single mask: delegated to the canonical GlulxMemory.mask32 (umbrella R-7).
func mask32(val: int) -> int:
	return mem.mask32(val)


## The glui32 -> glsi32 reinterpretation: the 32-bit unsigned value's signed view
## (exec.c's vals0/vals1 casts; the ArithmeticOps precedent).
func _signed32(val: int) -> int:
	var lo: int = mask32(val)
	if lo >= 0x80000000:
		lo -= 0x100000000
	return lo


## exec.c PerformJump (verbatim): offset 0 or 1 is a function return —
## leave_function, then pop_callstub(offset) if the stack is non-empty,
## done_executing if the stack empties; any other offset sets
## pc = pc + offset - 2 (the -2 instruction-length adjustment).
func _perform_jump(offset: int) -> void:
	var value: int = mask32(offset)
	if value == 0 or value == 1:
		calls.leave_function()
		if state.stackptr == 0:
			done_executing.emit()
		else:
			calls.pop_callstub(value)
	else:
		state.pc = mask32(state.pc + value - 2)


## op_jump: the unconditional relative branch (exec.c op_jump -> PerformJump).
func jump(offset: int) -> void:
	_perform_jump(offset)


## op_jumpabs: the absolute branch — pc = value exactly, no -2 adjustment
## (exec.c op_jumpabs).
func jumpabs(addr: int) -> void:
	state.pc = mask32(addr)


## The signed comparison family (exec.c: vals0/vals1 glsi32 casts, verbatim):
## jlt/jge/jgt/jle compare the signed 32-bit views.
func jlt(a: int, b: int, offset: int) -> void:
	if _signed32(a) < _signed32(b):
		_perform_jump(offset)


func jge(a: int, b: int, offset: int) -> void:
	if _signed32(a) >= _signed32(b):
		_perform_jump(offset)


func jgt(a: int, b: int, offset: int) -> void:
	if _signed32(a) > _signed32(b):
		_perform_jump(offset)


func jle(a: int, b: int, offset: int) -> void:
	if _signed32(a) <= _signed32(b):
		_perform_jump(offset)


## The unsigned comparison family (exec.c: val0/val1 glui32, verbatim):
## jltu/jgeu/jgtu/jleu compare the masked 32-bit values directly.
func jltu(a: int, b: int, offset: int) -> void:
	if mask32(a) < mask32(b):
		_perform_jump(offset)


func jgeu(a: int, b: int, offset: int) -> void:
	if mask32(a) >= mask32(b):
		_perform_jump(offset)


func jgtu(a: int, b: int, offset: int) -> void:
	if mask32(a) > mask32(b):
		_perform_jump(offset)


func jleu(a: int, b: int, offset: int) -> void:
	if mask32(a) <= mask32(b):
		_perform_jump(offset)


## The equality/zero family (exec.c jeq/jne/jz/jnz cases, verbatim):
## jz/jnz test == 0 / != 0; jeq/jne test == / != on the masked 32-bit views.
func jz(cond: int, offset: int) -> void:
	if mask32(cond) == 0:
		_perform_jump(offset)


func jnz(cond: int, offset: int) -> void:
	if mask32(cond) != 0:
		_perform_jump(offset)


func jeq(a: int, b: int, offset: int) -> void:
	if mask32(a) == mask32(b):
		_perform_jump(offset)


func jne(a: int, b: int, offset: int) -> void:
	if mask32(a) != mask32(b):
		_perform_jump(offset)
