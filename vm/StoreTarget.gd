class_name StoreTarget
extends RefCounted
## The single store_operand implementation — verbatim port of glulxe operand.c's
## store_operand / store_operand_s / store_operand_b (inform7-godot#17 R-6 / #18 R-2).
## Dest modes (Spec 3.1.3 §2.2 / operand.c 601-693): 0 = discard, 1 = main memory
## (MemW4), 2 = locals (StkW4 at localsbase + destaddr), 3 = push (StkW4 at
## stackptr, then stackptr += 4). Stack writes are big-endian into the stack plane.
## The _s variant masks to 16 bits and writes 2-byte (mode 3 still pushes 4 bytes);
## _b masks to 8 bits and writes 1-byte (mode 3 still pushes 4 bytes).
## Dependency injection: the MachineState is supplied from outside (composition
## root or test fabricator) — never constructed here.
## Fatal conditions (stack overflow, unknown destination type) surface as the
## fatal signal — the C fatal_error analogue; the composition root (and the
## test harness) connect it. Ported verbatim, never silently truncated.

signal fatal(message: String)

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")

var state: MachineState = null


func _init(p_state: MachineState = null) -> void:
	state = p_state


## Stack-plane writes — the StkW1/StkW2/StkW4 macros (big-endian, glulxe.h).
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


## operand.c store_operand (lines 601-629), verbatim.
func store_operand(desttype: int, destaddr: int, storeval: int) -> void:
	match desttype:
		0:
			pass  # do nothing; discard the value.
		1:  # main memory.
			state.mem.write4(destaddr, storeval)
		2:  # locals.
			destaddr += state.localsbase
			_stk_w4(destaddr, storeval)
		3:  # push on stack.
			if state.stackptr + 4 > state.stacksize:
				_fatal("Stack overflow in store operand.")
				return
			_stk_w4(state.stackptr, storeval)
			state.stackptr += 4
		_:
			_fatal("Unknown destination type in store operand.")






## operand.c store_operand_s (lines 631-661), verbatim: _s masks to 16 bits and
## writes 2-byte (mode 3 still pushes 4 bytes).
func store_operand_s(desttype: int, destaddr: int, storeval: int) -> void:
	storeval = storeval & 0xFFFF
	match desttype:
		0:
			pass
		1:  # main memory.
			state.mem.write2(destaddr, storeval)
		2:  # locals.
			destaddr += state.localsbase
			_stk_w2(destaddr, storeval)
		3:  # push on stack. A four-byte value is actually pushed.
			if state.stackptr + 4 > state.stacksize:
				_fatal("Stack overflow in store operand.")
				return
			_stk_w4(state.stackptr, storeval)
			state.stackptr += 4
		_:
			_fatal("Unknown destination type in store operand.")


## operand.c store_operand_b (lines 663-693), verbatim: _b masks to 8 bits and
## writes 1-byte (mode 3 still pushes 4 bytes).
func store_operand_b(desttype: int, destaddr: int, storeval: int) -> void:
	storeval = storeval & 0xFF
	match desttype:
		0:
			pass
		1:  # main memory.
			state.mem.write1(destaddr, storeval)
		2:  # locals.
			destaddr += state.localsbase
			_stk_w1(destaddr, storeval)
		3:  # push on stack. A four-byte value is actually pushed.
			if state.stackptr + 4 > state.stacksize:
				_fatal("Stack overflow in store operand.")
				return
			_stk_w4(state.stackptr, storeval)
			state.stackptr += 4
		_:
			_fatal("Unknown destination type in store operand.")


## The C fatal_error analogue: one signal emission, one message string.
func _fatal(message: String) -> void:
	fatal.emit(message)
