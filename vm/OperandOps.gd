## M1 copy/load/store/stack opcode family (inform7-godot#22) — one method per
## opcode over exec.c's inline cases (lines 377-547):
##   copy/copys/copyb/sexs/sexb        exec.c 377-408
##   aload/aloads/aloadb/aloadbit      exec.c 411-443
##   astore/astores/astoreb/astorebit  exec.c 444-476
##   stkcount/stkpeek/stkswap/stkcopy/stkroll  exec.c 478-547
## Value opcodes return their store value (the router applies the Store operand
## via StoreTarget); side-effect opcodes mutate memory/stack through
## GlulxMemory/MachineState; copys/copyb are store-class rows — their stores are
## handler-owned via StoreTarget.store_operand_s/_b (R-2's clamped variants;
## the router's generic store step applies store_operand only). Family fatals
## surface through the fatal signal (the ArithmeticOps/CallOps precedent).
extends RefCounted

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const StoreTarget := preload("res://addons/glulxe_gd/vm/StoreTarget.gd")

signal fatal(message: String)

var state: MachineState = null
var store: StoreTarget = null


func _init(p_state: MachineState = null, p_store: StoreTarget = null) -> void:
	state = p_state
	store = p_store


func _fatal(message: String) -> void:
	fatal.emit(message)


## The glsi32 view of a mask32'd decoded operand (exec.c line 32): the 32-bit
## operand value reinterpreted as signed — the _op_random precedent.
func _signed_32(value: int) -> int:
	var v: int = state.mem.mask32(value)
	if v >= 0x80000000:
		v -= 0x100000000
	return v


# --- Value opcodes: return the store value; the router stores. ----------------

## op_copy (exec.c 377-384): value ← the Load operand; router stores it.
func copy(value: int) -> int:
	return value


## op_copys (exec.c 385-388): store-class row; applies the clamped store
## (store_operand_s masks & 0xFFFF — operand.c 636).
func copys(value: int, store_dest: Array) -> void:
	store.store_operand_s(store_dest[0], store_dest[1], value)


## op_copyb (exec.c 389-393): store-class row; applies the clamped store
## (store_operand_b masks & 0xFF — operand.c 668).
func copyb(value: int, store_dest: Array) -> void:
	store.store_operand_b(store_dest[0], store_dest[1], value)


## op_sexs (exec.c 394-401): sign-extend 16 bits.
func sexs(value: int) -> int:
	var val0: int = value
	if val0 & 0x8000:
		val0 |= 0xFFFF0000
	else:
		val0 &= 0x0000FFFF
	return state.mem.mask32(val0)


## op_sexb (exec.c 402-410): sign-extend 8 bits.
func sexb(value: int) -> int:
	var val0: int = value
	if val0 & 0x80:
		val0 |= 0xFFFFFF00
	else:
		val0 &= 0x000000FF
	return state.mem.mask32(val0)


## op_aload (exec.c 411-416): Mem4 at base + 4*index.
func aload(base: int, index: int) -> int:
	return state.mem.read4(state.mem.mask32(base + 4 * index))


## op_aloads (exec.c 417-422): Mem2 at base + 2*index.
func aloads(base: int, index: int) -> int:
	return state.mem.read2(state.mem.mask32(base + 2 * index))


## op_aloadb (exec.c 423-428): Mem1 at base + index.
func aloadb(base: int, index: int) -> int:
	return state.mem.read1(state.mem.mask32(base + index))


## op_aloadbit (exec.c 429-443): the (vals0 & 7) bit of the byte at the signed
## offset; vals0 is the glsi32 view of the second Load operand (the wrapper
## applies it).
func aloadbit(base: int, vals0: int) -> int:
	var val1: int = vals0 & 7
	var value: int = base
	if vals0 >= 0:
		value += vals0 >> 3
	else:
		value -= 1 + ((-1 - vals0) >> 3)
	if state.mem.read1(state.mem.mask32(value)) & (1 << val1):
		return 1
	return 0


## op_stkcount (exec.c 478-481): words on the current frame's value stack.
func stkcount() -> int:
	return (state.stackptr - state.valstackbase) / 4


## op_stkpeek (exec.c 482-488): the count operand's *4 product wraps through
## the glui32 arithmetic (mask32) — the reinterpreted view drives the `vals0 < 0
## ||` leg, and the identical-message range guard catches it either way.
func stkpeek(vals0: int) -> int:
	vals0 = state.mem.mask32(vals0 * 4)
	if vals0 < 0 or vals0 >= (state.stackptr - state.valstackbase):
		_fatal("Stkpeek outside current stack range.")
		return 0
	return _stk_read4(state.stackptr - (vals0 + 4))


