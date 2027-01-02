## M1 quit/verify/restart opcode family (inform7-godot#27) — the three exec.c
## dispatch surfaces, one method surface:
##   quit     exec.c op_quit (749-751): done_executing = TRUE — the family
##            emits done_executing (the CallOps/ControlFlowOps normal-stop
##            signal precedent; the composition root stops the loop)
##   verify   exec.c op_verify (677-680): the 0/1 result of the verify route —
##            the serial.c perform_verify port (injected; never the checksum
##            value itself)
##   restart  exec.c op_restart (682-685): the shared vm_restart reset (spec
##            KDD 1 — a VM concern, not a family-local re-init; the single
##            reset path lives on the composition root)
## Composition shape: thin delegation surface — the injected-Callable seam
## (the #24 StringOps emission-seam precedent): the routes are injected
## Callables and there is no GlulxeVM back-reference. These three opcodes'
## own paths raise no fatal (quit is a flag emission, verify returns the
## 0/1 its route computed, restart's reset failures fatal through the
## route's own VM surface), so the family defines no fatal signal.
extends RefCounted

## The injected verify route — the composition root's perform_verify port
## (serial.c 1355-1399, the 0/1 verification result).
var verify_route: Callable = Callable()

## The injected restart route — the composition root's vm_restart reset
## (vm.c 156-210, the shared VM reset).
var restart_route: Callable = Callable()

signal done_executing()


func _init(p_verify_route: Callable, p_restart_route: Callable) -> void:
	verify_route = p_verify_route
	restart_route = p_restart_route


## op_quit (exec.c 749-751, verbatim): done_executing = TRUE — the event loop
## exits cleanly (the side-effect row; no Store operand, the operand table's
## [0, 4, []]).
func quit() -> void:
	done_executing.emit()


## op_verify (exec.c 677-680, verbatim): value = perform_verify() — the 0/1
## verification result (0 when the re-computed sum matches the header
## checksum, 1 on mismatch, malformed file, or read failure — never the
## checksum value itself); the router applies the row's Store operand (the
## operand table's [1, 4, [2]]).
func verify() -> int:
	return verify_route.call()


## op_restart (exec.c 682-685, verbatim): the shared vm_restart reset (spec
## KDD 1 — the single reset path, a shared VM concern, not a family-local
## re-init). Side effect; after the reset, execution continues from the
## re-entered start function's pc (vm_restart's enter_function step).
func restart() -> void:
	restart_route.call()
