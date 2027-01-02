class_name GlulxeVM
extends RefCounted
## Pure-GDScript port of glulxe (the Glulx executor that runs Inform 7 story files).
## Upstream: https://github.com/erkyrath/glulxe (MIT). THIS IS THE PORT TARGET, file map:
##   main.c 212   -> _init/_load story file
##   vm.c 418     -> setup/restart/_change_memsize
##   exec.c 1373  -> _execute_loop(): the thin router (decode -> fetch -> dispatch -> store)
##   operand.c 693-> _parse_operands (this file) + vm/StoreTarget.gd (4 dest modes)
##   funcs.c 312  -> call frames / call stubs
##   heap.c 481   -> vm/HeapOps.gd (heap allocator: host-side block list; the
##                   VM-memory bytes are only the heap's data — see the corrected
##                   landmine #4 in docs/spec/glulxe-port-notes.md)
##   string.c 893 -> _decode_string / string printing (compressed table forms)
##   serial.c 1399-> save/restore/undo (RNG detstate via GlulxRNG)
##   search.c 266 -> linear/binary/linked search opcodes
##   gestalt.c 97 -> feature queries
##   glkop.c 1526 -> dispatch surface lives HERE as GlkShim calls (see glk/GlkShim.gd)
##   osdepend.c (RNG part) -> vm/GlulxRNG.gd: glulx_setrandom/glulx_random, xoshiro128** engine + detstate
##   accel.c/float.c/debugger.c/profile.c/platform glue (osdepend.c minus RNG) -> skipped or deferred (see docs/spec/glulxe-port-notes.md)
##
## Composition shape (inform7-godot#17 R-3..R-7, #18): this class is the composition
## root + router + event loop; the VM state registers live on the thin mutable
## MachineState record (state); the file-format fields (Spec 3.1.3 §1.4) stay here.

signal quit()

signal fatal(message: String)

const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")
const MachineState := preload("res://addons/glulxe_gd/vm/MachineState.gd")
const OperandTable := preload("res://addons/glulxe_gd/vm/OperandTable.gd")
const StoreTarget := preload("res://addons/glulxe_gd/vm/StoreTarget.gd")
const GlulxRNG := preload("res://addons/glulxe_gd/vm/GlulxRNG.gd")
const ArithmeticOps := preload("res://addons/glulxe_gd/vm/ArithmeticOps.gd")
const CallOps := preload("res://addons/glulxe_gd/vm/CallOps.gd")
const ControlFlowOps := preload("res://addons/glulxe_gd/vm/ControlFlowOps.gd")
const OperandOps := preload("res://addons/glulxe_gd/vm/OperandOps.gd")
const HeapOps := preload("res://addons/glulxe_gd/vm/HeapOps.gd")
const StringOps := preload("res://addons/glulxe_gd/vm/StringOps.gd")
const GestaltOps := preload("res://addons/glulxe_gd/vm/GestaltOps.gd")
const SearchOps := preload("res://addons/glulxe_gd/vm/SearchOps.gd")
const ControlOps := preload("res://addons/glulxe_gd/vm/ControlOps.gd")
const GlkShim := preload("res://addons/glulxe_gd/glk/GlkShim.gd")

## modeform values as operand.c defines them (glulxe.h 164-165).
const MODEFORM_LOAD := 1
const MODEFORM_STORE := 2

## The thin mutable VM state record — single home of the execution registers,
## the stack plane, the call-stub stack, and the GlulxMemory reference.
var state: MachineState = MachineState.new()
var glk: GlkShim

## The StoreTarget collaborator — the single store_operand implementation.
var store: StoreTarget = null

## The Arithmetic/logic family (inform7-godot#19) — pure value methods; the
## router applies the Store operand; the class's fatal signal surfaces here.
var arith: ArithmeticOps = null

## The funcs.c return surface (inform7-godot#20): leave_function/pop_callstub —
## the 0/1 return path the jump/control family's PerformJump delegates to.
var calls: CallOps = null

## The jump/control family (inform7-godot#20) — the no-Store-operand family:
## every method mutates MachineState in place (umbrella R-5); done_executing is
## the empty-stack return signal the composition root stops on, normally.
var control: ControlFlowOps = null
var operand_ops: OperandOps = null

## The heap family (inform7-godot#23): the 4 opcode methods + heap.c's
## allocator machinery — host-side block list (heap_start/alloc_count/blocks
## live on the family, spec KDD 1); the internal resize route is the family's
## private method over state.mem and state.endmem when item 3 lands.
var heap_ops: HeapOps = null

## The String family (inform7-godot#24): the 8 opcode methods + string.c's
## decoder (decode-on-demand, landmine #3). The iosys pair (string.c statics)
## and the stringtable (MachineState member) are the family's state homes; the
## emission seam is injected (see the family class doc).
var string_ops: StringOps = null

## The M1 gestalt/memsize/debugtrap family (inform7-godot#25): the selector
## table + memsize/resize route + the debugtrap fatal surface. Constructed
## after heap_ops — the MAllocHeap selector value and the heap-active flag are
## the heap family's host-side state (the injected sibling-reference precedent:
## CallOps receives control, ControlFlowOps receives calls).
var gestalt_ops: GestaltOps = null

## The M1 search family (inform7-godot#26): the 3 opcode methods + search.c's
## machinery (the searches read VM memory through the injected state only — the
## search reads Mem1/Mem4 over the memory map; no sibling seam is needed).
var search_ops: SearchOps = null

## The M1 quit/verify/restart family (inform7-godot#27): thin delegation —
## quit's done_executing emission, verify's and restart's routes are this
## root's perform_verify port (serial.c) and vm_restart reset (vm.c)
## (spec KDD 1: the reset is a shared VM concern, the single reset path).
var control_ops: ControlOps = null

## The store-family registry (inform7-godot#21): opcodes whose handler receives
## (loads, stores) and fully owns its Store operands — the router applies none
## of them. C parity: op_call's LLS "S" operand is the call's result
## destination saved INTO the call stub (exec.c applies no store_operand);
## op_catch's SL "S" operand is stored inside the handler before the branch.
var store_families: Dictionary = {}

