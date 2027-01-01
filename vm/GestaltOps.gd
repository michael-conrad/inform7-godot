## M1 gestalt/memsize/debugtrap opcode family (inform7-godot#25) — the four
## gestalt.c/vm.c opcodes plus the do_gestalt selector table, one method surface:
##   gestalt              gestalt.c do_gestalt (the gestalt.h selector table)
##   debugtrap            exec.c 596 (the reference fatal, the value carried)
##   getmemsize/setmemsize exec.c 625-629 (endmem / the change_memsize route)
##   change_memsize       vm.c 219-253 (the resize: the heap-active refusal
##                        composed with the #23-validated shared resize body)
## Composition shape (umbrella R-4): injected MachineState + injected HeapOps —
## the sibling-reference precedent (CallOps receives control; ControlFlowOps
## receives calls): the MAllocHeap selector value (R-2) and the heap-active flag
## (R-3, expressed as heap_get_start() != 0 — the spec's round-5 resolution) both
## live on the heap family's host-side state. No GlulxeVM back-reference. Family
## fatals surface through the fatal signal (the ArithmeticOps/StoreTarget
## precedent; the router's shared fatal surface applies the VM-level stop).
## Scaffold (items 1-2): superseded — all five bodies delivered (items 2-3).
extends RefCounted

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const HeapOps := preload("res://addons/glulxe_gd/vm/HeapOps.gd")

signal fatal(message: String)

var state: MachineState = null
var heap_ops: HeapOps = null


func _init(p_state: MachineState, p_heap_ops: HeapOps) -> void:
	state = p_state
	heap_ops = p_heap_ops


func _fatal(message: String) -> void:
	fatal.emit(message)


## op_gestalt (exec.c 581-584 dispatch; gestalt.c do_gestalt, verbatim): the
## guard-driven selectors port the reference's switch + guards; the four
## documented M1 overrides ride R-2 (AccelFunc — no native functions are
## registered in M1, so the reference's accel_find_func answers 0 for every
## query; Float/Double — FLOAT_SUPPORT/DOUBLE_SUPPORT unset (deferred M7);
## ExtUndo — the reference returns 1 unconditionally, undo deferred M3). The
## MAllocHeap answer is the heap family's host-side start (heap.c 72-77).
func gestalt(selector: int, val2: int) -> int:
	match selector:
		0:  # gestulx_GlulxVersion: spec 3.1.3
			return 0x00030103
		1:  # gestulx_TerpVersion: glulxe 0.6.1
			return 0x00000601
		2:  # gestulx_ResizeMem: FIXED_MEMSIZE unset
			return 1
		3:  # gestulx_Undo: M1 max_undo_level is 0 (undo deferred M3)
			return 0
		4:  # gestulx_IOSystem: the "null" (0), "filter" (1) and Glk (2) systems
			return 1 if (val2 == 0 or val2 == 1 or val2 == 2) else 0
		5:  # gestulx_Unicode
			return 1
		6:  # gestulx_MemCopy
			return 1
		7:  # gestulx_MAlloc: FIXED_MEMSIZE unset
			return 1
		8:  # gestulx_MAllocHeap
			return heap_ops.heap_get_start()
		9:  # gestulx_Acceleration
			return 1
		10: # gestulx_AccelFunc: M1 override — no native functions to accelerate
			return 0
		11: # gestulx_Float: M1 override — float deferred M7
			return 0
		12: # gestulx_ExtUndo: M1 override — undo deferred M3
			return 0
		13: # gestulx_Double: M1 override — double deferred M7
			return 0
		_:
			return 0


## op_debugtrap (exec.c 596, verbatim): the reference fatal, the operand value
## carried in the parenthetical (main.c fatal_error_handler's fatal_error_i
## format: the message, " (", stream_hexnum(val), ")").
func debugtrap(val: int) -> void:
	_fatal("user debugtrap encountered. (0x%08x)" % val)


## op_getmemsize (exec.c 625-627, verbatim): state.endmem through the Store
## operand (the router applies it).
func getmemsize() -> int:
	return state.endmem


## op_setmemsize (exec.c 628-629, verbatim): the public (internal=FALSE)
## change_memsize route; the returned 0/1 value the router stores.
func setmemsize(newlen: int) -> int:
	return change_memsize(newlen)


## change_memsize (vm.c 219-253, verbatim): the unchanged-size fast return
## comes BEFORE the heap-active refusal (vm.c's guard order — a no-op resize
## succeeds even while the heap is active); the refusal emits the family fatal
## and returns 1 (the family-fatal precedent). The shared resize body is the
## #23-validated port (HeapOps._resize_memory: the origendmem refusal, the
## 256-boundary refusal, the realloc-failure route, the zero-filled growth,
## endmem = newlen) — reuse over duplication; the heap-active flag is the
## spec's round-5 expression: heap_get_start() != 0.
func change_memsize(newlen: int) -> int:
	if newlen == state.endmem:
		return 0
	if heap_ops.heap_get_start() != 0:
		_fatal("Cannot resize Glulx memory space while heap is active.")
		return 1
	return heap_ops._resize_memory(newlen)
