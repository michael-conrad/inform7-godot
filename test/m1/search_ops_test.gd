# SearchOps harness — inform7-godot#26 (M1 search family: op_linearsearch
# 0x150 / op_binarysearch 0x151 / op_linkedsearch 0x152 + search.c's
# linear_search/binary_search/linked_search machinery and the serop_*
# option flags).
# Tier: pr-validation — per-spec tag: pr-validation-ig26 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/search_ops_test.gd
# Reference oracle: test/ref_oracle/search_oracle.c — a small C fixture that
# drives the vendored glulxe search.o (the real reference code) over fabricated
# in-memory struct arrays and prints one line per case; this harness executes
# the compiled oracle (OS.execute) and asserts the port's returns against its
# printed references — the reference is executed, never re-derived. Compile
# (cycle time, from the parent root):
#   cc -O2 -I .tools/ref-terp/src/glulxe -I .tools/ref-terp/src/cheapglk \
#      -o dev/addons/glulxe_gd/test/builds/search_oracle \
#      dev/addons/glulxe_gd/test/ref_oracle/search_oracle.c \
#      .tools/ref-terp/src/glulxe/search.o
# Behavior asserted (SC-1, item 1): vm/SearchOps.gd exists as a RefCounted with
# the 6 named methods (the 3 opcode methods + the 3 machinery functions), the
# fatal signal, and the injected state; the composition root constructs the
# family and connects its fatal to the shared surface (the per-row
# registration contract rides items 2-3).
# Behavior asserted (SC-2/SC-3/SC-4, items 2-3): the oracle-compared case
# sweeps (matches, misses, return modes, flags, the unsorted-binary absence
# drive) and the decoded-route smokes — sections joined per item.
# Reference ground: .tools/ref-terp/src/glulxe/search.c (flags 9-11, linear
# 58-108, binary 119-178, linked 188-233, fetchkey 240-266), operand.c
# 216-221 — never edited to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const SearchOps := preload("res://addons/glulxe_gd/vm/SearchOps.gd")
const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")

const ORACLE_BIN := "res://addons/glulxe_gd/test/builds/search_oracle"
const ORACLE_COMPILE := "cc -O2 -I .tools/ref-terp/src/glulxe -I .tools/ref-terp/src/cheapglk -o dev/addons/glulxe_gd/test/builds/search_oracle dev/addons/glulxe_gd/test/ref_oracle/search_oracle.c .tools/ref-terp/src/glulxe/search.o"

## The 6 methods R-1 names: the 3 opcode methods + the 3 machinery functions
## (search.c's linear_search/binary_search/linked_search).
const METHODS := ["linearsearch", "binarysearch", "linkedsearch",
		"linear_search", "binary_search", "linked_search"]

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


## Runs the compiled reference oracle and parses its case lines into
## {cases: {name: glui32 value}, fatals: {name: message}}. An oracle-less run
## is never vacuous: the missing binary is a named assertion carrying the
## compile command, and the sweep refuses to pass.
func _run_oracle() -> Dictionary:
	if not FileAccess.file_exists(ORACLE_BIN):
		_check("reference oracle compiled (compile: %s)" % ORACLE_COMPILE, false)
		return {}
	var out: Array = []
	var code: int = OS.execute(ProjectSettings.globalize_path(ORACLE_BIN),
			PackedStringArray(), out, false)
	_check("reference oracle exits 0", code == 0)
	var result: Dictionary = {"cases": {}, "fatals": {}}
	for text: String in out:
		for line: String in text.split("\n"):
			line = line.strip_edges()
			if line.begins_with("CASE "):
				var parts: PackedStringArray = line.split(" ")
				if parts.size() == 3 and parts[1] != "":
					result.cases[parts[1]] = parts[2].to_int()
			elif line.begins_with("FATAL "):
				var fparts: PackedStringArray = line.split(" ", false)
				if fparts.size() >= 3:
					result.fatals[fparts[1]] = " ".join(fparts.slice(2))
	return result


