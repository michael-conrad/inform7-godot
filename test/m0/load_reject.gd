extends SceneTree
## glulxe_gd#8 M0 reject/accept instrument (light tier; committed, on-demand — never
## a default run). Headless: parent scripts/godot.sh --headless --script res://addons/
## glulxe_gd/test/m0/load_reject.gd -- <sample.ulx>
## Builds mutated/crafted copies, asserts each rejection (or acceptance) plus the
## unchanged-VM-state contract of R-3/R-4.

const HEADER_SIZE := 36
const GLUL_MAGIC := 0x476C756C  # 'Glul'

var fails := 0


func _checksum(b: PackedByteArray) -> int:
	var sum := 0
	var n := b.size() - b.size() % 4
	for a in range(0, n, 4):
		if a != 32:  # checksum field participates as zero (Spec §1.4)
			sum = (sum + (b[a] << 24 | b[a + 1] << 16 | b[a + 2] << 8 | b[a + 3])) & 0xFFFFFFFF
	return sum


func _read_bytes(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


## A valid-format Glulx file: header + payload, checksum consistent.
func _build(opts: Dictionary = {}) -> PackedByteArray:
	var len_ := opts.get("len", 512)
	var b := PackedByteArray()
	b.resize(len_)
	var payload := PackedByteArray([0xE1, 0x00, 0x00, 0x5A, 0x00, 0x01])  # arbitrary filler
	for i in range(len_):
		b[i] = payload[i % payload.size()]
	b[0] = 0x47; b[1] = 0x6C; b[2] = 0x75; b[3] = 0x6C  # 'Glul'
	_set_word(b, 4, opts.get("version", 0x00030102))
	_set_word(b, 8, opts.get("ramstart", 0x100))
	_set_word(b, 12, opts.get("extstart", len_))
	_set_word(b, 16, opts.get("endmem", opts.get("extstart", len_)))
	_set_word(b, 20, opts.get("stacksize", 0x10000))
	_set_word(b, 24, opts.get("startfunc", 0x40))
	_set_word(b, 28, opts.get("decodingtbl", 0))
	_set_word(b, 32, 0)
	_set_word(b, 32, _checksum(b))
	return b


func _set_word(b: PackedByteArray, addr: int, val: int) -> void:
	for k in range(4):
		b[addr + k] = (val >> (24 - 8 * k)) & 0xFF


func _state_of(vm: GlulxeVM) -> Array:
	return [vm.state.pc, vm.state.prevpc, vm.state.stackptr, vm.state.mem.mem.size()]


func _run_case(name: String, bytes: PackedByteArray, expect_load: bool, extra := Callable()) -> void:
	var vm: GlulxeVM = GlulxeVM.new()
	var pre := _state_of(vm)
	var ok: bool = vm.load_story(bytes)
	var post := _state_of(vm)
	var fail := false
	if ok != expect_load:
		printerr("  %s: expected load=%s, got %s" % [name, str(expect_load), str(ok)])
		fail = true
	if not expect_load and pre != post:
		printerr("  %s: state changed on rejection %s -> %s" % [name, str(pre), str(post)])
		fail = true
	if expect_load and vm.state.mem.mem.size() == 0:
		printerr("  %s: accepted load placed no image" % name)
		fail = true
	if expect_load and extra.is_valid():
		var why: String = extra.call(vm)
		if why != "":
			printerr("  %s: %s" % [name, why])
			fail = true
	if fail:
		fails += 1
	print("CASE %s: %s" % [name, "FAIL" if fail else "OK"])


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: load_reject.gd -- <sample.ulx>")
		quit(2)
		return
	var sample := _read_bytes(args[0])

	# item 4: magic / version window (SC-4)
	var magic_mut := _build()
	_set_word(magic_mut, 0, 0x47494C53)  # 'SILG' — not 'Glul'
	_set_word(magic_mut, 32, _checksum(magic_mut))
	_run_case("magic_mut", magic_mut, false)
	var ver_low := _build({"version": 0x0001FFFF})
	_set_word(ver_low, 32, _checksum(ver_low))
	_run_case("ver_low", ver_low, false)
	var ver_high := _build({"version": 0x00030200})
	_set_word(ver_high, 32, _checksum(ver_high))
	_run_case("ver_high", ver_high, false)

	# item 5: corrupted image, stale stored checksum (SC-5)
	var flip := sample.duplicate()
	flip[100] = flip[100] ^ 0xFF
	_run_case("flip", flip, false)

	# item 6: file-length guards (SC-6/SC-7/SC-8)
	_run_case("short_256", _build({"len": 100, "extstart": 100}), false)
	_run_case("nonmult", _build({"len": 600, "extstart": 600}), false)
	# the extstart mismatch is the only fireable guard: fields consistent, checksum recomputed
	_run_case("bad_extstart", _build({"len": 512, "extstart": 768}), false)

	# item 7: setup_vm fatal header guards (SC-9..SC-12)
	_run_case("low_ramstart", _build({"ramstart": 0x80}), false)
	_run_case("ext_below_ram", _build({"ramstart": 0x800, "extstart": 0x400, "endmem": 0x400, "len": 0x400}), false)
	_run_case("endmem_below_ext", _build({"extstart": 0x600, "endmem": 0x400, "len": 0x600}), false)
	_run_case("low_stack", _build({"stacksize": 0x80}), false)

	# item 8: short input, no out-of-bounds read, no partial state (SC-13)
	_run_case("trunc_35", sample.slice(0, 35), false)
	_run_case("empty", PackedByteArray(), false)

	# item 9: zero decoding table is a valid §1.4 value (SC-14)
	_run_case("decodtbl_zero", _build({"decodingtbl": 0}), true,
		func(vm: GlulxeVM) -> String:
			return "" if vm.decodingtbl == 0 else "decodingtbl member is %d, expected 0" % vm.decodingtbl)

	# item 10: misaligned ENDMEM must be accepted — no port-only rejection (SC-15)
	_run_case("endmem_misaligned", _build({"len": 512, "extstart": 512, "endmem": 512 + 0x40}), true)

	if fails != 0:
		printerr("load_reject.gd: %d case(s) FAILED" % fails)
		quit(1)
		return
	quit(0)
