class_name ArithmeticOps
extends RefCounted
## The M1 arithmetic/logic opcode family (inform7-godot#19): the port of exec.c's
## op_add..op_ushiftr inline cases — 13 methods for the 13 family rows (0x10-0x15,
## 0x18-0x1E). One method per opcode; each takes its Load operands as named ints,
## normalizes its inputs through mask32, and returns the 32-bit-masked result —
## pure value methods: no execution-state member or write, and the router
## stores each result (per the operand-table row, umbrella R-5).
##
## Signed views (C parity): exec.c reads the operands as glsi32 — a glui32 value
## reinterpreted as signed (_op_random's precedent). div/mod port the C
## sign-handling verbatim: operands convert to positive magnitudes, truncating
## division toward zero, the remainder's sign follows the dividend, and the two
## fatal cases surface the exact reference strings through the fatal signal (the
## StoreTarget fatal-surface precedent). A raised fatal ends execution — the
## router never stores after a fatal (exec.c fatal_error returns early).

signal fatal(message: String)

const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")

## The reference's 32-bit sign-boundary constant (unsign 2^31) and its
## signed-view size; used per the C casts ((glui32)vals0 == 0x80000000 etc.).
const SIGN32 := 0x80000000

## The canonical mask home (umbrella R-7): this class delegates every mask to
## GlulxMemory.mask32 — the single 32-bit-mask helper; the family re-inlines
## nothing (a family-local mask literal would be a second R-7 helper).
var mem: GlulxMemory


func _init(memory: GlulxMemory = null) -> void:
	mem = memory if memory != null else GlulxMemory.new()


## The single mask: delegated to the canonical GlulxMemory.mask32 (umbrella R-7).
func mask32(val: int) -> int:
	return mem.mask32(val)


## The glui32 → glsi32 reinterpretation: the 32-bit unsigned value's signed view
## (_op_random's precedent; exec.c's vals0/vals1 are glsi32).
func _signed32(val: int) -> int:
	var lo: int = mask32(val)
	if lo >= SIGN32:
		lo -= 0x100000000
	return lo


## op_add: value = inst[0].value + inst[1].value (masked).
func add(a: int, b: int) -> int:
	return mask32(mask32(a) + mask32(b))


## op_sub: value = inst[0].value - inst[1].value (masked).
func sub(a: int, b: int) -> int:
	return mask32(mask32(a) - mask32(b))


## op_mul: value = inst[0].value * inst[1].value (masked; the 64-bit
## intermediate truncates its high bits away — mod 2^32 is invariant).
func mul(a: int, b: int) -> int:
	return mask32(mask32(a) * mask32(b))


## op_div (exec.c 118-153, verbatim): the two fatal guards, then positive
## magnitude conversion, truncating division toward zero, sign re-applied.
func div(a: int, b: int) -> int:
	var vals0: int = _signed32(a)
	var vals1: int = _signed32(b)
	if vals1 == 0:
		fatal.emit("Division by zero.")
		return mask32(0)
	if vals1 == -1 and mask32(a) == SIGN32:
		fatal.emit("Division overflow.")
		return mask32(0)
	var val0: int
	var val1: int
	var value: int
	if vals0 < 0:
		val0 = mask32(-mask32(a))
		if vals1 < 0:
			val1 = mask32(-mask32(b))
			value = val0 / val1
		else:
			val1 = vals1
			value = -(val0 / val1)
	else:
		val0 = vals0
		if vals1 < 0:
			val1 = mask32(-mask32(b))
			value = -(val0 / val1)
		else:
			val1 = vals1
			value = val0 / val1
	return mask32(value)


## op_mod (exec.c 155-176, verbatim): the two fatal guards, then the divisor made
## positive, the result's sign follows the dividend.
func mod(a: int, b: int) -> int:
	var vals0: int = _signed32(a)
	var vals1: int = _signed32(b)
	if vals1 == 0:
		fatal.emit("Division by zero doing remainder.")
		return mask32(0)
	if vals1 == -1 and mask32(a) == SIGN32:
		fatal.emit("Division overflow doing remainder.")
		return mask32(0)
	var val1: int
	if vals1 < 0:
		val1 = mask32(-mask32(b))
	else:
		val1 = vals1
	var value: int
	if vals0 < 0:
		var val0: int = mask32(-mask32(a))
		value = -(val0 % val1)
	else:
		value = vals0 % val1
	return mask32(value)


## op_neg: value = (-(glui32)vals0) — the two's-complement negation, masked.
func neg(a: int) -> int:
	return mask32(-mask32(a))


## op_bitand / op_bitor / op_bitxor: the bitwise operations on the masked views.
func bitand(a: int, b: int) -> int:
	return mask32(mask32(a) & mask32(b))


func bitor(a: int, b: int) -> int:
	return mask32(mask32(a) | mask32(b))


func bitxor(a: int, b: int) -> int:
	return mask32(mask32(a) ^ mask32(b))


## op_bitnot: value = ~(inst[0].value), masked.
func bitnot(a: int) -> int:
	return mask32(~mask32(a))


## op_shiftl (exec.c, verbatim): the count read as glsi32; < 0 or >= 32 returns
## 0, else the 32-bit logical (unsigned) left shift.
func shiftl(a: int, count: int) -> int:
	var vals0: int = _signed32(count)
	if vals0 < 0 or vals0 >= 32:
		return mask32(0)
	return mask32(mask32(a) << vals0)


## op_ushiftr: as shiftl, the 32-bit logical right shift.
func ushiftr(a: int, count: int) -> int:
	var vals0: int = _signed32(count)
	if vals0 < 0 or vals0 >= 32:
		return mask32(0)
	return mask32(mask32(a) >> vals0)


## op_sshiftr (exec.c, verbatim): the edge arm returns the all-ones word when the
## value's sign bit is set (else 0) for counts < 0 or >= 32; in range, the
## sign-replicating arithmetic shift of the value's signed view — the pinned
## engine's >> on a runtime negative int sign-extends (exec.c's "somewhat
## foolhardy" C assumption holds here), so mask32 takes the low 32 bits of the
## sign-extended shift.
func sshiftr(a: int, count: int) -> int:
	var vals0: int = _signed32(count)
	var aval: int = mask32(a)
	if vals0 < 0 or vals0 >= 32:
		if (aval & SIGN32) != 0:
			return mask32(-1)
		return mask32(0)
	return mask32(_signed32(a) >> vals0)
