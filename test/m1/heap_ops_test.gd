# HeapOps harness — inform7-godot#23 (M1 Heap family: mzero 0x170/mcopy 0x171/
# malloc 0x178 (Store operand router-applied)/mfree 0x179 + heap.c allocator).
# Tier: pr-validation — per-spec tag: pr-validation-ig23 (code-specific change test
# for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/heap_ops_test.gd
# Behavior asserted (SC-1, item 1): vm/HeapOps.gd exists as a RefCounted with the
# 9 named methods and no heap_is_active surface (the inactive check is
# heap_start == 0, exactly as heap.c uses it); the 4 heap rows are registered in
# the handler registry (malloc's Store operand is router-applied — not a
# store-class row) and each dispatches to its family handler — never the
# unregistered-opcode fatal — with the family fatal signal reaching the router's
# shared fatal surface. Delivered families are untouched (0x10 add + 0x110 random
# guards). Sections carried forward by items 2-3 join the tag.
# Reference ground: .tools/ref-terp/src/glulxe/exec.c 769-805, heap.c, vm.c
# 212-258 — never edited to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const HeapOps := preload("res://addons/glulxe_gd/vm/HeapOps.gd")

## The 9 methods R-1 names. heap_is_active is intentionally absent (the spec's
## function set is exactly 9).
const METHODS := ["mzero", "mcopy", "malloc", "mfree",
	"heap_alloc", "heap_free", "heap_clear", "heap_get_start", "heap_get_summary"]