## The RNG engine (inform7-godot#11's GlulxRNG) — op_random/op_setrandom
## dispatch to it; no RNG algorithm exists in this file.
var rng: GlulxRNG = null

## The family registry: opcode -> Callable(handler). A handler takes the ordered
## Load values as one Array and returns an Array (one value per Store operand, in
## operand order) — or a single value when there is exactly one Store operand, or
## nothing when the opcode's row carries no Store form. Family registrations land
## with the family sub-specs (umbrella items 2-10); an unregistered opcode is
## fatal (the C switch-default / NULL-row parity), never silently skipped.
var families: Dictionary = {}

## Fatal model (the C fatal_error analogue for this unit): the loop stops, the
## message is pushed and surfaced through the fatal signal. The VM-level exit
## contract is the integration sub-spec's (#18 plan deferral).
var stopped: bool = false

# M0 header state (Glulx Spec 3.1.3 §1.4 — file-format commit facts; not the
# R-1 register set, which lives on `state`). `gamefile` is the retained story
# bytes — the gamefile/gamefile_len stream parity perform_verify (serial.c)
# and vm_restart (vm.c) re-read (inform7-godot#27).
var magic: int = 0
var version: int = 0
var startfunc: int = 0
var decodingtbl: int = 0
var checksum: int = 0
var gamefile: PackedByteArray = PackedByteArray()

