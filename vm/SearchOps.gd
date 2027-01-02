## M1 search family (inform7-godot#26) — the three search opcodes plus
## search.c's machinery, one method surface:
##   linearsearch/binarysearch/linkedsearch — the exec.c dispatch surface the
##     router wrappers call (all three rows carry exactly one Store operand;
##     the router applies it)
##   linear_search/binary_search/linked_search — search.c's machinery, ported
##     verbatim (search.c 58-108 / 119-178 / 188-233; fetchkey 240-266)
## Composition shape (umbrella R-4): injected MachineState — the searches read
## VM memory through state.mem (the Mem1/Mem4 macros map to state.mem.read1/
## read4). No GlulxeVM back-reference (the HeapOps/GestaltOps family
## precedent). Family fatals surface through the fatal signal (the
## ArithmeticOps/StoreTarget precedent; the router's shared fatal surface
## applies the VM-level stop).
## Scaffold (item 1): superseded — the bodies land with items 2-3.
extends RefCounted

const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")

## search.c's serop_* option flags (lines 9-11).
const SEROP_KEYINDIRECT := 0x01
const SEROP_ZEROTERMINATES := 0x02
const SEROP_RETURNINDEX := 0x04

signal fatal(message: String)

var state: MachineState = null


func _init(p_state: MachineState) -> void:
	state = p_state


func _fatal(message: String) -> void:
	fatal.emit(message)


## search.c fetchkey (lines 240-266): the key render — when it returns the key
## sits in keybuf (keysize <= 4) or in memory (keysize > 4, read in the
## compare arms). KeyIndirect: the key is an address and keybuf copies the
## keysize bytes from memory; with the bit unset (or keysize > 4, where
## keybuf stays untouched) the key renders direct — the 1/2/4 switch, the
## default case the reference fatal ("Direct search key must hold one, two,
## or four bytes."). Port shape: GDScript has no noreturn, so the reference's
## default-fatal case surfaces the family fatal and returns false — the
## callee returns the mode-miss value and does not continue the scan (the
## reference process dies at the fatal, so its post-fatal return is
## unobservable).
func _fetchkey(keybuf: Array, key: int, keysize: int, options: int) -> bool:
	if options & SEROP_KEYINDIRECT:
		if keysize <= 4:
			for ix in keysize:
				keybuf[ix] = state.mem.read1(key + ix)
	else:
		match keysize:
			4:
				keybuf[0] = (key >> 24) & 0xFF
				keybuf[1] = (key >> 16) & 0xFF
				keybuf[2] = (key >> 8) & 0xFF
				keybuf[3] = key & 0xFF
			2:
				keybuf[0] = (key >> 8) & 0xFF
				keybuf[1] = key & 0xFF
			1:
				keybuf[0] = key & 0xFF
			_:
				_fatal("Direct search key must hold one, two, or four bytes.")
				return false
	return true


## search.c linear_search (lines 58-108), verbatim: the byte-compare at
## keyoffset (against the rendered key when keysize <= 4, against
## Mem1(key+ix) otherwise), the ReturnIndex return-mode, the
## ZeroKeyTerminates break with key-match precedence, and the miss returns
## (address mode 0, index mode -1). numstructs may be 0xFFFFFFFF (no upper
## limit); the scan then ends on a match or a zero key.
func linear_search(key: int, keysize: int, start: int, structsize: int,
		numstructs: int, keyoffset: int, options: int) -> int:
	var retindex := (options & SEROP_RETURNINDEX) != 0
	var zeroterm := (options & SEROP_ZEROTERMINATES) != 0
	var keybuf: Array = [0, 0, 0, 0]
	if not _fetchkey(keybuf, key, keysize, options):
		return -1 if retindex else 0
	var count := 0
	var addr := start
	while count < numstructs:
		var is_match := true
		if keysize <= 4:
			for ix in keysize:
				if state.mem.read1(addr + keyoffset + ix) != keybuf[ix]:
					is_match = false
					break
		else:
			for ix in keysize:
				if state.mem.read1(addr + keyoffset + ix) \
						!= state.mem.read1(key + ix):
					is_match = false
					break
		if is_match:
			if retindex:
				return count
			return addr
		if zeroterm:
			is_match = true
			for ix in keysize:
				if state.mem.read1(addr + keyoffset + ix) != 0:
					is_match = false
					break
			if is_match:
				break
		count += 1
		addr += structsize
	if retindex:
		return -1
	return 0