## Row table: opcode → [method, stream bytes]. Opcodes >= 0x80 use the two-byte
## form ([0x81, 0x70] → (0x81 & 0x7F) << 8 | 0x70 = 0x170 — the router_test
## precedent); the operand mode-nibble bytes are 0x00 (constant-zero loads,
## discard stores) and the fresh fixture's zeroed memory supplies them
## implicitly, so the streams carry only the opcode bytes. At the scaffold the
## instruction's only observable is which fatal surfaces.
const ROWS := {
	0x170: ["mzero", [0x81, 0x70]],
	0x171: ["mcopy", [0x81, 0x71]],
	0x178: ["malloc", [0x81, 0x78]],
	0x179: ["mfree", [0x81, 0x79]],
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
	# Load-path parity (the load commit: endmem/origendmem = the initial 256-byte
	# memory; heap_alloc's extension math and the resize guards read both).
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


func _mem_slice(vm: GlulxeVM, addr: int, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(vm.state.mem.mem[addr + i])
	return out


func _stk_word_at(vm: GlulxeVM, addr: int) -> int:
	return (vm.state.stack[addr] << 24) | (vm.state.stack[addr + 1] << 16) \
			| (vm.state.stack[addr + 2] << 8) | vm.state.stack[addr + 3]


## Harness-side fake collaborator (the DI test pattern — item 3's RED): the
## private resize route is overridden to return failure, so heap_alloc's
## out-of-space mapping (resize failure -> 1 -> return 0, heap.c 149-151) is
## asserted deterministically — no engine-time OOM, no gigabyte allocation.
## HeapOps itself is unchanged (no behavior added: the override lives here).
class ResizeFailsHeapOps:
	extends "res://addons/glulxe_gd/vm/HeapOps.gd"

	func _resize_memory(newlen: int) -> int:
		return 1


func _initialize() -> void:
	# --- Structural fact check (SC-1): RefCounted carrying exactly the 9 named
	# methods — and not heap_is_active (the 9-function set is the contract).
	var ops = HeapOps.new()
	_check("HeapOps is a RefCounted", ops is RefCounted)
	for method: String in METHODS:
		_check("method present: %s" % method, ops.has_method(method))
	_check("heap_is_active not exposed (9-function set)", not ops.has_method("heap_is_active"))

	# --- Router wiring (SC-1): the composition root constructs the family and
	# registers the 4 rows in the handler registry (malloc's Store operand is
	# router-applied per the value/side-effect split — not a store-class row).
	var vm := _fab_vm()
	_check("GlulxeVM constructs heap_ops", vm.heap_ops != null)
	for key: int in ROWS:
		_check("opcode %08X registered in families" % key, vm.families.has(key))
		_check("opcode %08X not in store_families" % key, not vm.store_families.has(key))

	# --- Dispatch (SC-1): every row reaches its family handler — the surfaced
	# fatal is never the unregistered-opcode fatal (at the scaffold the family's
	# unimplemented fatal surfaces; once a body lands, the row completes cleanly —
	# the invariant is "no Illegal-or-unimplemented").
	for key: int in ROWS:
		var v2 := _fab_vm()
		_dispatch(v2, ROWS[key][1])
		var reached: bool = not fatals.any(
				func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented"))
		_check("opcode %08X (%s) dispatched to its handler (no unregistered-opcode fatal)"
				% [key, ROWS[key][0]], reached)

	# --- Guard: delivered families untouched — op_add (0x10, from #19) still
	# dispatches and stores through the router, and op_random (0x110, the #18
	# RNG wiring) still dispatches.
	var vg := _fab_vm()
	var code := [0x10, 0x11, 0x05, 0x07, 0x09, 0x80]
	for i in range(code.size()):
		vg.state.mem.mem[0x40 + i] = code[i]
	vg.state.pc = 0x40
	fatals.clear()
	_check("guard: delivered op_add row ran without fatal", vg._execute_instruction() and fatals.is_empty())
	_check("guard: op_add stored 16 to 0x80",
			[vg.state.mem.mem[0x80], vg.state.mem.mem[0x81], vg.state.mem.mem[0x82], vg.state.mem.mem[0x83]] == [0, 0, 0, 16])
	var vr := _fab_vm()
	_dispatch(vr, [0x81, 0x10, 0x80])
	_check("guard: delivered op_random row ran without fatal", not fatals.any(
			func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented")))

	# --- SC-2 (item 2): mzero/mcopy — the byte-machine section. Reference
	# ground: exec.c 769-797 (mzero: MemW1 zero loop; mcopy: the direction flip —
	# forward when dest < src, backward with both pointers pre-advanced by
	# count-1 otherwise; count 0 writes nothing — the loop never runs).
	var m := _fab_vm()
	var hv = m.heap_ops

	for a in range(0x80, 0x90):
		m.state.mem.mem[a] = 0xAA
	hv.mzero(8, 0x84)
	_check(" mzero zeroes count bytes at addr",
			_mem_slice(m, 0x84, 8) == [0, 0, 0, 0, 0, 0, 0, 0])
	_check(" mzero leaves bytes beyond count untouched",
			m.state.mem.mem[0x83] == 0xAA and _mem_slice(m, 0x8C, 4) == [0xAA, 0xAA, 0xAA, 0xAA])

	m = _fab_vm()
	hv = m.heap_ops
	m.state.mem.mem[0x90] = 0xAA
	hv.mzero(0, 0x90)
	_check(" mzero count 0 writes nothing", m.state.mem.mem[0x90] == 0xAA)
	_check(" mzero count 0 raises no fatal", fatals.is_empty())

	m = _fab_vm()
	hv = m.heap_ops
	var pattern := [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88]
	for i in range(8):
		m.state.mem.mem[0x20 + i] = pattern[i]
	hv.mcopy(8, 0x20, 0x30)
	_check(" mcopy non-overlapping copies the pattern", _mem_slice(m, 0x30, 8) == pattern)
	_check(" mcopy leaves the source region untouched", _mem_slice(m, 0x20, 8) == pattern)

	m = _fab_vm()
	hv = m.heap_ops
	for a in range(0x10, 0x16):
		m.state.mem.mem[a] = 0
	m.state.mem.mem[0x10] = 1
	m.state.mem.mem[0x11] = 2
	m.state.mem.mem[0x12] = 3
	m.state.mem.mem[0x13] = 4
	m.state.mem.mem[0x14] = 5
	m.state.mem.mem[0x15] = 6
	hv.mcopy(4, 0x12, 0x10)
	_check(" mcopy overlapping forward (dest < src) matches the reference bytes",
			_mem_slice(m, 0x10, 6) == [3, 4, 5, 6, 5, 6])

	m = _fab_vm()
	hv = m.heap_ops
	m.state.mem.mem[0x10] = 1
	m.state.mem.mem[0x11] = 2
	m.state.mem.mem[0x12] = 3
	m.state.mem.mem[0x13] = 4
	m.state.mem.mem[0x14] = 5
	m.state.mem.mem[0x15] = 6
	hv.mcopy(4, 0x10, 0x12)
	_check(" mcopy overlapping backward (dest > src) matches the reference bytes",
			_mem_slice(m, 0x10, 6) == [1, 2, 1, 2, 3, 4])

	m = _fab_vm()
	hv = m.heap_ops
	m.state.mem.mem[0x10] = 1
	m.state.mem.mem[0x11] = 2
	m.state.mem.mem[0x12] = 3
	m.state.mem.mem[0x13] = 4
	m.state.mem.mem[0x14] = 5
	m.state.mem.mem[0x15] = 6
	# Decoded path: mcopy(count=4, src=0x10, dest=0x12) through the router at
	# 0x171 — mode byte 0x11 0x01 (mode 1, 1-byte constants), value bytes
	# 04 10 12; the backward-overlap body through the decoded route.
	_dispatch(m, [0x81, 0x71, 0x11, 0x01, 0x04, 0x10, 0x12])
	_check(" mcopy decoded path (0x171 router row) produces the reference bytes",
			_mem_slice(m, 0x10, 6) == [1, 2, 1, 2, 3, 4])

	# --- SC-3 (item 3): the heap allocator — fixed alloc/free sequences
	# asserted against the reference algorithm's summary arrays as literals,
	# merge-at-alloc, auto-deactivation, heap_clear/heap_get_start, the
	# 0x178/0x179 decoded paths, and the out-of-space mapping. Reference
	# ground: heap.c (read in full); exec.c 799-805.
	var mh := _fab_vm()
	var hv3 = mh.heap_ops

	mh.state.mem.mem[0x80] = 0xDE
	mh.state.mem.mem[0x81] = 0xAD
	_check(" heap_alloc(4) returns 0x100 (seeds heap_start at oldendmem)", hv3.heap_alloc(4) == 0x100)
	_check(" extension preserves existing bytes (content guard)",
			mh.state.mem.mem[0x80] == 0xDE and mh.state.mem.mem[0x81] == 0xAD)
	_check(" heap_get_start reports the seed", hv3.heap_get_start() == 0x100)
	_check(" heap_alloc(8) carves the seed block's remainder (0x104)", hv3.heap_alloc(8) == 0x104)
	_check(" summary after two allocs matches the reference array",
			hv3.heap_get_summary() == PackedInt32Array([0x100, 2, 0x100, 4, 0x104, 8]))
	_check(" endmem extended to 0x200", mh.state.endmem == 0x200 and mh.state.mem.mem.size() == 0x200)
	_check(" grown range zeroed (vm.c 247-251 parity)",
			mh.state.mem.mem[0x1F8] == 0 and mh.state.mem.mem[0x1FF] == 0)

	hv3.heap_free(0x100)
	_check(" freed block excluded from the summary while the count persists",
			hv3.heap_get_summary() == PackedInt32Array([0x100, 1, 0x104, 8]))

	# Merge-at-alloc with a live count (the reference's heap_free auto-deactivates
	# on alloc_count <= 0 — freeing the entire set is the deactivate assert below):
	# three 64-byte allocations, free the first two, then alloc(80) merges the
	# adjacent free pair (64+64 = 128 >= 80) and takes the merged run at 0x100.
	var mm := _fab_vm()
	var hmv = mm.heap_ops
	_check(" merge seq: alloc(64) -> 0x100", hmv.heap_alloc(64) == 0x100)
	_check(" merge seq: alloc(64) -> 0x140", hmv.heap_alloc(64) == 0x140)
	_check(" merge seq: alloc(64) -> 0x180", hmv.heap_alloc(64) == 0x180)
	hmv.heap_free(0x100)
	hmv.heap_free(0x140)
	_check(" merge seq: summary with the free pair unmerged before the take",
			hmv.heap_get_summary() == PackedInt32Array([0x100, 1, 0x180, 64]))
	_check(" merge seq: merged run taken at 0x100 (the discriminating address)",
			hmv.heap_alloc(80) == 0x100)
	_check(" merge seq: merged-take summary matches the reference array",
			hmv.heap_get_summary() == PackedInt32Array([0x100, 2, 0x100, 80, 0x180, 64]))

	# heap_free fatals: not-found and already-free (heap.c 236-237, message parity).
	var mf := _fab_vm()
	var hmf = mf.heap_ops
	hmf.heap_alloc(4)
	hmf.heap_alloc(8)
	hmf.heap_free(0x100)
	hmf.heap_free(0x100)
	_check(" heap_free of an already free address raises the family fatal",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("Attempt to free unallocated address")))
	hmf.heap_free(0x300)
	_check(" heap_free of an unallocated address raises the family fatal",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("Attempt to free unallocated address")))

	# Deactivation: freeing every allocation runs heap_clear — summary empty,
	# heap_start 0, memory reverted to heap_start (the grown range discarded).
	hmv.heap_free(0x100)
	hmv.heap_free(0x180)
	_check(" freed-everything summary is empty", hmv.heap_get_summary() == PackedInt32Array())
	_check(" deactivated heap_get_start reports 0", hmv.heap_get_start() == 0)
	_check(" deactivated memory reverted to heap_start",
			mm.state.endmem == 0x100 and mm.state.mem.mem.size() == 0x100)
	_check(" heap_alloc on an inactive heap reactivates it", hmv.heap_alloc(8) == 0x100)
	_check(" reactivated summary matches the reference array",
			hmv.heap_get_summary() == PackedInt32Array([0x100, 1, 0x100, 8]))

	# Decoded paths: malloc's address stores through the router's Store operand
	# (mode byte 0x81 — first operand low nibble 1 = load 1-byte constant,
	# second operand high nibble 8 = store mode 8, stack push; the push
	# consumes no value bytes); mfree's family fatal surfaces through the
	# decoded route.
	var md := _fab_vm()
	_dispatch(md, [0x81, 0x78, 0x81, 0x04])
	_check(" decoded 0x178: the address pushed and stored through the router",
			md.state.stackptr == 4 and _stk_word_at(md, 0) == 0x100)
	_check(" decoded 0x178: summary reflects the allocation",
			md.heap_ops.heap_get_summary() == PackedInt32Array([0x100, 1, 0x100, 4]))
	_dispatch(md, [0x81, 0x79, 0x01, 0x00])
	_check(" decoded 0x179: freeing an unallocated address raises the family fatal",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("Attempt to free unallocated address")))

	# Out-of-space: heap_alloc maps the resize failure to 0 (heap.c 149-151,
	# change_memsize failure -> return 0) — through the harness-side fake
	# collaborator; the real mechanism is the documented PackedByteArray.resize()
	# Error contract (the engine refused nothing <= 4 GB per the 2027-01-01
	# probe; the reference's route is equally machine-dependent under the
	# glui32 cap). No gigabyte allocation, no engine-time OOM.
	var fo: ResizeFailsHeapOps = ResizeFailsHeapOps.new(md.state)
	fatals.clear()
	var got: int = fo.heap_alloc(0x100)
	_check(" too-large heap_alloc returns 0, not a fatal (the fake resize route)",
			got == 0 and fatals.is_empty())
	_check(" too-large heap_alloc leaves the heap state unchanged",
			fo.heap_start == 0 and fo.alloc_count == 0 and fo.blocks.is_empty())

	if bad != 0:
		printerr("heap_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("HeapOpsTest: all assertions passed")
	quit(0)
