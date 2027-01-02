# ControlOps harness — inform7-godot#27 (M1 quit/verify/restart family:
# op_quit 0x120 / op_verify 0x121 / op_restart 0x122 + the shared delegation
# routes perform_verify / vm_restart the family calls into).
# Tier: pr-validation — per-spec tag: pr-validation-ig27 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/control_ops_test.gd
# Behavior asserted (SC-1, item 1): vm/ControlOps.gd exists as a RefCounted with
# the 3 named methods (quit, verify, restart), the done_executing signal, and
# the two injected route Callables (the injection seam; no GlulxeVM
# back-reference member).
# Behavior asserted (SC-2, item 2): quit terminates the loop — the decoded
# 0x120 route and the direct family call both land the composition root's
# normal-stop state (stopped, no fatal); verify stores 0 for a built valid
# story (decoded 0x121 drive applying its Store operand into a memory slot)
# and 1 for corrupt/malformed images (the checksum-mismatch leg and a
# non-256-byte-multiple malformed leg — never the checksum value itself);
# restart resets the VM — the decoded 0x122 route and the direct family call:
# pc at enter_function's entry address for the fabricated 0xC0 start
# function (0x40 → 0x43, funcs.c 120 — never startfunc itself), the frame
# registers (frameptr 0, localsbase/valstackbase 12, stackptr 16 after the
# pushed argument count), both frame
# header StkW4 fields (12 at frameptr and frameptr+4), endmem restored to
# origendmem with the gamefile image reloaded (mutated RAM byte restored,
# grown tail gone) and the heap deactivated, iosys reset to (0, 0), the
# string table reset to the retained decoding-table address (origstringtable
# parity), and the RNG detstate unchanged (vm_restart performs no RNG call).
# Reference ground: .tools/ref-terp/src/glulxe/exec.c (op_quit 749-751,
# op_verify 677-680, op_restart 682-685), serial.c 1355-1399 (perform_verify),
# vm.c 156-210 (vm_restart), funcs.c 15-150 (enter_function) — never edited
# to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const ControlOps := preload("res://addons/glulxe_gd/vm/ControlOps.gd")

## The 3 methods R-1 names.
const METHODS := ["quit", "verify", "restart"]

## The opcode-encoded instruction sequence baked into the fabricated story at
## SEQ (0x80): verify 0x121's two-byte form (0x81 0x21) with a mode-5 Store
## operand whose one-byte address is 0xF0.
const SEQ := 0x80
const SEQ_BYTES := [0x81, 0x21, 0x05, 0xF0]
## The restart 0x122 two-byte form baked over it for the restart fixtures.
const RESTART_BYTES := [0x81, 0x22, 0x05, 0xF0]
## The quit 0x120 two-byte form baked at pc for the quit fixture.
const QUIT_SEQ := 0x40

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _read_word(b: PackedByteArray, a: int) -> int:
	return (b[a] << 24) | (b[a + 1] << 16) | (b[a + 2] << 8) | b[a + 3]


func _checksum(b: PackedByteArray) -> int:
	# The whole initial memory summed as big-endian 32-bit words with the
	# checksum field itself zero (Spec §1.4) — perform_verify's comparison
	# ground.
	var sum := 0
	var n := b.size() - b.size() % 4
	for a in range(0, n, 4):
		if a != 32:
			sum = (sum + _read_word(b, a)) & 0xFFFFFFFF
	return sum


## A valid-format Glulx story: 512 bytes (header + payload), checksum
## consistent; startfunc at STARTFUNC carrying a 0xC0 function with an
## empty locals-format list (C0 00 00); the verify instruction sequence
## baked at SEQ.
func _build(opts: Dictionary = {}) -> PackedByteArray:
	var len_ := opts.get("len", 512)
	var startfunc := opts.get("startfunc", 0x40)
	var b := PackedByteArray()
	b.resize(len_)
	var payload := PackedByteArray([0xE1, 0x00, 0x00, 0x5A, 0x00, 0x01])
	for i in range(len_):
		b[i] = payload[i % payload.size()]
	b[0] = 0x47; b[1] = 0x6C; b[2] = 0x75; b[3] = 0x6C  # 'Glul'
	_set_word(b, 4, opts.get("version", 0x00030102))
	_set_word(b, 8, opts.get("ramstart", 0x100))
	_set_word(b, 12, len_)
	_set_word(b, 16, opts.get("endmem", len_))
	_set_word(b, 20, opts.get("stacksize", 0x600))
	_set_word(b, 24, startfunc)
	_set_word(b, 28, opts.get("decodingtbl", 0))
	b[startfunc] = 0xC0
	b[startfunc + 1] = 0x00
	b[startfunc + 2] = 0x00
	for i in range(SEQ_BYTES.size()):
		if SEQ + i < len_:
			b[SEQ + i] = SEQ_BYTES[i]
	_set_word(b, 32, 0)
	_set_word(b, 32, _checksum(b))
	return b


func _set_word(b: PackedByteArray, addr: int, val: int) -> void:
	for k in range(4):
		b[addr + k] = (val >> (24 - 8 * k)) & 0xFF