func _init() -> void:
	# Composition root wiring: the collaborators are injected here, never
	# constructed inside MachineState.
	state.mem = GlulxMemory.new()
	store = StoreTarget.new(state)
	store.fatal.connect(_on_store_fatal)
	# The Glk door (inform7-godot#28): the shim is the composition's only
	# output/input surface — constructed here, its terminal-stop exit signal
	# wired to the shared stop surface (glk_exit's noreturn parity).
	glk = GlkShim.new()
	glk.exit_requested.connect(_on_control_done)
	rng = GlulxRNG.new()
	arith = ArithmeticOps.new(state.mem)
	# The family surfaces div/mod fatals through its signal (StoreTarget
	# precedent); the forwarder is the shared fatal surface.
	arith.fatal.connect(_on_store_fatal)
	# The funcs.c return surface + the jump/control family (inform7-godot#20):
	# the 0/1 return path delegates to CallOps; done_executing (the empty-stack
	# return) stops the loop normally — the C done_executing exit analogue,
	# without a fatal.
	calls = CallOps.new(state, store)
	calls.fatal.connect(_on_store_fatal)
	# The M1 copy/load/store/stack family (inform7-godot#22): value opcodes
	# return their store value (the router applies the Store operand);
	# copys/copyb are store-class rows — their clamped stores are handler-owned
	# via StoreTarget.store_operand_s/_b (R-2); the rest are side effects.
	operand_ops = OperandOps.new(state, store)
	operand_ops.fatal.connect(_on_store_fatal)
	# The M1 heap family (inform7-godot#23): the 4 opcode rows + heap.c's
	# allocator. malloc's Store operand is router-applied (the value rows'
	# registry — the operand table's rows [1, 2]).
	heap_ops = HeapOps.new(state)
	heap_ops.fatal.connect(_on_store_fatal)
	# The M1 gestalt/memsize/debugtrap family (inform7-godot#25): the class is
	# wired here (SC-1); the 4 opcode rows register with items 2-3 (the
	# bodies-and-rows-land-together precedent, inform7-godot#20/23).
	gestalt_ops = GestaltOps.new(state, heap_ops)
	gestalt_ops.fatal.connect(_on_store_fatal)
	# The M1 search family (inform7-godot#26): the class is wired here (SC-1);
	# the 3 opcode rows register with item 2 (the bodies-and-rows-land-together
	# precedent, inform7-godot#20/23/25).
	search_ops = SearchOps.new(state)
	search_ops.fatal.connect(_on_store_fatal)
	# The M1 String family (inform7-godot#24): the 8 opcode rows + string.c's
	# decoder. The emission seam is injected — the Integration record (#28)
	# wires the shim's buffer methods (its spec R-1, amended with the
	# stream-context pair): streamchar/streamunichar flow into the shim's
	# headless output buffer, replacing the #24 interim fatal callables (the
	# no-bespoke-output-path rule stands — the shim is the ONLY output door).
	string_ops = StringOps.new(state,
			Callable(glk, "put_char"),
			Callable(glk, "put_char_uni"))
	string_ops.fatal.connect(_on_store_fatal)
	# The print-chain wiring (inform7-godot#37): the pop_callstub string-restart
	# arms delegate to the string family post-construction (the control
	# precedent — a plain var injection, no preload cycle), and the string
	# family routes its filter calls and stub pushes back through the
	# funcs.c surface (typed — StringOps preloads CallOps, no cycle).
	calls.strings = string_ops
	string_ops.calls = calls
	# The call/frame family's empty-stack return (op_return at the outermost
	# frame) shares the normal-stop forwarder.
	calls.done_executing.connect(_on_control_done)
	control = ControlFlowOps.new(state, state.mem, calls)
	control.done_executing.connect(_on_control_done)
	# catch's branch (inform7-godot#21) delegates through the shared PerformJump
	# mechanic: the control instance is injected into the calls family
	# post-construction (a plain var, no preload cycle).
	calls.control = control
	# The M1 quit/verify/restart family (inform7-godot#27): the thin
	# delegation surface is wired here (SC-1) — the routes are this root's
	# perform_verify port (serial.c 1355-1399) and vm_restart reset (vm.c
	# 156-210) injected as Callables (the #24 emission-seam precedent), and
	# the done_executing emission shares the normal-stop forwarder (the
	# CallOps/ControlFlowOps precedent). Constructed after control — the
	# delegates touch string_ops, gestalt_ops, heap_ops, calls.
	control_ops = ControlOps.new(
			Callable(self, "perform_verify"), Callable(self, "vm_restart"))
	control_ops.done_executing.connect(_on_control_done)
	# The jump/control family rows (inform7-godot#20): the wrappers unpack the
	# Load array onto the named methods (_op_add precedent); rows land with
	# their items — item 1 carries the mechanic pair, items 2-3 the rest.
	# registered rows land with their items — item 1 the mechanic pair, item 2
	# the signed/unsigned comparisons, item 3 the equality/zero set (the family
	# set is complete here: 0x20, 0x22-0x2D, 0x104 — no jump-class row remains
	# unregistered).
	register(0x20, _op_jump)
	register(0x22, _op_jz)
	register(0x23, _op_jnz)
	register(0x24, _op_jeq)
	register(0x25, _op_jne)
	register(0x26, _op_jlt)
	register(0x27, _op_jge)
	register(0x28, _op_jgt)
	register(0x29, _op_jle)
	register(0x2A, _op_jltu)
	register(0x2B, _op_jgeu)
	register(0x2C, _op_jgtu)
	register(0x2D, _op_jleu)
	register(0x104, _op_jumpabs)
	# RNG wiring (#18 R-5): op_random/op_setrandom dispatch to the delivered
	# engine; every other opcode registers with its family sub-spec.
	register(0x110, _op_random)
	register(0x111, _op_setrandom)
	# The 13 arithmetic/logic family rows (inform7-godot#19): the wrappers
	# unpack the Load array onto the named methods (the _op_random precedent).
	register(0x10, _op_add)
	register(0x11, _op_sub)
	register(0x12, _op_mul)
	register(0x13, _op_div)
	register(0x14, _op_mod)
	register(0x15, _op_neg)
	register(0x18, _op_bitand)
	register(0x19, _op_bitor)
	register(0x1A, _op_bitxor)
	register(0x1B, _op_bitnot)
	register(0x1C, _op_shiftl)
	register(0x1D, _op_sshiftr)
	register(0x1E, _op_ushiftr)
	# The call/frame family rows (inform7-godot#21): op_call's LLS Store operand
	# and op_catch's SL Store operand ride the store-family registry (the
	# handlers own them — op_call's S is the stub's saved destination, op_catch
	# stores its operand pre-branch); op_return/op_throw/op_tailcall carry no
	# Store form.
	register_store(0x30, _op_call)
	register(0x31, _op_ret)
	register_store(0x32, _op_catch)
	register(0x33, _op_throw)
	register(0x34, _op_tailcall)
	register(0x180, _op_accelfunc)
	register(0x181, _op_accelparam)
	# The M1 copy/load/store/stack family rows (inform7-godot#22): 18 rows over
	# 0x40-0x54 (0x43 does not exist). The value rows return their store values
	# (router applies the Store operand); 0x41/0x42 are store-class rows (the
	# handlers apply StoreTarget.store_operand_s/_b themselves — R-2); the
	# aload/astore/stack side-effects own their memory/stack effects.
	register(0x40, _op_copy)
	register_store(0x41, _op_copys)
	register_store(0x42, _op_copyb)
	register(0x44, _op_sexs)
	register(0x45, _op_sexb)
	register(0x48, _op_aload)
	register(0x49, _op_aloads)
	register(0x4A, _op_aloadb)
	register(0x4B, _op_aloadbit)
	register(0x4C, _op_astore)
	register(0x4D, _op_astores)
	register(0x4E, _op_astoreb)
	register(0x4F, _op_astorebit)
	register(0x50, _op_stkcount)
	register(0x51, _op_stkpeek)
	register(0x52, _op_stkswap)
	register(0x53, _op_stkroll)
	register(0x54, _op_stkcopy)
	# The M1 heap family rows (inform7-godot#23): mzero/mcopy/mfree are side
	# effects; malloc returns the address and the router applies its Store
	# operand (the operand table's row [1, 2] — the value rows' registry,
	# register, never register_store).
	register(0x170, _op_mzero)
	register(0x171, _op_mcopy)
	register(0x178, _op_malloc)
	register(0x179, _op_mfree)
	# The M1 String family rows (inform7-godot#24): streamchar/streamnum/
	# streamstr/streamunichar and setstringtbl/setiosys are side effects;
	# getstringtbl returns the address and getiosys returns the (mode, rock)
	# pair — the router applies their Store operands (the operand table's
	# rows [1 S] / [2 SS] — the value rows' registry, register, never
	# register_store; 0x148's SS pair rides the multi-store value list).
	register(0x70, _op_streamchar)
	register(0x71, _op_streamnum)
	register(0x72, _op_streamstr)
	register(0x73, _op_streamunichar)
	register(0x140, _op_getstringtbl)
	register(0x141, _op_setstringtbl)
	register(0x148, _op_getiosys)
	register(0x149, _op_setiosys)
	# The M1 gestalt/memsize/debugtrap family rows (inform7-godot#25): the
	# 0x100 selector row (LLS) and the debugtrap L / memsize trio
	# (getmemsize's Store is router-applied; setmemsize's LS row returns its
	# 0/1 value for the router's Store — nothing store-class here).
	register(0x100, _op_gestalt)
	register(0x101, _op_debugtrap)
	register(0x102, _op_getmemsize)
	register(0x103, _op_setmemsize)
	# The M1 search family rows (inform7-godot#26): the 7/7/6-Load value
	# rows — the wrappers return the machinery's result and the router
	# applies the Store operand (the value rows' registry, register, never
	# register_store; the operand table's rows 0x150-0x152 carry exactly one
	# Store form each).
	register(0x150, _op_linearsearch)
	register(0x151, _op_binarysearch)
	register(0x152, _op_linkedsearch)
	# The M1 quit/verify/restart family rows (inform7-godot#27): quit and
	# restart are side effects; verify's single Store operand is
	# router-applied (the value rows' registry — the _op_gestalt precedent;
	# the operand table's rows 0x120/0x122 carry no Store form, 0x121 exactly
	# one).
	register(0x120, _op_quit)
	register(0x121, _op_verify)
	register(0x122, _op_restart)
	# The M1 integration's Glk row (inform7-godot#28): the single op_glk
	# route — exec.c 650-661's pop_arguments/perform_glk/store shape, the
	# selector dispatch on the shim. One registry row; the selector's own
	# argnum fatals ride the dispatch (glkop.c WrongArgNum/Unknown parity).
	register(0x130, _op_glk)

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
	# they commit to the named state members only after validation passes, so a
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
		sum = src.mask32(sum + (src.mem[a] << 24 | src.mem[a + 1] << 16 | src.mem[a + 2] << 8 | src.mem[a + 3]))
	# Bytes 0..36 (the header minus the checksum field) participate too.
	for a in range(0, 32, 4):
		sum = src.mask32(sum + (src.mem[a] << 24 | src.mem[a + 1] << 16 | src.mem[a + 2] << 8 | src.mem[a + 3]))
	if sum != l_checksum:
		return false

	# R-4(c) fatal header guards — vm.c setup_vm parity.
	if l_ramstart < 0x100 or l_extstart < l_ramstart or l_endmem < l_extstart or l_stacksize < 0x100:
		return false

	# Success commit: the parsed fields land on their named members — the VM state
	# registers on the MachineState record, the file-format facts on this class —
	# and the stored initial image is placed (validation guards, landed in the
	# following items, reject with unchanged state before this point).
	src.mem.resize(l_endmem)  # PackedByteArray.resize zero-fills new bytes (Spec §1.2)
	state.mem.mem = src.mem  # the VM's memory map is GlulxMemory's byte array
	state.ramstart = l_ramstart
	state.endgamefile = l_extstart
	state.endmem = l_endmem
	state.stacksize = l_stacksize
	# setup_vm parity (inform7-godot#27): memory starts at its original size —
	# origendmem is change_memsize's and vm_restart's reload ground.
	state.origendmem = l_endmem
	magic = l_magic
	version = l_version
	startfunc = l_startfunc
	decodingtbl = l_decodingtbl
	checksum = l_checksum
	# The retained story bytes (the gamefile stream parity): perform_verify
	# re-reads them over their full length; vm_restart reloads the memory
	# image 0..endgamefile from them (inform7-godot#27).
	gamefile = bytes.duplicate()
	# The story-run entry's stack plane (setup_vm parity — vm.c setup_vm's
	# stacks = make_stacks(stacksize) allocation; the real run path's owner
	# by the #27-plan deferral, inform7-godot#28): the value-stack plane
	# sized to the story file's declared stack size before any execution.
	# (M0's PackedByteArray.resize zero-fills.)
	state.stack.resize(l_stacksize)
	state.valstackbase = 0
	state.stackptr = 0
	return true


