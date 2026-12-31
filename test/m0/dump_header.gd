extends SceneTree
## glulxe_gd#8 M0 dump/reject instrument (light tier; committed, on-demand — never a
## default run). Headless: parent scripts/godot.sh --headless --script res://addons/
## glulxe_gd/test/m0/dump_header.gd -- <sample.ulx>
## Prints the parsed header in glulxdump's format and asserts the SC-16 invariants
## (no execution during load) and SC-3's byte-exactness of the memory map.

const HEADER_SIZE := 36
const GLUL_MAGIC := 0x476C756C  # 'Glul'


class CountingShim extends GlkShim:
	## SC-16 canary: any GlkShim method invoked during load_story increments this.
	var calls := 0

	func select() -> Dictionary:
		calls += 1
		return {}


func _hex8(val: int) -> String:
	return "%08X" % (val & 0xFFFFFFFF)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: dump_header.gd -- <sample.ulx>")
		quit(2)
		return
	var bytes := _read_bytes(args[0])
	if bytes.is_empty():
		printerr("dump_header.gd: cannot read %s" % args[0])
		quit(2)
		return

	var vm: GlulxeVM = GlulxeVM.new()
	var shim := CountingShim.new()
	vm.glk = shim
	var pre_pc := vm.state.pc
	var pre_prevpc := vm.state.prevpc

	var ok: bool = vm.load_story(bytes)
	var mem: PackedByteArray = vm.state.mem.mem

	# SC-16: no execution during load — pc/prevpc unchanged, zero shim calls.
	var bad := 0
	if ok:
		if vm.state.pc != pre_pc or vm.state.prevpc != pre_prevpc:
			printerr("SC-16 FAIL: pc/prevpc changed during load (pc %d -> %d)" % [pre_pc, vm.state.pc])
			bad += 1
		if shim.calls != 0:
			printerr("SC-16 FAIL: %d GlkShim invocation(s) during load" % shim.calls)
			bad += 1
	else:
		printerr("FAIL: load_story returned false on the sample")
		quit(1)
		return

	# SC-3: byte-exact memory map — input bytes 0..EXTSTART, zeros EXTSTART..ENDMEM.
	if mem.size() != vm.state.endmem:
		printerr("SC-3 FAIL: memory map is %d bytes, ENDMEM is %d" % [mem.size(), vm.state.endmem])
		bad += 1
	elif mem.slice(0, vm.state.endgamefile) != bytes.slice(0, vm.state.endgamefile):
		printerr("SC-3 FAIL: memory[0..EXTSTART) differs from the input file")
		bad += 1
	else:
		for i in range(vm.state.endgamefile, vm.state.endmem):
			if mem[i] != 0:
				printerr("SC-3 FAIL: nonzero byte at %d in EXTSTART..ENDMEM fill" % i)
				bad += 1
				break

	# SC-2 leg 1: parsed-header dump in glulxdump's format (diffed externally).
	print("Version:   %s" % _hex8(vm.version))
	print("RAMSTART:  %s" % _hex8(vm.state.ramstart))
	print("ENDGAME:   %s" % _hex8(vm.state.endgamefile))
	print("ENDMEM:    %s" % _hex8(vm.state.endmem))
	print("STACKSIZE: %s" % _hex8(vm.state.stacksize))
	print("StartFunc: %s" % _hex8(vm.startfunc))
	print("StringTbl: %s" % _hex8(vm.decodingtbl))
	print("CheckSum:  %s" % _hex8(vm.checksum))

	if bad != 0:
		printerr("dump_header.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	quit(0)


func _read_bytes(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(f.get_length())