func _initialize() -> void:
	# --- Structural fact check (SC-1): RefCounted carrying exactly the 6 named
	# methods + the fatal signal + the injected MachineState.
	var ops = SearchOps.new(MachineState.new())
	_check("SearchOps is a RefCounted", ops is RefCounted)
	_check("SearchOps carries the fatal signal", ops.has_signal("fatal"))
	for method: String in METHODS:
		_check("method present: %s" % method, ops.has_method(method))
	_check("SearchOps holds the injected MachineState", ops.state != null)

	# --- Composition wiring (SC-1): the composition root constructs the family
	# (the M1-family construction order; search reads state only) and connects
	# its fatal to the shared surface. (Item 1's row-absence assertion
	# discharged its RED evidence: the rows land with item 2, whose section
	# carries the per-row registration contract.)
	var vm := _fab_vm()
	_check("GlulxeVM constructs search_ops", vm.search_ops != null)

	# --- The delivered families are untouched by the wiring (the guard): the
	# harness's delivered-families sweep plus the changed GlulxeVM surface's
	# existing suite (router_test.gd, pr-validation-ig18) at PR-check time.
	_check("0x10 registered (delivered family row)", vm.families.has(0x10))
	_check("0x110 registered (delivered family row)", vm.families.has(0x110))
	_check("delivered arith parity: add(2, 2) == 4", vm.arith.add(2, 2) == 4)
	var roll: int = vm.rng.next_u32() % 8
	_check("delivered rng parity: random in [0, 8)", roll < 8)

	match_vm_against_oracle(vm)

	if bad != 0:
		printerr("search_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("SearchOpsTest: all assertions passed")
	quit(0)


## Items 2-3 extend the harness with their sections here: the SC-2
## oracle-compared sweep + the decoded-route smokes (item 2) and the SC-3
## flag sweep + the SC-4 unsorted-binary absence drive (item 3).
func match_vm_against_oracle(vm: GlulxeVM) -> void:
	run_oracle_smoke()
	sc2_sweep(_fab_search_vm())
	sc3_flag_sweep(_fab_search_vm())
	sc4_absence_drive(_fab_search_vm())


## The SC-3 flag sweep (item 3): the oracle's KeyIndirect cases (the key read
## from memory; keysize 1/2 via the keybuf copy, keysize 5 through the
## Mem1(key+ix) compare arm) plus the ReturnIndex-inert-on-linked row, all
## compared against the oracle; the direct-key keysize-3 fatal is asserted
## through the decoded 0x150 route (verbatim message, no store applied).
## [name, kind, key, keysize, a, b, c, keyoffset, options] as in SC-2.
const SC3_CASES := [
	["lin_ind_match", "lin", 0xA00, 4, 0x100, 8, 5, 0, 1],
	["lin_ind_miss", "lin", 0xA40, 4, 0x100, 8, 5, 0, 1],
	["lin_ind_idx", "lin", 0xA00, 4, 0x100, 8, 5, 0, 5],
	["lin_ind_keys2_match", "lin", 0x980, 2, 0x100, 8, 5, 0, 1],
	["bin_ind_match", "bin", 0x940, 4, 0x200, 8, 6, 0, 1],
	["lin_ind_keys5_match", "lin", 0xB00, 5, 0xC00, 16, 2, 4, 1],
	["lin_ind_keys5_miss", "lin", 0xB10, 5, 0xC00, 16, 2, 4, 1],
]


func sc3_flag_sweep(vm: GlulxeVM) -> void:
	var oracle: Dictionary = _run_oracle()
	if oracle.is_empty():
		return
	var vm_ops = vm.search_ops
	for case_row: Array in SC3_CASES:
		var name: String = case_row[0]
		if not oracle.cases.has(name):
			_check("oracle case present: %s" % name, false)
			continue
		var expected: int = oracle.cases[name]
		var kind: String = case_row[1]
		var args: Array = case_row.slice(2)
		var got: int
		if kind == "link":
			got = vm_ops.linked_search(args[0], args[1], args[2],
					args[3], args[4], args[5])
		else:
			got = vm_ops.call(SC2_ROUTE[kind], args[0], args[1],
					args[2], args[3], args[4], args[5], args[6])
		_check("port == oracle: %s (port %d, reference %d)"
				% [name, got, expected],
				vm.state.mem.mask32(got) == expected)
	# ReturnIndex is inert on linked: with the bit set, linked still returns
	# the struct address (the oracle's link_idx_inert reference).
	var inert: int = vm.search_ops.linked_search(0x00000601, 4, 0x300, 0, 4, 4)
	_check("ReturnIndex inert on linked (address return with the bit set)",
			inert == oracle.cases.get("link_idx_inert", -2))
	# The direct-key keysize-3 reference fatal through the decoded 0x150
	# route: the message is verbatim, no store is applied, and the VM stops.
	var dv := _fab_search_vm()
	_store_bytes(dv, [0x81, 0x50, 0x33, 0x33, 0x33, 0x83,
			0x00, 0x00, 0x02, 0xAA,
			0x00, 0x00, 0x00, 0x03,  # keysize 3 — direct, illegal
			0x00, 0x00, 0x01, 0x00,
			0x00, 0x00, 0x00, 0x08,
			0x00, 0x00, 0x00, 0x05,
			0x00, 0x00, 0x00, 0x00,
			0x00, 0x00, 0x00, 0x00])
	var expected_msg: String = oracle.fatals.get("fatal_direct_keys3", "")
	_check("decoded 0x150 keysize-3: the reference fatal surfaced, no store",
			dv.state.stackptr == 0 and dv.stopped and expected_msg != ""
					and fatals.any(func(msg: String) -> bool:
						return msg == expected_msg))


## The SC-4 absence drive (item 3): binarysearch on the fabricated UNSORTED
## array — the port must run the plain algorithm (no added guard, no added
## fatal) and return exactly what the reference's plain walk returns for the
## identical input.
func sc4_absence_drive(vm: GlulxeVM) -> void:
	var oracle: Dictionary = _run_oracle()
	if oracle.is_empty():
		return
	fatals.clear()
	var got: int = vm.search_ops.binary_search(0x00000030, 4, 0x900, 8, 6, 0, 0)
	_check("SC-4 unsorted: no custom fatal/guard fires", fatals.is_empty())
	_check("SC-4 unsorted: return equals the reference's plain-walk result",
			vm.state.mem.mask32(got)
					== oracle.cases.get("bin_unsorted_plain", -2))


## The fabricated memory image — the same struct arrays the oracle fixture
## lays (identical input, compared outputs). Layout mirrors
## test/ref_oracle/search_oracle.c: lin @0x100, bin @0x200, linked list
## @0x300..0x607, the unsorted SC-4 array @0x900, the indirect-key regions,
## and the keysize-5 struct region @0xC00.
func lay_case_arrays(mem) -> void:
	var put4 := func(addr: int, v: int) -> void:
		mem.mem[addr] = (v >> 24) & 0xFF
		mem.mem[addr + 1] = (v >> 16) & 0xFF
		mem.mem[addr + 2] = (v >> 8) & 0xFF
		mem.mem[addr + 3] = v & 0xFF
	# --- lin: 5 structs, structsize 8, key 4 at keyoffset 0 (s2 zero-key).
	put4.call(0x100, 0x00000001)
	put4.call(0x108, 0x00000100)
	put4.call(0x110, 0x00000000)
	put4.call(0x118, 0x0002AA00)
	put4.call(0x120, 0x7FFFFFFF)
	# --- bin: 6 sorted distinct keys.
	put4.call(0x200, 0x00000010)
	put4.call(0x208, 0x00000020)
	put4.call(0x210, 0x00000040)
	put4.call(0x218, 0x00000080)
	put4.call(0x220, 0x00000100)
	put4.call(0x228, 0x00000200)
	# --- linked list (key 4, next 4): zero-key node mid-list at 0x500.
	put4.call(0x300, 0x00000500)
	put4.call(0x304, 0x00000400)
	put4.call(0x400, 0x00000600)
	put4.call(0x404, 0x00000500)
	put4.call(0x500, 0x00000000)
	put4.call(0x504, 0x00000600)
	put4.call(0x600, 0x00000601)
	put4.call(0x604, 0x00000000)
	# --- the unsorted SC-4 array: 6 structs, key 0x30 present.
	put4.call(0x900, 0x00000100)
	put4.call(0x908, 0x00000010)
	put4.call(0x910, 0x00000800)
	put4.call(0x918, 0x00000030)
	put4.call(0x920, 0x00000000)
	put4.call(0x928, 0x00000020)
	# --- the indirect-key regions.
	for region: Array in [[0xA00, [0x00, 0x02, 0xAA, 0x00]],
			[0xA40, [0x11, 0x22, 0x33, 0x44]],
			[0x940, [0x00, 0x00, 0x00, 0x40]],
			[0xB00, [0xDE, 0xAD, 0xBE, 0xEF, 0x00]],
			[0xB10, [0xDE, 0xAD, 0x00, 0x00, 0x00]],
			[0x980, [0x00, 0x02]]]:
		for ix: int in region[1].size():
			mem.mem[region[0] + ix] = region[1][ix]
	# --- the keysize-5 struct region: 2 structs, structsize 16, key 5 at
	# keyoffset 4 (both carry the same payload; the linear walk matches the
	# first).
	for base: int in [0xC00, 0xC10]:
		for ix: int in 5:
			mem.mem[base + 4 + ix] = [0xDE, 0xAD, 0xBE, 0xEF, 0x00][ix]


## A search VM sized for the case image.
func _fab_search_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(0x1000)
	vm.state.endmem = 0x1000
	vm.state.origendmem = 0x1000
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	vm.state.pc = 0x40
	lay_case_arrays(vm.state.mem)
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


## The SC-2 case set (item 2): the oracle's direct-key cases through the
## machinery — matches, misses, both return modes, keysize 1/2/4 renders,
## and the ZeroKeyTerminates semantics — compared against the oracle's
## printed values (mask32 both sides; the index-mode miss the oracle prints
## as 4294967295 and the port returns as -1).
## [fn-kind, key, keysize, a, b, c, keyoffset, options] — lin/bin carry
## (start, structsize, numstructs); link carries (start, keyoffset,
## nextoffset).
const SC2_CASES := [
	["lin_direct_match_noidx", "lin", 0x0002AA00, 4, 0x100, 8, 5, 0, 0],
	["lin_direct_miss_noidx", "lin", 0x00A00000, 4, 0x100, 8, 5, 0, 0],
	["lin_direct_match_idx", "lin", 0x00000100, 4, 0x100, 8, 5, 0, 4],
	["lin_direct_miss_idx", "lin", 0x00A00000, 4, 0x100, 8, 5, 0, 4],
	["lin_zkt_terminates", "lin", 0x00A00000, 4, 0x100, 8, 5, 0, 2],
	["lin_zkt_precedence", "lin", 0x00000000, 4, 0x100, 8, 5, 0, 2],
	["lin_zkt_unbounded", "lin", 0x00A00000, 4, 0x100, 8, 0xFFFFFFFF, 0, 2],
	["lin_keys2_match", "lin", 0x00000002, 2, 0x100, 8, 5, 0, 0],
	["lin_keys1_match", "lin", 0x00000001, 1, 0x100, 8, 5, 3, 0],
	["bin_match_noidx", "bin", 0x00000040, 4, 0x200, 8, 6, 0, 0],
	["bin_match_idx", "bin", 0x00000100, 4, 0x200, 8, 6, 0, 4],
	["bin_miss_noidx", "bin", 0x00000050, 4, 0x200, 8, 6, 0, 0],
	["bin_miss_idx", "bin", 0x00000050, 4, 0x200, 8, 6, 0, 4],
	["bin_keys2_match", "bin", 0x00000000, 2, 0x200, 8, 6, 0, 0],
	["link_match_noidx", "link", 0x00000601, 4, 0x300, 0, 4, 0],
	["link_miss_noidx", "link", 0x00000700, 4, 0x300, 0, 4, 0],
	["link_zkt_terminates", "link", 0x00000700, 4, 0x300, 0, 4, 2],
	["link_zkt_precedence", "link", 0x00000000, 4, 0x300, 0, 4, 2],
]


const SC2_ROUTE := {
	"lin": "linear_search",
	"bin": "binary_search",
	"link": "linked_search",
}


func sc2_sweep(vm: GlulxeVM) -> void:
	var oracle: Dictionary = _run_oracle()
	if oracle.is_empty():
		return
	# --- The 0x150/0x151/0x152 registration contract (value rows, never
	# store-class; all three carry exactly one Store form).
	_check("0x150 registered in the value-row registry", vm.families.has(0x150))
	_check("0x151 registered in the value-row registry", vm.families.has(0x151))
	_check("0x152 registered in the value-row registry", vm.families.has(0x152))
	for row: int in [0x150, 0x151, 0x152]:
		_check("0x%X is not a store-class row" % row, not vm.store_families.has(row))

	var vm_ops = vm.search_ops
	for case_row: Array in SC2_CASES:
		var name: String = case_row[0]
		if not oracle.cases.has(name):
			_check("oracle case present: %s" % name, false)
			continue
		var expected: int = oracle.cases[name]
		var kind: String = case_row[1]
		var args: Array = case_row.slice(2)
		var got: int
		if kind == "link":
			got = vm_ops.linked_search(args[0], args[1], args[2],
					args[3], args[4], args[5])
		else:
			got = vm_ops.call(SC2_ROUTE[kind], args[0], args[1],
					args[2], args[3], args[4], args[5], args[6])
		_check("port == oracle: %s (port %d, reference %d)"
				% [name, got, expected],
				vm.state.mem.mask32(got) == expected
						and not fatals.any(func(msg: String) -> bool:
							return msg.contains("pending")))
	# The miss-return contract read off the case set: address-mode miss 0,
	# index-mode miss -1/0xFFFFFFFF, linked miss always 0.
	_check("address-mode miss returns 0",
			vm.search_ops.linear_search(0x70000000, 4, 0x100, 8, 5, 0, 0) == 0)
	_check("index-mode miss returns -1 (masked: 0xFFFFFFFF)",
			vm.state.mem.mask32(vm.search_ops.linear_search(0x70000000, 4,
					0x100, 8, 5, 0, 4)) == 0xFFFFFFFF)
	_check("linked miss returns 0",
			vm.search_ops.linked_search(0x70000000, 4, 0x300, 0, 4, 0) == 0)

	sc2_route_smokes(vm)


## The SC-2 decoded-route smokes: one known-key case per opcode through
## _execute_instruction — the router fetches the 7/7/6 Loads, dispatches the
## family, and applies the Store operand (push-on-stack).
func sc2_route_smokes(vm: GlulxeVM) -> void:
	# op_linearsearch 0x150 (two-byte opcode [0x81, 0x50]), 7 const loads +
	# push store: mode bytes 0x33 0x33 0x33 0x83, then the 28 operand bytes.
	_store_bytes(vm, [0x81, 0x50, 0x33, 0x33, 0x33, 0x83,
			0x00, 0x02, 0xAA, 0x00,  # key 0x0002AA00
			0x00, 0x00, 0x00, 0x04,  # keysize 4
			0x00, 0x00, 0x01, 0x00,  # start 0x100
			0x00, 0x00, 0x00, 0x08,  # structsize 8
			0x00, 0x00, 0x00, 0x05,  # numstructs 5
			0x00, 0x00, 0x00, 0x00,  # keyoffset 0
			0x00, 0x00, 0x00, 0x00])  # options 0
	_check("decoded 0x150: no fatal (the row dispatches, the Store applies)",
			fatals.is_empty())
	_check("decoded 0x150: the match address stored on the stack",
			vm.state.stackptr == 4 and _stk_word_at(vm, 0) == 0x118)

	# op_binarysearch 0x151: key 0x40 in the sorted array.
	_store_bytes(vm, [0x81, 0x51, 0x33, 0x33, 0x33, 0x83,
			0x00, 0x00, 0x00, 0x40,
			0x00, 0x00, 0x00, 0x04,
			0x00, 0x00, 0x02, 0x00,
			0x00, 0x00, 0x00, 0x08,
			0x00, 0x00, 0x00, 0x06,
			0x00, 0x00, 0x00, 0x00,
			0x00, 0x00, 0x00, 0x00])
	_check("decoded 0x151: no fatal", fatals.is_empty())
	_check("decoded 0x151: the match address stored on the stack",
			vm.state.stackptr == 4 and _stk_word_at(vm, 0) == 0x210)

	# op_linkedsearch 0x152: 6 loads (key, keysize, start, keyoffset,
	# nextoffset, options) + push store: mode bytes 0x33 0x33 0x33 0x08.
	_store_bytes(vm, [0x81, 0x52, 0x33, 0x33, 0x33, 0x08,
			0x00, 0x00, 0x06, 0x01,
			0x00, 0x00, 0x00, 0x04,
			0x00, 0x00, 0x03, 0x00,
			0x00, 0x00, 0x00, 0x00,  # keyoffset 0
			0x00, 0x00, 0x00, 0x04,  # nextoffset 4
			0x00, 0x00, 0x00, 0x00])  # options 0
	_check("decoded 0x152: no fatal", fatals.is_empty())
	_check("decoded 0x152: the match address stored on the stack",
			vm.state.stackptr == 4 and _stk_word_at(vm, 0) == 0x600)


## Writes an instruction stream at 0x40 and dispatches it.
func _store_bytes(vm: GlulxeVM, bytes: Array) -> void:
	for i in range(bytes.size()):
		vm.state.mem.mem[0x40 + i] = bytes[i]
	vm.state.pc = 0x40
	vm.state.stackptr = 0
	fatals.clear()
	vm._execute_instruction()


## Item 1's oracle smoke: the compiled fixture executes and prints its own
## case-line set (the oracle side is stub-independent).
func run_oracle_smoke() -> void:
	var oracle: Dictionary = _run_oracle()
	if oracle.is_empty():
		return
	_check("oracle emitted its case set", oracle.cases.size() >= 16)
	_check("oracle emitted the reference fatal line",
			oracle.fatals.get("fatal_direct_keys3", "")
					== "Direct search key must hold one, two, or four bytes.")


## The SC-1 set is exactly the 6 spec-named methods — the has_method sweep
## above asserts each; no extra public handler is named by the contract and
## none is asserted beyond the sweep.

