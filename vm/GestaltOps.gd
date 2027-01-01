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
## Scaffold (item 1): the five bodies land with items 2-3 — each pending stub
## emits the family fatal.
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


## Pending stubs — bodies land with items 2-3 (inform7-godot#25).
func gestalt(_selector: int, _val2: int) -> int:
	_fatal("pending body: gestalt, inform7-godot#25 item 2")
	return 0


func debugtrap(_val: int) -> void:
	_fatal("pending body: debugtrap, inform7-godot#25 item 3")


func getmemsize() -> int:
	_fatal("pending body: getmemsize, inform7-godot#25 item 3")
	return 0


func setmemsize(_newlen: int) -> int:
	_fatal("pending body: setmemsize, inform7-godot#25 item 3")
	return 0


func change_memsize(_newlen: int) -> int:
	_fatal("pending body: change_memsize, inform7-godot#25 item 3")
	return 1