## perform_verify (serial.c 1355-1399, verbatim): re-reads the retained
## gamefile bytes and re-computes the checksum — returns 0 when the
## re-computed sum matches the header checksum (and the file length is a
## 256-byte multiple with the header readable), 1 on mismatch, malformed
## file, or read failure. Never the checksum value itself (inform7-godot#27).
func perform_verify() -> int:
	var flen := gamefile.size()
	if flen < 256 or (flen & 0xFF) != 0:
		return 1
	var newsum := 0
	var checksum_ref := 0
	# Read the header (nine words): the extstart-vs-len check at ix == 3, the
	# checksum capture at ix == 8, every other word summed (masked 32-bit
	# accumulation — the C glui32 arithmetic).
	for ix in range(9):
		if ix * 4 + 4 > flen:
			return 1
		var val := _file_word(ix * 4)
		if ix == 3 and flen != val:
			return 1
		if ix == 8:
			checksum_ref = val
		else:
			newsum = (newsum + val) & 0xFFFFFFFF
	# Read everything else.
	for ix in range(9, flen / 4):
		newsum = (newsum + _file_word(ix * 4)) & 0xFFFFFFFF
	if newsum != checksum_ref:
		return 1
	return 0


## A big-endian word read over the retained gamefile bytes (perform_verify's
## stream Read4 parity); a malformed tail fails the length guard before any
## past-the-end read.
func _file_word(addr: int) -> int:
	return (gamefile[addr] << 24) | (gamefile[addr + 1] << 16) \
			| (gamefile[addr + 2] << 8) | gamefile[addr + 3]


## vm_restart (vm.c 156-210, verbatim): put the VM into a state where it is
## ready to begin executing the game — called both at start-up and when the
## machine performs a "restart" opcode. No RNG call anywhere: the reference's
## only re-seed paths are interpreter start-up (main.c 54, before setup_vm)
## and op_setrandom dispatch (exec.c 674) — neither is a restart effect
## (spec R-2).
func vm_restart() -> void:
	# Deactivate the heap (if it was active).
	heap_ops.heap_clear()
	# Reset memory to the original size (the shared public change_memsize
	# route — vm.c's (origendmem, FALSE) external form; the heap-active
	# refusal is unreachable after the clear, and a resize failure fatals
	# through the route's own surface or this one — C's fatal_error never
	# returns into the reload loop).
	if gestalt_ops.change_memsize(state.origendmem) != 0:
		if not stopped:
			_fatal("Memory could not be reset to its original size.")
		return
	# Load in all of main memory: the gamefile image 0..endgamefile, with the
	# protection range skipped (its bytes are never reload-overwritten; the
	# range itself is not reset), and the tail zero-filled.
	for lx in range(state.endgamefile):
		if lx >= state.protectstart and lx < state.protectend:
			continue
		state.mem.mem[lx] = gamefile[lx]
	for lx in range(state.endgamefile, state.origendmem):
		state.mem.mem[lx] = 0
	# Reset all the registers (vm.c's order).
	state.stackptr = 0
	state.frameptr = 0
	state.pc = 0
	state.prevpc = 0
	string_ops.setiosys(0, 0)
	string_ops.setstringtbl(decodingtbl)
	state.valstackbase = 0
	state.localsbase = 0
	# Push the first function call. (No arguments.)
	calls.enter_function(startfunc, 0, [])
	# We're now ready to execute.


## The port of execute_loop() — the thin router (inform7-godot#17 R-3 / #18 R-4):
## every instruction's decode → fetch → dispatch → store step delegates (operand
## table, parse machinery, family registry, StoreTarget); the loop holds no opcode
## arithmetic. The C loop blocks inside glk_select(); the async glk event surface
## is the integration sub-spec's (#18 plan deferral) — this unit's tested contract
## is the synchronous one-instruction path _execute_instruction().
func _execute_loop() -> void:
	while not stopped:
		if not _execute_instruction():
			break