## search.c binary_search (lines 119-178), verbatim: the precondition is a
## forward-ordered, duplicate-free array and numstructs the exact length
## (numstructs cannot be 0xFFFFFFFF) — the port adds no guard the reference
## lacks and numstructs of 0xFFFFFFFF walks the plain algorithm.
func binary_search(key: int, keysize: int, start: int, structsize: int,
		numstructs: int, keyoffset: int, options: int) -> int:
	var retindex := (options & SEROP_RETURNINDEX) != 0
	var keybuf: Array = [0, 0, 0, 0]
	if not _fetchkey(keybuf, key, keysize, options):
		return -1 if retindex else 0
	var bot := 0
	var top := numstructs
	while bot < top:
		var cmp := 0
		var val := (top + bot) / 2
		var addr := start + val * structsize
		if keysize <= 4:
			for ix in keysize:
				var byte: int = state.mem.read1(addr + keyoffset + ix)
				var byte2: int = keybuf[ix]
				if byte < byte2:
					cmp = -1
				elif byte > byte2:
					cmp = 1
				if cmp != 0:
					break
		else:
			for ix in keysize:
				var byte: int = state.mem.read1(addr + keyoffset + ix)
				var byte2: int = state.mem.read1(key + ix)
				if byte < byte2:
					cmp = -1
				elif byte > byte2:
					cmp = 1
				if cmp != 0:
					break
		if cmp == 0:
			if retindex:
				return val
			return addr
		if cmp < 0:
			bot = val + 1
		else:
			top = val
	if retindex:
		return -1
	return 0


## search.c linked_search (lines 188-233), verbatim: the walk from start over
## the 4-byte link field at nextoffset (0 ends the list), the same key
## compare and ZeroKeyTerminates break, always returning the struct address
## (miss 0; ReturnIndex is inert — linked never reads the bit).
func linked_search(key: int, keysize: int, start: int, keyoffset: int,
		nextoffset: int, options: int) -> int:
	var zeroterm := (options & SEROP_ZEROTERMINATES) != 0
	var keybuf: Array = [0, 0, 0, 0]
	if not _fetchkey(keybuf, key, keysize, options):
		return 0
	while start != 0:
		var is_match := true
		if keysize <= 4:
			for ix in keysize:
				if state.mem.read1(start + keyoffset + ix) != keybuf[ix]:
					is_match = false
					break
		else:
			for ix in keysize:
				if state.mem.read1(start + keyoffset + ix) \
						!= state.mem.read1(key + ix):
					is_match = false
					break
		if is_match:
			return start
		if zeroterm:
			is_match = true
			for ix in keysize:
				if state.mem.read1(start + keyoffset + ix) != 0:
					is_match = false
					break
			if is_match:
				break
		start = state.mem.read4(start + nextoffset)
	return 0


## op_linearsearch (0x150): 7 Loads + a router-applied Store, returned.
func linearsearch(key: int, keysize: int, start: int, structsize: int,
		numstructs: int, keyoffset: int, options: int) -> int:
	return linear_search(key, keysize, start, structsize, numstructs,
			keyoffset, options)


## op_binarysearch (0x151): 7 Loads + a router-applied Store, returned.
func binarysearch(key: int, keysize: int, start: int, structsize: int,
		numstructs: int, keyoffset: int, options: int) -> int:
	return binary_search(key, keysize, start, structsize, numstructs,
			keyoffset, options)


## op_linkedsearch (0x152): 6 Loads + a router-applied Store, returned.
func linkedsearch(key: int, keysize: int, start: int, keyoffset: int,
		nextoffset: int, options: int) -> int:
	return linked_search(key, keysize, start, keyoffset, nextoffset, options)