## A fabricated wired VM (the sibling-suite practice): 256-byte memory plane,
## 256-byte stack plane, the fatal signal collected for the no-fatal
## assertions.
func _fab_vm() -> GlulxeVM:
	var vm: GlulxeVM = _new_vm()
	vm.state.mem.mem.resize(256)
	vm.state.endmem = 0x100
	vm.state.origendmem = 0x100
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


func _new_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	fatals.clear()
	return vm


func _sc1_group() -> void:
	var inst: RefCounted = ControlOps.new(
			func() -> int: return 0,
			func() -> void: pass)
	_check("ControlOps instance is a RefCounted", inst is RefCounted)
	for m in METHODS:
		_check("method %s present" % m, inst.has_method(m))
	var have_signals := {}
	for s in inst.get_signal_list():
		have_signals[s["name"]] = true
	_check("signal done_executing present", have_signals.has("done_executing"))
	_check("verify_route member injected",
			inst.get("verify_route") is Callable)
	_check("restart_route member injected",
			inst.get("restart_route") is Callable)
	_check("no GlulxeVM back-reference member", inst.get("vm") == null)


## SC-2 (i): quit terminates the loop — the decoded 0x120 route and the
## direct family surface.
func _quit_group() -> void:
	# Direct surface.
	var vm := _fab_vm()
	var fam = vm.get("control_ops")
	_check("family constructed", fam != null)
	if fam == null:
		return
	fam.quit()
	_check("direct quit: loop end state reached", vm.stopped)
	_check("direct quit: no fatal raised", fatals.is_empty())
	# Decoded route: the 0x120 two-byte form at pc 0x40.
	fatals.clear()
	vm = _fab_vm()
	vm.state.mem.mem[0x40] = 0x81
	vm.state.mem.mem[0x41] = 0x20
	vm.state.pc = 0x40
	vm._execute_instruction()
	_check("decoded quit: loop end state reached", vm.stopped)
	_check("decoded quit: no fatal raised", fatals.is_empty())


## SC-2 (ii): verify stores 0 for a built valid story and 1 for corrupt /
## malformed images — never the checksum value.
func _verify_group() -> void:
	# Valid story leg: the loaded VM, decoded drive applying the Store
	# operand at 0xF0.
	var story := _build()
	var vm := _new_vm()
	_check("valid story loads", vm.load_story(story))
	vm.state.pc = SEQ
	vm._execute_instruction()
	_check("verify on a built story stores 0",
			vm.state.mem.read4(0xF0) == 0)
	_check("verify on a built story: no fatal raised", fatals.is_empty())
	# Corrupt-image legs: the family's route re-reads the retained gamefile
	# bytes, so a corrupt image (not re-loadable) is injected on the VM member
	# (the sibling fixture pattern; the VM member is set via Object.set so the
	# absent-substrate RED runs fail as stated, never abort).
	var corrupt := story.duplicate()
	corrupt[100] = corrupt[100] ^ 0xFF
	_check("checksum-corrupt image stores 1",
			_drive_verify(corrupt) == 1)
	var malformed := _build({"len": 600})
	_check("malformed (non-256-multiple) image stores 1",
			_drive_verify(malformed) == 1)


## Drives the decoded 0x121 route against a VM whose retained gamefile bytes
## are the given image (fabricated state; the verify leg needs the image,
## the instruction sequence, and a storeable word at 0xF0).
func _drive_verify(image: PackedByteArray) -> int:
	var vm := _new_vm()
	vm.set("gamefile", image)
	vm.state.mem.mem = image.duplicate()
	vm.state.endmem = image.size()
	vm.state.origendmem = image.size()
	vm.state.pc = SEQ
	vm._execute_instruction()
	_check("verify drive: no fatal raised", fatals.is_empty())
	return vm.state.mem.read4(0xF0)


