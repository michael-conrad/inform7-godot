class_name GlulxeVM
extends RefCounted
## Pure-GDScript port of glulxe (the Glulx executor that runs Inform 7 story files).
## Upstream: https://github.com/erkyrath/glulxe (MIT). THIS IS THE PORT TARGET, file map:
##   main.c 212   -> _init/_load story file
##   vm.c 418     -> setup/restart/_change_memsize
##   exec.c 1373  -> _execute_loop(): while running: opcode dispatch (match)
##   operand.c 693-> _parse_operands/_store_operand (4 dest modes)
##   funcs.c 312  -> call frames / call stubs
##   heap.c 481   -> VM-internal allocator (block chain lives IN VM memory)
##   string.c 893 -> _decode_string / string printing (compressed table forms)
##   serial.c 1399-> save/restore/undo (RNG detstate via GlulxRNG)
##   search.c 266 -> linear/binary/linked search opcodes
##   gestalt.c 97 -> feature queries
##   glkop.c 1526 -> dispatch surface lives HERE as GlkShim calls (see glk/GlkShim.gd)
##   osdepend.c (RNG part) -> vm/GlulxRNG.gd: glulx_setrandom/glulx_random, xoshiro128** engine + detstate
##   accel.c/float.c/debugger.c/profile.c/platform glue (osdepend.c minus RNG) -> skipped or deferred (see docs/spec/glulxe-port-notes.md)
##
## State (glulxe.h globals) -> members: pc, prevpc, stackptr, frameptr, valstackbase,
## localsbase, endmem, ramstart, endgamefile, stacksize, stringtable, protectstart/end.

signal quit()

const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")

var mem: GlulxMemory = GlulxMemory.new()
var glk: GlkShim

# VM-visible machine state (byte addresses, all 32-bit masked)
var pc: int = 0
var prevpc: int = 0
var stackptr: int = 0
var frameptr: int = 0
var valstackbase: int = 0
var localsbase: int = 0
var endmem: int = 0
var stacksize: int = 0

# M0 header state (Glulx Spec 3.1.3 §1.4 — nine 32-bit big-endian fields at 0–35).
var magic: int = 0
var version: int = 0
var ramstart: int = 0
var extstart: int = 0
var startfunc: int = 0
var decodingtbl: int = 0
var checksum: int = 0

# Header field addresses (Spec §1.4).
const H_MAGIC := 0
const H_VERSION := 4
const H_RAMSTART := 8
const H_EXTSTART := 12
const H_ENDMEM := 16
const H_STACKSIZE := 20
const H_STARTFUNC := 24
const H_DECDTBL := 28
const H_CHECKSUM := 32
const HEADER_SIZE := 36
const GLUL_MAGIC := 0x476C756C  # 'Glul'

func load_story(bytes: PackedByteArray) -> bool:
	# M0: verify 'Glul' magic; capture start-func address, mem/stack sizes, decoding-table
	# addrs per the Glulx file-format spec; validate checksum (perform_verify parity with C).
	if bytes.size() < HEADER_SIZE:
		return false  # no in-bounds header read is possible (R-3 unchanged-state rejection)
	var src: GlulxMemory = GlulxMemory.new()
	src.mem = bytes.duplicate()
	# R-1: the nine header fields extract through GlulxMemory's big-endian accessors;
	# they commit to the named VM state members only after validation passes, so a
	# rejected load leaves the VM's memory, pc, and stack state unchanged (R-3/R-4).
	var l_magic := src.read4(H_MAGIC)
	var l_version := src.read4(H_VERSION)
	var l_ramstart := src.read4(H_RAMSTART)
	var l_extstart := src.read4(H_EXTSTART)
	var l_endmem := src.read4(H_ENDMEM)
	var l_stacksize := src.read4(H_STACKSIZE)
	var l_startfunc := src.read4(H_STARTFUNC)
	var l_decodingtbl := src.read4(H_DECDTBL)
	var l_checksum := src.read4(H_CHECKSUM)

	# R-3 guards: magic + version window (2.0.0 through 3.1.x inclusive per Spec §1.4),
	# rejected with unchanged state. Reference parity: files.c is_gamefile_valid.
	if l_magic != GLUL_MAGIC or l_version < 0x00020000 or l_version > 0x000301FF:
		return false

	# R-4(b) file-length guards — serial.c perform_verify parity; ordered BEFORE the
	# checksum so the loader never reads past the input (SC-13/SC-8 isolation).
	if bytes.size() < 256 or bytes.size() % 256 != 0 or l_extstart != bytes.size():
		return false

	# R-4(a) checksum: the entire initial memory summed as big-endian 32-bit words
	# with the checksum field itself zero (Spec §1.4; serial.c perform_verify parity),
	# performed at load time.
	var sum := 0
	for a in range(36, l_extstart, 4):
		sum = (sum + (src.mem[a] << 24 | src.mem[a + 1] << 16 | src.mem[a + 2] << 8 | src.mem[a + 3])) & 0xFFFFFFFF
	# Bytes 0..36 (the header minus the checksum field) participate too.
	for a in range(0, 32, 4):
		sum = (sum + (src.mem[a] << 24 | src.mem[a + 1] << 16 | src.mem[a + 2] << 8 | src.mem[a + 3])) & 0xFFFFFFFF
	if sum != l_checksum:
		return false

	# R-4(c) fatal header guards — vm.c setup_vm parity.
	if l_ramstart < 0x100 or l_extstart < l_ramstart or l_endmem < l_extstart or l_stacksize < 0x100:
		return false

	# Success commit: the parsed fields land on the named VM state members and the
	# stored initial image is placed (validation guards, landed in the following
	# items, reject with unchanged state before this point).
	src.mem.resize(l_endmem)  # PackedByteArray.resize zero-fills new bytes (Spec §1.2)
	mem.mem = src.mem  # the VM's memory map is GlulxMemory's byte array
	magic = l_magic
	version = l_version
	ramstart = l_ramstart
	extstart = l_extstart
	endmem = l_endmem
	stacksize = l_stacksize
	startfunc = l_startfunc
	decodingtbl = l_decodingtbl
	checksum = l_checksum
	return true


## The port of execute_loop(). In C this blocks inside glk_select(); here input events
## arrive via await on the GlkShim signals, so the loop is async:
##   while running: var ev = await glk.select(); _resume_after_event(ev)
func _execute_loop() -> void:
	push_error("GlulxeVM._execute_loop(): implement in M1 (no-I/O subset first)")
