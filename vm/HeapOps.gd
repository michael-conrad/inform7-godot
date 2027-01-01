## M1 heap opcode family (inform7-godot#23) — the four heap opcodes plus
## heap.c's dynamic-allocation machinery, one method surface:
##   mzero/mcopy          exec.c 769-797 (inline byte loops, overlap-safe)
##   malloc/mfree         exec.c 799-805 (delegate to heap.c)
##   heap_alloc/heap_free/heap_clear/heap_get_start/heap_get_summary  heap.c
## Composition shape (umbrella R-4): injected MachineState; no GlulxeVM
## back-reference. The block list is host-side metadata (spec KDD 1: heap.c's
## list is a host-side doubly-linked list of heapblock_t nodes — only the
## heap's data bytes live in VM memory); the save-fidelity surface is
## heap_get_summary. Family fatals surface through the fatal signal (the
## ArithmeticOps/OperandOps precedent).
## Scaffold (item 1): superseded — the mzero/mcopy bodies landed in item 2, the
## allocator machinery in item 3.
extends RefCounted

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")

signal fatal(message: String)

var state: MachineState = null

## heap.c's host-side state, verbatim parity: heap_start (0 = inactive heap),
## alloc_count, and the address-ordered block list of heapblock_t records
## ({addr, len, isfree} — the C dict's prev/next pointers are list bookkeeping;
## the observable contract is address order + isfree + the merge-at-alloc
## behavior).
var heap_start: int = 0
var alloc_count: int = 0
var blocks: Array = []


func _init(p_state: MachineState = null) -> void:
	state = p_state


func _fatal(message: String) -> void:
	fatal.emit(message)


# --- Opcode methods: mzero/mcopy (exec.c), malloc/mfree (heap.c). ------------

## op_mzero (exec.c 769-777, verbatim): writes count zero bytes at addr —
## the MemW1 loop. count 0 runs the loop body zero times (writes nothing).
func mzero(count: int, addr: int) -> void:
	for lx in range(count):
		state.mem.write1(addr + lx, 0)


## op_mcopy (exec.c 778-797, verbatim): copies count bytes src -> dest with the
## reference's overlap-safe direction flip — the ascending read/write loop when
## addrdest < addrsrc; otherwise both pointers pre-advance by count-1 and the
## loop walks down. All-glui32 operands in exec.c: the unsigned compare is kept.
func mcopy(count: int, addrsrc: int, addrdest: int) -> void:
	if addrdest < addrsrc:
		for lx in range(count):
			state.mem.write1(addrdest + lx, state.mem.read1(addrsrc + lx))
	else:
		var srcx: int = addrsrc + (count - 1)
		var dstx: int = addrdest + (count - 1)
		for lx in range(count):
			state.mem.write1(dstx - lx, state.mem.read1(srcx - lx))


## op_malloc (exec.c 799-802, verbatim): value = heap_alloc(len); the router
## applies the Store operand.
func malloc(len: int) -> int:
	return heap_alloc(len)


## op_mfree (exec.c 803-805, verbatim): the side effect delegates to heap_free.
func mfree(addr: int) -> void:
	heap_free(addr)


# --- heap.c machinery: the allocator surface. --------------------------------

## The internal resize route — heap.c's change_memsize(newlen, internal=TRUE)
## calls, ported over state.mem/state.endmem (vm.c 212-258): no-op success at
## the unchanged size; the origendmem guard and the 256-byte-boundary guard
## fatal (vm.c parity, verbatim messages); the engine resize error models the
## reference's realloc failure (return 1); growth zero-fills the grown range
## explicitly (vm.c 247-251 — grown bytes are zeroed here, never left to the
## engine's undocumented resize semantics). Returns 0 for success, 1 for the
## realloc-failure route (heap.c's out-of-space mapping).
func _resize_memory(newlen: int) -> int:
	if newlen == state.endmem:
		return 0
	if newlen < state.origendmem:
		_fatal("Cannot resize Glulx memory space smaller than it started.")
		return 1
	if newlen & 0xFF:
		_fatal("Can only resize Glulx memory space to a 256-byte boundary.")
		return 1
	var oldsize: int = state.mem.mem.size()
	if state.mem.mem.resize(newlen) != OK:
		return 1
	if newlen > oldsize:
		for lx in range(oldsize, newlen):
			state.mem.mem[lx] = 0
	state.endmem = newlen
	return 0


