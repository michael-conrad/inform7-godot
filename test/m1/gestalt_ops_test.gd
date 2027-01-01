# GestaltOps harness — inform7-godot#25 (M1 gestalt/memsize/debugtrap family:
# op_gestalt 0x100 / op_debugtrap 0x101 / op_getmemsize 0x102 / op_setmemsize
# 0x103 + the do_gestalt selector table and the vm.c change_memsize port).
# Tier: pr-validation — per-spec tag: pr-validation-ig25 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/gestalt_ops_test.gd
# Behavior asserted (SC-1, item 1): vm/GestaltOps.gd exists as a RefCounted with
# the 5 named methods (gestalt, debugtrap, getmemsize, setmemsize,
# change_memsize), the fatal signal, and the injected state/heap_ops pair; the
# composition root constructs the family and connects its fatal to the shared
# surface (the per-row registration contract rides items 2-3).
# Behavior asserted (SC-2, item 2): the full 14-selector do_gestalt table —
# every selector asserted against R-2's enumerated answer (the verbatim
# gestalt.c answers, the four documented M1 overrides to 0, default -> 0);
# MAllocHeap against a real allocation (parity with heap_get_start()); the
# 0x100 row registered in the value-row registry (router-applied Store, not a
# store-class row) and the decoded route storing the selector answer.
# Sections carried forward: item 3's memsize/resize/debugtrap sections join
# the tag.
# Reference ground: .tools/ref-terp/src/glulxe/gestalt.c, gestalt.h, vm.c
# 219-253, heap.c 68-76, exec.c 596/625-629 — never edited to make an
# assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const GestaltOps := preload("res://addons/glulxe_gd/vm/GestaltOps.gd")
const HeapOps := preload("res://addons/glulxe_gd/vm/HeapOps.gd")
const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")

## The 5 methods R-1 names.
const METHODS := ["gestalt", "debugtrap", "getmemsize", "setmemsize", "change_memsize"]

## R-2's enumerated answers: selector -> expected M1 value for the 14-selector
## sweep (the reference-table values; the four overrides ride R-2's text).
const SELECTORS := {
	0: 0x00030103,  # GlulxVersion (spec 3.1.3)
	1: 0x00000601,  # TerpVersion (glulxe 0.6.1)
	2: 1,           # ResizeMem (FIXED_MEMSIZE unset)
	3: 0,           # Undo (M1: max_undo_level 0)
	4: 1,           # IOSystem (null-system leg; val2-specific legs below)
	5: 1,           # Unicode
	6: 1,           # MemCopy
	7: 1,           # MAlloc (FIXED_MEMSIZE unset)
	8: -1,          # MAllocHeap (asserted against a real allocation)
	9: 1,           # Acceleration
	10: 0,          # AccelFunc (M1 override: no native functions registered)
	11: 0,          # Float (M1 override)
	12: 0,          # ExtUndo (M1 override)
	13: 0,          # Double (M1 override)
}

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _fab_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(256)
	vm.state.endmem = 0x100
	vm.state.origendmem = 0x100
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	vm.state.pc = 0x40
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


func _dispatch(vm: GlulxeVM, stream: Array) -> void:
	for i in range(stream.size()):
		vm.state.mem.mem[0x40 + i] = stream[i]
	vm.state.pc = 0x40
	fatals.clear()
	vm._execute_instruction()


func _stk_word_at(vm: GlulxeVM, addr: int) -> int:
	return (vm.state.stack[addr] << 24) | (vm.state.stack[addr + 1] << 16) \
			| (vm.state.stack[addr + 2] << 8) | vm.state.stack[addr + 3]


func _initialize() -> void:
	# --- Structural fact check (SC-1): RefCounted carrying exactly the 5 named
	# methods + the fatal signal + the injected state/heap_ops pair.
	var ops = GestaltOps.new(MachineState.new(), HeapOps.new(null))
	_check("GestaltOps is a RefCounted", ops is RefCounted)
	_check("GestaltOps carries the fatal signal", ops.has_signal("fatal"))
	for method: String in METHODS:
		_check("method present: %s" % method, ops.has_method(method))
	_check("GestaltOps holds the injected MachineState", ops.state != null)
	_check("GestaltOps holds the injected HeapOps", ops.heap_ops != null)

	# --- Composition wiring (SC-1): the composition root constructs the family
	# after the heap family (gestalt shares the heap reference) and connects its
	# fatal to the shared surface. (Item 1's row-absence assertion discharged
	# its RED evidence: the rows land with items 2-3, whose sections carry the
	# per-row registration contract.)
	var vm := _fab_vm()
	_check("GlulxeVM constructs gestalt_ops", vm.gestalt_ops != null)

	# --- SC-2: the 14-selector do_gestalt table (item 2). Every selector against
	# R-2's enumerated answer; the state-scoped MAllocHeap asserted against a
	# real allocation. The instance under test is the composition-root family —
	# the same state/heap_ops pair the VM constructs (the boundary crossing).
	_check("0x100 registered in the value-row registry", vm.families.has(0x100))
	_check("0x100 not a store-class row", not vm.store_families.has(0x100))
	var got: int = vm.gestalt_ops.gestalt(0, 0)
	_check("gestalt answers through the family (not the scaffold fatal)",
			fatals.is_empty() and got != 0)
	for selector: int in SELECTORS:
		if selector == 8:
			var addr: int = vm.heap_ops.heap_alloc(8)
			var heap_ans: int = vm.gestalt_ops.gestalt(8, 0)
			_check("gestalt(MAllocHeap) == heap_get_start() after a real malloc",
					heap_ans == vm.heap_ops.heap_get_start() and heap_ans == addr
							and heap_ans != 0)
		else:
			_check("gestalt(%d) == %d" % [selector, SELECTORS[selector]],
					vm.gestalt_ops.gestalt(selector, 0) == SELECTORS[selector])
	# IOSystem's val2 legs + the default leg (exec.c's do_gestalt switch).
	for val2: int in [0, 1, 2]:
		_check("gestalt(IOSystem, val2=%d) accepted" % val2,
				vm.gestalt_ops.gestalt(4, val2) == 1)
	_check("gestalt(IOSystem, val2=3) refused", vm.gestalt_ops.gestalt(4, 3) == 0)
	_check("gestalt(out-of-table 14) -> 0 (the default leg)",
			vm.gestalt_ops.gestalt(14, 0) == 0)
	_check("gestalt(out-of-table 0x7FFF) -> 0 (the default leg)",
			vm.gestalt_ops.gestalt(0x7FFF, 0) == 0)

	# --- SC-2 decoded route: the LLS row's two constant-zero loads + the stack
	# store (mode byte pair 0x00/0x08), asserting the answer stores through the
	# router without any fatal — never the unregistered-opcode fatal.
	_dispatch(vm, [0x81, 0x00, 0x00, 0x08])
	_check("decoded 0x100: no fatal (the row dispatches, the Store applies)",
			fatals.is_empty())
	_check("decoded 0x100: gestalt(0, 0) = 0x00030103 stored on the stack",
			vm.state.stackptr == 4 and _stk_word_at(vm, 0) == 0x00030103)

	if bad != 0:
		printerr("gestalt_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("GestaltOpsTest: all assertions passed")
	quit(0)
