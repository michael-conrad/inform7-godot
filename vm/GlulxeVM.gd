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
##   serial.c 1399-> save/restore/undo (+ RNG detstate)
##   search.c 266 -> linear/binary/linked search opcodes
##   gestalt.c 97 -> feature queries
##   glkop.c 1526 -> dispatch surface lives HERE as GlkShim calls (see glk/GlkShim.gd)
##   accel.c/float.c/debugger.c/profile.c/platform glue -> skipped or deferred (see docs/spec/glulxe-port-notes.md)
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

func load_story(bytes: PackedByteArray) -> bool:
	# M0: verify 'Glul' magic; capture start-func address, mem/stack sizes, decoding-table
	# addrs per the Glulx file-format spec; validate checksum (perform_verify parity with C).
	push_error("GlulxeVM.load_story(): implement in M0")
	return false

## The port of execute_loop(). In C this blocks inside glk_select(); here input events
## arrive via await on the GlkShim signals, so the loop is async:
##   while running: var ev = await glk.select(); _resume_after_event(ev)
func _execute_loop() -> void:
	push_error("GlulxeVM._execute_loop(): implement in M1 (no-I/O subset first)")