## heap_alloc (heap.c 85-223, verbatim in observable semantics): the
## merge-at-alloc walk over the address-ordered block list (a free block that
## fits is taken; a free block followed by another free block is merged in
## place — merge-advance, never step-past), then the extension loop
## (extension = max(endmem - heap_start when active, len, 256), rounded up to
## a multiple of 256; the internal resize; a fresh-heap note heap_start =
## oldendmem; the tail-block append when the last block is free, else a new
## free block at oldendmem), then the carve (exact fit marks used; a longer
## run splits, the remainder staying free). Returns the block's address, or
## 0 on the failure routes (the impossible-state guard and the resize-failure
## mapping). len <= 0 is the reference's fatal.
func heap_alloc(len: int) -> int:
	if len <= 0:
		_fatal("Heap allocation length must be positive.")
		return 0

	var found: int = -1
	var ix: int = 0
	while ix < blocks.size():
		var b: Dictionary = blocks[ix]
		if b.isfree and b.len >= len:
			found = ix
			break
		if not b.isfree:
			ix += 1
			continue
		if ix + 1 >= blocks.size() or not blocks[ix + 1].isfree:
			ix += 1
			continue
		# A free block followed by another free block: merge in place (heap.c
		# 114-128), advancing by merge rather than stepping past. The C updates
		# prev/next pointers; the address-ordered host-side array carries the
		# order, so the merged-away record just leaves the list.
		var nb: Dictionary = blocks[ix + 1]
		b.len = b.len + nb.len
		blocks.remove_at(ix + 1)
		continue

	var oldendmem: int = state.endmem
	if found == -1:
		# No free area is visible on the list: extend memory (heap.c 131-189).
		var extension: int = 0
		if heap_start:
			extension = state.endmem - heap_start
		if extension < len:
			extension = len
		if extension < 256:
			extension = 256
		# Rounded up to a multiple of 256 (heap.c 147); the resize argument is
		# the glui32-wrapped sum (vm.c's glui32 parameter).
		extension = state.mem.mask32(extension + 0xFF) & 0xFFFFFF00
		if _resize_memory(state.mem.mask32(oldendmem + extension)) != 0:
			return 0
		if heap_start == 0:
			heap_start = oldendmem
		var last: Dictionary = {} if blocks.is_empty() else blocks[blocks.size() - 1]
		if not last.is_empty() and last.isfree:
			# Append the new space to the last block (heap.c 157-161).
			last.len = last.len + extension
		else:
			# Append the new space as a new free block at oldendmem (167-186).
			blocks.append({"addr": oldendmem, "len": extension, "isfree": true})
		found = blocks.size() - 1

	# Something strange happened (heap.c 192-193).
	var blo: Dictionary = blocks[found]
	if blo.is_empty() or not blo.isfree or blo.len < len:
		return 0

	# We now have a free block of size len or longer: exact fit marks it used;
	# a longer run splits, the remainder staying free (heap.c 197-216).
	if blo.len == len:
		blo.isfree = false
	else:
		var remainder: Dictionary = {"addr": state.mem.mask32(blo.addr + len), "len": blo.len - len, "isfree": true}
		blo.len = len
		blo.isfree = false
		blocks.insert(found + 1, remainder)

	alloc_count = alloc_count + 1
	return blo.addr


## heap_free (heap.c 228-246, verbatim): the linear walk for the block at
## addr; not found or already free is the reference's fatal_error_i ("Attempt
## to free unallocated address from heap.", the addr carried in the message);
## isfree = TRUE, alloc_count--, and the heap deactivates (heap_clear) at
## count <= 0 — no adjacent merge at free time (the merge happens at the next
## heap_alloc).
func heap_free(addr: int) -> void:
	for b: Dictionary in blocks:
		if b.addr == addr:
			if not b.isfree:
				b.isfree = true
				alloc_count = alloc_count - 1
				if alloc_count <= 0:
					heap_clear()
				return
			break
	_fatal("Attempt to free unallocated address from heap. (addr %d)" % addr)


## heap_clear (heap.c 42-63, verbatim): the block list emptied, the deactivate
## revert (change_memsize(heap_start, TRUE) — a failure is the "Unable to
## revert memory size" fatal), heap_start 0, alloc_count 0.
func heap_clear() -> void:
	blocks.clear()
	if heap_start != 0:
		if _resize_memory(heap_start) != 0:
			_fatal("Unable to revert memory size when deactivating heap.")
	heap_start = 0
	alloc_count = 0


## heap_get_start (heap.c 72-77, verbatim): the start address, 0 when inactive.
func heap_get_start() -> int:
	return heap_start


## heap_get_summary (heap.c 267-300, verbatim in observable semantics):
## inactive heap -> an empty array (the reference's NULL-summary parity — its
## return-0-with-no-values route); active -> [heap_start, alloc_count,
## addr, len, ...] for every allocated block in address order, computed on
## demand; the pos != len internal invariant is the parity fatal. The
## glulx_malloc-failure -> return 1 route has no GDScript analogue and is not
## modeled. The VM serialization word array (M3's consumer).
func heap_get_summary() -> PackedInt32Array:
	if heap_start == 0:
		return PackedInt32Array()
	var arr := PackedInt32Array()
	arr.append(state.mem.mask32(heap_start))
	arr.append(state.mem.mask32(alloc_count))
	for b: Dictionary in blocks:
		if b.isfree:
			continue
		arr.append(state.mem.mask32(b.addr))
		arr.append(state.mem.mask32(b.len))
	if arr.size() != 2 + 2 * alloc_count:
		_fatal("Wrong number of active blocks in heap")
	return arr