## One instruction: decode → fetch → dispatch → store. Returns false when the
## machine stopped (fatal or missing handler). SC-5's tested path.
func _execute_instruction() -> bool:
	var opcode: int = _read_opcode()
	var row: Array = OperandTable.lookup(opcode)
	if row.is_empty():
		_fatal("Illegal opcode: %08X" % opcode)
		return false
	var args := _parse_arguments(row)
	if args == null:
		return false
	var store_handler = store_families.get(opcode)
	if store_handler != null:
		# Store-owning handler: it receives the row's Store operands and fully
		# consumes them — no post-handler store step is applied (C parity: the
		# reference applies no store_operand for op_call; op_catch stores its
		# operand inside the dispatch, pre-branch). A handler-raised fatal ends
		# execution before any further effect, as with the one-arg rows.
		store_handler.call(args.loads, args.stores)
		return not stopped
	var handler = families.get(opcode)
	if handler == null:
		# Not registered: the family sub-specs land in the umbrella's dependency
		# order. C switch-default/NULL-row parity — fatal, never a silent skip.
		_fatal("Illegal or unimplemented opcode: %08X" % opcode)
		return false
	var returns: Variant = handler.call(args.loads)
	# C parity: a handler-raised fatal (e.g. an op_div overflow) ends execution
	# before any Store operand is applied — exec.c's fatal_error returns, never
	# stores.
	if stopped:
		return false
	var stores: Array = args.stores
	if stores.is_empty():
		return true
	if returns == null:
		_fatal("Opcode %08X: handler returned no value for a Store operand." % opcode)
		return false
	var values: Array = returns as Array if returns is Array else [returns]
	if values.size() != stores.size():
		_fatal("Opcode %08X: %d store value(s) for %d store operand(s)."
				% [opcode, values.size(), stores.size()])
		return false
	for i in range(stores.size()):
		store.store_operand(stores[i][0], stores[i][1], values[i])
		if stopped:
			return false
	return true


func register(opcode: int, handler: Callable) -> void:
	families[opcode] = handler


## Registers a store-owning family row (inform7-godot#21): the handler receives
## (loads, stores) and consumes its Store operands itself.
func register_store(opcode: int, handler: Callable) -> void:
	store_families[opcode] = handler


## The call/frame family wrappers (inform7-godot#21): op_call is the store-class
## row (its S operand is the call's result destination — carried into the call
## stub); op_return/op_throw/op_tailcall are side effects.
func _op_call(loads: Array, stores: Array) -> void:
	calls.op_call(loads[0], loads[1], stores[0][0], stores[0][1])


func _op_ret(loads: Array) -> void:
	calls.ret(loads[0])


func _op_throw(loads: Array) -> void:
	calls.throw(loads[0], loads[1])


func _op_tailcall(loads: Array) -> void:
	calls.tailcall(loads[0], loads[1])


## op_catch: the SL row's S operand (stores[0]) is caught by the handler —
## the stub destination and the stackptr store share it; loads[0] is the
## branch value.
func _op_catch(loads: Array, stores: Array) -> void:
	calls.catch(stores[0][0], stores[0][1], loads[0])


## The accel registration wrappers (inform7-godot#21): both are LL side effects.
func _op_accelfunc(loads: Array) -> void:
	calls.accelfunc(loads[0], loads[1])


func _op_accelparam(loads: Array) -> void:
	calls.accelparam(loads[0], loads[1])


## The copy/load/store/stack family wrappers (inform7-godot#22): each unpacks
## the fetched Load array onto the family class's named method (the _op_add
## precedent). Value rows return the value for the router's store step; the
## store-class rows (0x41/0x42) receive their Store operand and consume it via
## the family's clamped store; the side-effect rows own their effects. The
## glsi32-view operands (the C vals0/vals1 — exec.c line 32) are applied here,
## the _op_random precedent: an operand >= 0x80000000 reinterprets to negative.
func _op_copy(loads: Array) -> int:
	return operand_ops.copy(loads[0])


func _op_copys(loads: Array, stores: Array) -> void:
	operand_ops.copys(loads[0], stores[0])


func _op_copyb(loads: Array, stores: Array) -> void:
	operand_ops.copyb(loads[0], stores[0])


func _op_sexs(loads: Array) -> int:
	return operand_ops.sexs(loads[0])


func _op_sexb(loads: Array) -> int:
	return operand_ops.sexb(loads[0])


func _op_aload(loads: Array) -> int:
	return operand_ops.aload(loads[0], loads[1])


func _op_aloads(loads: Array) -> int:
	return operand_ops.aloads(loads[0], loads[1])


func _op_aloadb(loads: Array) -> int:
	return operand_ops.aloadb(loads[0], loads[1])


func _op_aloadbit(loads: Array) -> int:
	return operand_ops.aloadbit(loads[0], operand_ops._signed_32(loads[1]))


func _op_astore(loads: Array) -> void:
	operand_ops.astore(loads[0], loads[1], loads[2])


func _op_astores(loads: Array) -> void:
	operand_ops.astores(loads[0], loads[1], loads[2])


func _op_astoreb(loads: Array) -> void:
	operand_ops.astoreb(loads[0], loads[1], loads[2])


func _op_astorebit(loads: Array) -> void:
	operand_ops.astorebit(loads[0], operand_ops._signed_32(loads[1]), loads[2])


func _op_stkcount(loads: Array) -> int:
	return operand_ops.stkcount()


func _op_stkpeek(loads: Array) -> int:
	return operand_ops.stkpeek(loads[0])


func _op_stkswap(loads: Array) -> void:
	operand_ops.stkswap()


func _op_stkroll(loads: Array) -> void:
	operand_ops.stkroll(operand_ops._signed_32(loads[0]), operand_ops._signed_32(loads[1]))


func _op_stkcopy(loads: Array) -> void:
	operand_ops.stkcopy(operand_ops._signed_32(loads[0]))


