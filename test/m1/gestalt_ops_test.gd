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
# surface; the family's four opcode rows are not yet registered (the rows land
# with items 2-3). Sections carried forward by items 2-3 join the tag.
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
## The four family rows; none is registered before its body lands.
const ROWS := [0x100, 0x101, 0x102, 0x103]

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
	# fatal to the shared surface; the 4 rows are not yet registered.
	var vm := _fab_vm()
	_check("GlulxeVM constructs gestalt_ops", vm.gestalt_ops != null)
	for key: int in ROWS:
		_check("opcode %08X not yet registered (rows land with items 2-3)" % key,
				not vm.families.has(key) and not vm.store_families.has(key))

	if bad != 0:
		printerr("gestalt_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("GestaltOpsTest: all assertions passed")
	quit(0)