## SC-2 (iii): restart resets the VM to the post-load initial state without
## re-seeding the RNG — the decoded 0x122 route and the direct family call.
func _restart_group() -> void:
	# Decoded route fixture.
	var story := _build()
	var vm := _new_vm()
	_check("restart fixture story loads", vm.load_story(story))
	# Dirty everything the reset is asserted to undo: a reseeded RNG, a
	# mutated RAM byte, dirty registers, grown memory, an active heap, and a
	# non-default iosys/string table.
	vm.rng.set_seed(0x7A5)
	var detstate: Dictionary = vm.rng.get_detstate()
	vm.state.mem.mem[0x100] = 0xEE
	vm.state.stackptr = 0x55
	vm.state.frameptr = 0x55
	vm.state.valstackbase = 0x55
	vm.state.localsbase = 0x55
	vm.state.pc = 0x30
	vm.state.prevpc = 0x30
	_check("resize route extends endmem to 0x600",
			vm.gestalt_ops.change_memsize(0x600) == 0)
	_check("resize route moved endmem", vm.state.endmem == 0x600)
	vm.state.mem.mem[0x300] = 0xEE
	_check("heap allocates while memory is grown", vm.heap_ops.heap_alloc(0x20) != 0)
	_check("heap is active before restart", vm.heap_ops.heap_get_start() != 0)
	vm.string_ops.setiosys(2, 0x7)
	vm.string_ops.setstringtbl(0x123)
	# The restart fixture's stack-plane fabrication (the sibling-suite
	# practice — the real setup path's allocation is #28's) and the restart
	# instruction sequence baked into the loaded image at SEQ.
	vm.state.stack.resize(vm.state.stacksize)
	for i in range(RESTART_BYTES.size()):
		vm.state.mem.mem[SEQ + i] = RESTART_BYTES[i]
	vm.state.pc = SEQ
	vm._execute_instruction()
	_check("decoded restart: no fatal raised", fatals.is_empty())
	_check("decoded restart: run continues (not a stop)", not vm.stopped)
	# Memory reset: back to origendmem with the gamefile image reloaded and
	# the heap deactivated.
	_check("restart: endmem back to origendmem",
			vm.state.endmem == vm.state.origendmem)
	_check("restart: memory plane back to origendmem size",
			vm.state.mem.mem.size() == 512)
	_check("restart: mutated RAM byte restored to the file image",
			vm.state.mem.mem[0x100] == 0)
	_check("restart: grown tail gone",
			vm.state.endmem <= vm.state.endgamefile
					or vm.state.mem.mem.size() <= 512)
	_check("restart: heap deactivated", vm.heap_ops.heap_get_start() == 0)
	# Register reset + the start-function re-entry (enter_function's
	# post-conditions for the fabricated 0xC0 start function at 0x40:
	# pc 0x43 — the address past the type byte and the locals-format list,
	# funcs.c 120 — frameptr 0, localsbase/valstackbase 12, stackptr 16 after
	# the pushed argument count, and the two frame-header fields 12 and 12).
	_check("restart: frameptr reset", vm.state.frameptr == 0)
	_check("restart: localsbase reset", vm.state.localsbase == 12)
	_check("restart: valstackbase reset", vm.state.valstackbase == 12)
	_check("restart: stackptr at the re-entered val stack",
			vm.state.stackptr == 16)
	_check("restart: pc at the entry address past the function header",
			vm.state.pc == 0x43)
	_check("restart: prevpc reset", vm.state.prevpc == 0)
	_check("restart: frame size header written (12 at frameptr)",
			_stk_word(vm, 0) == 12)
	_check("restart: locals-offset header written (12 at frameptr+4)",
			_stk_word(vm, 4) == 12)
	# The reset surfaces: iosys to (0, 0), string table to the retained
	# decoding-table address (origstringtable parity), and the RNG detstate
	# unchanged (no re-seed across restart, spec R-2).
	_check("restart: iosys reset to (0, 0)",
			vm.string_ops.getiosys() == [0, 0])
	_check("restart: string table reset to the story's table address",
			vm.string_ops.getstringtbl() == 0)
	post_detstate(vm, detstate, "decoded restart")
	if bad == 0:
		_run_direct_restart(story, detstate)


## The direct family surface: a fresh loaded fixture driven via
## control_ops.restart() (the same assertions scoped to the reset outcome).
func _run_direct_restart(story: PackedByteArray, base_detstate: Dictionary) -> void:
	var vm := _new_vm()
	_check("direct-restart fixture story loads", vm.load_story(story))
	vm.state.stack.resize(vm.state.stacksize)
	vm.rng.set_seed(0x7A5)
	vm.state.pc = 0x30
	var fam = vm.get("control_ops")
	_check("direct restart: family constructed", fam != null)
	if fam == null:
		return
	fam.restart()
	_check("direct restart: no fatal raised", fatals.is_empty())
	_check("direct restart: endmem back to origendmem",
			vm.state.endmem == vm.state.origendmem)
	_check("direct restart: pc at the entry address", vm.state.pc == 0x43)
	_check("direct restart: stackptr at the re-entered val stack",
			vm.state.stackptr == 16)
	post_detstate(vm, base_detstate, "direct restart")


func _stk_word(vm: GlulxeVM, addr: int) -> int:
	var s: PackedByteArray = vm.state.stack
	return (s[addr] << 24) | (s[addr + 1] << 16) | (s[addr + 2] << 8) | s[addr + 3]


## The RNG-unchanged assertion: the detstate captured after the fixture's
## reseed is compared after the restart drive (vm_restart performs no RNG
## call — the reference's only re-seed paths are interpreter start-up
## (main.c 54) and op_setrandom (exec.c 674), neither a restart effect).
func post_detstate(vm: GlulxeVM, expected: Dictionary, leg: String) -> void:
	var now: Dictionary = vm.rng.get_detstate()
	_check("%s: RNG detstate unchanged (no re-seed across restart)" % leg,
			now["table"] == expected["table"] and now["use_native"] == expected["use_native"])


func _initialize() -> void:
	_sc1_group()
	_quit_group()
	_verify_group()
	_restart_group()
	if bad == 0:
		print("control_ops_test OK (SC-1 structural + SC-2 behavioral)")
	else:
		printerr("control_ops_test FAILED: %d failing checks" % bad)
		quit(1)
		return
	quit(0)