## The heap family wrappers (inform7-godot#23): each unpacks the fetched Load
## array onto the family's named method (the _op_add precedent). The heap
## opcodes carry all-glui32 operands in exec.c — no signed-32 view applies.
func _op_mzero(loads: Array) -> void:
	heap_ops.mzero(loads[0], loads[1])


func _op_mcopy(loads: Array) -> void:
	heap_ops.mcopy(loads[0], loads[1], loads[2])


func _op_malloc(loads: Array) -> int:
	return heap_ops.malloc(loads[0])


func _op_mfree(loads: Array) -> void:
	heap_ops.mfree(loads[0])


## The gestalt family wrapper (inform7-godot#25): the LLS row's two Loads
## unpack onto the family method (the _op_random precedent); the router
## applies the Store operand.
func _op_gestalt(loads: Array) -> int:
	return gestalt_ops.gestalt(loads[0], loads[1])


## The remaining gestalt-family wrappers (inform7-godot#25): debugtrap is the
## L side-effect row (no Store operand); getmemsize/setmemsize are the value
## rows — the wrapper returns, the router applies the Store operand.
func _op_debugtrap(loads: Array) -> void:
	gestalt_ops.debugtrap(loads[0])


func _op_getmemsize(loads: Array) -> int:
	return gestalt_ops.getmemsize()


func _op_setmemsize(loads: Array) -> int:
	return gestalt_ops.setmemsize(loads[0])


## The search-family wrappers (inform7-godot#26): each unpacks the fetched
## Load array onto the family's named method (the _op_mzero precedent); the
## machine's return is the Store value the router applies (exec.c maps
## op_linearsearch/op_binarysearch/op_linkedsearch onto the machinery —
## all three rows carry exactly one Store form).
func _op_linearsearch(loads: Array) -> int:
	return search_ops.linearsearch(loads[0], loads[1], loads[2], loads[3],
			loads[4], loads[5], loads[6])


## The quit/verify/restart family wrappers (inform7-godot#27): quit and
## restart are side-effect rows; verify is the value row — the wrapper's
## return is the Store value the router applies (the _op_gestalt precedent).
func _op_quit(loads: Array) -> void:
	control_ops.quit()


func _op_verify(loads: Array) -> int:
	return control_ops.verify()


func _op_restart(loads: Array) -> void:
	control_ops.restart()


## op_glk (exec.c 650-661, the glkop.c perform_glk route, inform7-godot#28):
## loads[0] is the selector id, loads[1] the arg count; the count words pop
## off the value stack (vm.c pop_arguments — the delivered CallOps route) and
## the selector dispatches on the shim. The C store rule is unconditional:
## the return value — preset 0 in perform_glk (glkop.c 231), kept by every
## void selector here — returns for the router's store step. exit's terminal
## stop precedes any store (glk_exit is noreturn, glk.h 206 — the shim's
## exit_requested lands stopped, and the router's stopped guard ends the
## instruction before the store step). The struct write-back for select is
## the full-dispatcher form (gi_dispa.c 990-997): evtype, win, val1, val2 —
## four words at the struct address.
func _op_glk(loads: Array) -> int:
	var selector: int = loads[0]
	var args: Variant = calls.pop_arguments(loads[1])
	if args == null:
		return 0
	match selector:
		GlkShim.SEL_EXIT:
			glk.exit()
			return 0
		GlkShim.SEL_WINDOW_OPEN:
			if args.size() != 5:
				_glk_fatal_i(selector, "Wrong number of arguments to Glk function.")
				return 0
			return glk.window_open(args[0], args[1], args[2], args[3], args[4])
		GlkShim.SEL_SET_WINDOW:
			if args.size() != 1:
				_glk_fatal_i(selector, "Wrong number of arguments to Glk function.")
				return 0
			glk.set_window(args[0])
			return 0
		GlkShim.SEL_PUT_CHAR:
			if args.size() != 1:
				_glk_fatal_i(selector, "Wrong number of arguments to Glk function.")
				return 0
			glk.put_char(args[0] & 0xFF)
			return 0
		GlkShim.SEL_SELECT:
			if args.size() != 1:
				_glk_fatal_i(selector, "Wrong number of arguments to Glk function.")
				return 0
			var ev: Dictionary = glk.select()
			state.mem.write4(args[0], ev.get("type", 0))
			state.mem.write4(args[0] + 4, ev.get("win", 0))
			state.mem.write4(args[0] + 8, ev.get("val1", 0))
			state.mem.write4(args[0] + 12, ev.get("val2", 0))
			return 0
		_:
			# The C's full-dispatcher entry with no prototype (glkop.c:
			# `proto = gidispatch_prototype(funcnum)` -> the fatal_error_i
			# "Unknown Glk function."), verbatim parity.
			_glk_fatal_i(selector, "Unknown Glk function.")
			return 0


## glkop.c's fatal_error_i surface (the number-bearing glk fatal form): the
## message plus the function id, through the VM's shared fatal route.
func _glk_fatal_i(funcnum: int, message: String) -> void:
	_fatal("%s (%d)" % [message, funcnum])


func _op_binarysearch(loads: Array) -> int:
	return search_ops.binarysearch(loads[0], loads[1], loads[2], loads[3],
			loads[4], loads[5], loads[6])


func _op_linkedsearch(loads: Array) -> int:
	return search_ops.linkedsearch(loads[0], loads[1], loads[2], loads[3],
			loads[4], loads[5])


## The String family wrappers (inform7-godot#24): each unpacks the fetched Load
## array onto the family's named method (the _op_mzero precedent). The stream
## opcodes carry all-glui32 args; getiosys's SS row returns the two-element
## value list the router applies across both Store operands.
func _op_streamchar(loads: Array) -> void:
	string_ops.streamchar(loads[0])


func _op_streamnum(loads: Array) -> void:
	string_ops.streamnum(loads[0])


func _op_streamstr(loads: Array) -> void:
	string_ops.streamstr(loads[0])


func _op_streamunichar(loads: Array) -> void:
	string_ops.streamunichar(loads[0])


func _op_getstringtbl(loads: Array) -> int:
	return string_ops.getstringtbl()


func _op_setstringtbl(loads: Array) -> void:
	string_ops.setstringtbl(loads[0])