# --- Side-effect opcodes: mutate memory/stack; return nothing. ----------------

## op_astore (exec.c 444-449): MemW4 at base + 4*index.
func astore(base: int, index: int, value: int) -> void:
	state.mem.write4(state.mem.mask32(base + 4 * index), value)


## op_astores (exec.c 450-455): MemW2 at base + 2*index.
func astores(base: int, index: int, value: int) -> void:
	state.mem.write2(state.mem.mask32(base + 2 * index), value)


## op_astoreb (exec.c 456-461): MemW1 at base + index.
func astoreb(base: int, index: int, value: int) -> void:
	state.mem.write1(state.mem.mask32(base + index), value)


## op_astorebit (exec.c 462-476): set/clear the (vals0 & 7) bit in the
## existing byte; vals0 is the glsi32 view of the second Load operand.
func astorebit(base: int, vals0: int, value: int) -> void:
	var val1: int = vals0 & 7
	var addr: int = base
	if vals0 >= 0:
		addr += vals0 >> 3
	else:
		addr -= 1 + ((-1 - vals0) >> 3)
	var val0: int = state.mem.read1(state.mem.mask32(addr))
	if value:
		val0 |= 1 << val1
	else:
		val0 &= ~(1 << val1)
	state.mem.write1(state.mem.mask32(addr), val0)


## op_stkswap (exec.c 489-497): swap the top two stack words.
func stkswap() -> void:
	if state.stackptr < state.valstackbase + 8:
		_fatal("Stack underflow in stkswap.")
		return
	var val0: int = _stk_read4(state.stackptr - 4)
	var val1: int = _stk_read4(state.stackptr - 8)
	_stk_w4(state.stackptr - 4, val1)
	_stk_w4(state.stackptr - 8, val0)


## op_stkcopy (exec.c 498-514): copy the top vals0 words to the top; vals0 is
## the glsi32 view (the wrapper applies it) — the negative-operand guard is a
## live path.
func stkcopy(vals0: int) -> void:
	if vals0 < 0:
		_fatal("Negative operand in stkcopy.")
		return
	if vals0 == 0:
		return
	if state.stackptr < state.valstackbase + vals0 * 4:
		_fatal("Stack underflow in stkcopy.")
		return
	if state.stackptr + vals0 * 4 > state.stacksize:
		_fatal("Stack overflow in stkcopy.")
		return
	var addr: int = state.stackptr - vals0 * 4
	for ix in range(vals0):
		var value: int = _stk_read4(addr + ix * 4)
		_stk_w4(state.stackptr + ix * 4, value)
	state.stackptr += vals0 * 4


## op_stkroll (exec.c 515-547): roll the stack per the reference's two-case
## % vals0 arithmetic (`-(glui32)vals1` is the unsigned negate — GDScript's
## mask32(-vals1)); the count operand vals0 and vals1 carry the glsi32 view
## (the wrapper applies it). Guard order verbatim: negative → underflow →
## the vals0 == 0 no-op.
func stkroll(vals0: int, vals1: int) -> void:
	if vals0 < 0:
		_fatal("Negative operand in stkroll.")
		return
	if state.stackptr < state.valstackbase + vals0 * 4:
		_fatal("Stack underflow in stkroll.")
		return
	if vals0 == 0:
		return
	if vals1 > 0:
		vals1 = vals1 % vals0
		vals1 = vals0 - vals1
	else:
		vals1 = state.mem.mask32(-vals1) % vals0
	if vals1 == 0:
		return
	var addr: int = state.stackptr - vals0 * 4
	for ix in range(vals1):
		var value: int = _stk_read4(addr + ix * 4)
		_stk_w4(state.stackptr + ix * 4, value)
	for ix in range(vals0):
		var value2: int = _stk_read4(addr + (vals1 + ix) * 4)
		_stk_w4(addr + ix * 4, value2)


# --- Stack-plane word access (big-endian, the glulxe.h Stk4/StkW4 macros; the
# CallOps helper precedent — the stack plane is a byte-addressed big-endian
# plane, not a host word array). ------------------------------------------------

func _stk_read4(addr: int) -> int:
	return (state.stack[addr] << 24) | (state.stack[addr + 1] << 16) \
			| (state.stack[addr + 2] << 8) | state.stack[addr + 3]


func _stk_w4(addr: int, val: int) -> void:
	state.stack[addr] = (val >> 24) & 0xFF
	state.stack[addr + 1] = (val >> 16) & 0xFF
	state.stack[addr + 2] = (val >> 8) & 0xFF
	state.stack[addr + 3] = val & 0xFF