func _op_getiosys(loads: Array) -> Array:
	return string_ops.getiosys()


func _op_setiosys(loads: Array) -> void:
	string_ops.setiosys(loads[0], loads[1])


## The jump/control family wrappers (inform7-godot#20): each unpacks the fetched
## Load values onto the family class's named method; the family applies the
## branch effect in place (no Store operand to apply — the jump rows carry
## none, umbrella R-5).
func _op_jump(loads: Array) -> void:
	control.jump(loads[0])


func _op_jumpabs(loads: Array) -> void:
	control.jumpabs(loads[0])


func _op_jne(loads: Array) -> void:
	control.jne(loads[0], loads[1], loads[2])


func _op_jz(loads: Array) -> void:
	control.jz(loads[0], loads[1])


func _op_jnz(loads: Array) -> void:
	control.jnz(loads[0], loads[1])


func _op_jeq(loads: Array) -> void:
	control.jeq(loads[0], loads[1], loads[2])


func _op_jlt(loads: Array) -> void:
	control.jlt(loads[0], loads[1], loads[2])


func _op_jge(loads: Array) -> void:
	control.jge(loads[0], loads[1], loads[2])


func _op_jgt(loads: Array) -> void:
	control.jgt(loads[0], loads[1], loads[2])


func _op_jle(loads: Array) -> void:
	control.jle(loads[0], loads[1], loads[2])


func _op_jltu(loads: Array) -> void:
	control.jltu(loads[0], loads[1], loads[2])


func _op_jgeu(loads: Array) -> void:
	control.jgeu(loads[0], loads[1], loads[2])


func _op_jgtu(loads: Array) -> void:
	control.jgtu(loads[0], loads[1], loads[2])


func _op_jleu(loads: Array) -> void:
	control.jleu(loads[0], loads[1], loads[2])


## The empty-stack return's normal stop: the C done_executing exit analogue —
## the loop stops without a fatal message or signal (no run-exit-value chain in
## this unit; the integration sub-spec owns that refinement).
func _on_control_done() -> void:
	stopped = true


## op_random (exec.c 663-672, verbatim): the range-reduced draw. Range 0 returns
## the raw draw; a range >= 1 returns draw % range; a negative range returns
## -(draw % -range). delegates every draw to GlulxRNG.next_u32().
func _op_random(loads: Array) -> int:
	# C: vals0 is a glsi32 — the 32-bit operand value reinterpreted as signed.
	var vals0: int = state.mem.mask32(loads[0])
	if vals0 >= 0x80000000:
		vals0 -= 0x100000000
	var value: int
	if vals0 == 0:
		value = rng.next_u32()
	elif vals0 >= 1:
		value = state.mem.mask32(rng.next_u32() % vals0)
	else:
		value = state.mem.mask32(-(rng.next_u32() % (-vals0)))
	return value


## op_setrandom (exec.c 673-675, verbatim): delegates the seed to GlulxRNG.
## Seed 0 passes through as native entropy — never fixed toward determinism.
func _op_setrandom(loads: Array) -> void:
	rng.set_seed(loads[0])


## The 13 arithmetic/logic wrappers (inform7-godot#19): each unpacks the fetched
## Load values onto the family class's named method and returns the masked
## result; the router applies the row's Store operand (the value/side-effect
## split is the operand table's, umbrella R-5).
func _op_add(loads: Array) -> int:
	return arith.add(loads[0], loads[1])


func _op_sub(loads: Array) -> int:
	return arith.sub(loads[0], loads[1])


func _op_mul(loads: Array) -> int:
	return arith.mul(loads[0], loads[1])


func _op_div(loads: Array) -> int:
	return arith.div(loads[0], loads[1])


func _op_mod(loads: Array) -> int:
	return arith.mod(loads[0], loads[1])


func _op_neg(loads: Array) -> int:
	return arith.neg(loads[0])


func _op_bitand(loads: Array) -> int:
	return arith.bitand(loads[0], loads[1])


func _op_bitor(loads: Array) -> int:
	return arith.bitor(loads[0], loads[1])


func _op_bitxor(loads: Array) -> int:
	return arith.bitxor(loads[0], loads[1])


func _op_bitnot(loads: Array) -> int:
	return arith.bitnot(loads[0])


func _op_shiftl(loads: Array) -> int:
	return arith.shiftl(loads[0], loads[1])


func _op_sshiftr(loads: Array) -> int:
	return arith.sshiftr(loads[0], loads[1])


func _op_ushiftr(loads: Array) -> int:
	return arith.ushiftr(loads[0], loads[1])


## The composition root's fatal surface: stop + surface (C fatal_error parity).
func _fatal(message: String) -> void:
	stopped = true
	push_error(message)
	fatal.emit(message)


func _on_store_fatal(message: String) -> void:
	_fatal(message)


## The port of exec.c's opcode fetch (lines 54-78), verbatim: a first byte
## < 0x80 is the opcode; a first byte in 0x80-0xBF is the two-byte form
## ((b0 & 0x7F) << 8 | next byte); a first byte in 0xC0-0xFF is the four-byte
## form ((b0 & 0x3F) << 24 | three more bytes). An undefined opcode number
## takes the table-miss fatal path (C parity).
func _read_opcode() -> int:
	var first := state.mem.read1(state.pc)
	state.pc += 1
	if (first & 0x80) == 0:
		return first
	if (first & 0x40) != 0:
		var opcode: int = state.mem.mask32(((first & 0x3F) << 24) \
				| (state.mem.read1(state.pc) << 16) \
				| (state.mem.read1(state.pc + 1) << 8) \
				| state.mem.read1(state.pc + 2))
		state.pc += 3
		return opcode
	var opcode2: int = state.mem.mask32(((first & 0x7F) << 8) | state.mem.read1(state.pc))
	state.pc += 1
	return opcode2


## The port of operand.c parse_operands() (lines 353-597), verbatim: reads the
## operand mode list (two modes per byte, low nibble first) and, per the row's
## modeforms, fetches Load values or builds Store (desttype, destaddr) pairs.
## Returns {loads: [...], stores: [[desttype, destaddr], ...]}, or null on fatal.
func _parse_arguments(row: Array) -> Variant:
	var loads: Array = []
	var stores: Array = []
	var numops: int = row[0]
	var argsize: int = row[1]
	var forms: Array = row[2]
	var modeaddr: int = state.pc
	var modeval: int = 0
	state.pc += (numops + 1) / 2
	for ix in range(numops):
		var mode: int
		if (ix & 1) == 0:
			modeval = state.mem.read1(modeaddr)
			mode = modeval & 0x0F
		else:
			mode = (modeval >> 4) & 0x0F
			modeaddr += 1
		if forms[ix] == MODEFORM_LOAD:
			var value: Variant = _fetch_load_value(mode, argsize)
			if value == null:
				return null
			loads.append(value)
		else:
			var dest: Variant = _parse_store_argument(mode)
			if dest == null:
				return null
			stores.append(dest)
	return {"loads": loads, "stores": stores}


## The Load-operand fetch (operand.c lines 380-503), verbatim. Returns the
## fetched 32-bit value, or null on fatal.
func _fetch_load_value(mode: int, argsize: int) -> Variant:
	var value: int = 0
	match mode:
		8:  # pop off stack
			if state.stackptr < state.valstackbase + 4:
				_fatal("Stack underflow in operand.")
				return null
			state.stackptr -= 4
			value = _stk_read4(state.stackptr)
		0:  # constant zero
			value = 0
		1:  # one-byte constant, sign-extended from 8 bits
			var b1: int = state.mem.read1(state.pc)
			value = (b1 - 0x100) if (b1 & 0x80) != 0 else b1
			state.pc += 1
		2:  # two-byte constant; first byte sign-extended, second not
			var b2: int = state.mem.read1(state.pc)
			var hi: int = (b2 - 0x100) if (b2 & 0x80) != 0 else b2
			state.pc += 1
			value = (hi << 8) | state.mem.read1(state.pc)
			state.pc += 1
		3:  # four-byte constant, not sign-extended
			value = state.mem.read4(state.pc)
			state.pc += 4
		5, 6, 7, 13, 14, 15:  # main memory, one/two/four-byte address (RAM forms add ramstart)
			value = _fetch_main_memory(mode, argsize)
			if value == null:
				return null
		9, 10, 11:  # locals segment, one/two/four-byte address (absolute in the stack plane)
			value = _fetch_local(mode, argsize)
			if value == null:
				return null
		_:
			_fatal("Unknown addressing mode in load operand.")
			return null
	return state.mem.mask32(value)


## The main-memory Load legs (operand.c cases 5/6/7 and 13/14/15): the RAM forms
## add ramstart; all read memory at the row's arg_size width.
func _fetch_main_memory(mode: int, argsize: int) -> Variant:
	var addr: int = _address_bytes(mode)
	if mode >= 13:
		addr = state.mem.mask32(addr + state.ramstart)
	state.pc += _address_width(mode)
	return _memory_read_width(addr, argsize)


## Locals-load leg (operand.c cases 9/10/11): addr += localsbase; Stk-read at
## the row's arg_size width.
func _fetch_local(mode: int, argsize: int) -> Variant:
	var addr: int = _address_bytes(mode) + state.localsbase
	state.pc += _address_width(mode)
	if argsize == 4:
		return _stk_read4(addr)
	if argsize == 2:
		return _stk_read2(addr)
	return _stk_read1(addr)


## The Store (destination) operand parse (operand.c lines 504-597), verbatim:
## returns [desttype, destaddr] — desttype 2 is localsbase-relative (StoreTarget
## adds localsbase) — or null on fatal (constants in store mode are illegal).
func _parse_store_argument(mode: int) -> Variant:
	match mode:
		0:  # discard value (desttype 0, destaddr carries nothing)
			return [0, 0]
		8:  # push on stack (desttype 3)
			return [3, 0]
		5, 6, 7, 13, 14, 15:  # main memory, one/two/four-byte address
			var addr: int = _address_bytes(mode)
			if mode >= 13:
				addr = state.mem.mask32(addr + state.ramstart)
			state.pc += _address_width(mode)
			return [1, addr]
		9, 10, 11:  # locals, one/two/four-byte address
			var addr: int = _address_bytes(mode)
			state.pc += _address_width(mode)
			return [2, addr]
		1, 2, 3:
			_fatal("Constant addressing mode in store operand.")
			return null
		_:
			_fatal("Unknown addressing mode in store operand.")
			return null


## Address-byte widths by mode group (operand.c).
func _address_width(mode: int) -> int:
	return 4 if (mode == 7 or mode == 11 or mode == 15) else (2 if (mode == 6 or mode == 10 or mode == 14) else 1)


## The address constant carried in the operand bytes for a one/two/four-byte
## address mode (the low bytes of the four-byte read are zero for 5/6/13/14).
func _address_bytes(mode: int) -> int:
	if mode == 5 or mode == 9 or mode == 13:
		return state.mem.read1(state.pc)
	if mode == 6 or mode == 10 or mode == 14:
		return state.mem.read2(state.pc)
	return state.mem.read4(state.pc)


## Memory reads at arg_size width.
func _memory_read_width(addr: int, argsize: int) -> Variant:
	if addr + argsize > state.mem.mem.size():
		_fatal("Main memory operand address out of range.")
		return null
	if argsize == 4:
		return state.mem.read4(addr)
	if argsize == 2:
		return state.mem.read2(addr)
	return state.mem.read1(addr)


## The stack-plane reads — the Stk1/Stk2/Stk4 macros (big-endian, glulxe.h).
func _stk_read1(addr: int) -> int:
	return state.stack[addr]


func _stk_read2(addr: int) -> int:
	return (state.stack[addr] << 8) | state.stack[addr + 1]


func _stk_read4(addr: int) -> int:
	return (state.stack[addr] << 24) | (state.stack[addr + 1] << 16) \
			| (state.stack[addr + 2] << 8) | state.stack[addr + 3]


func _stk_read_width(addr: int, argsize: int) -> int:
	if argsize == 4:
		return _stk_read4(addr)
	if argsize == 2:
		return _stk_read2(addr)
	return _stk_read1(addr)
