# Router harness — inform7-godot#18 SC-5/SC-6.
# Tier: pr-validation — per-spec tag: pr-validation-ig18 (code-specific change
# test for the M1 seams unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/router_test.gd
# Behavior asserted: the thin router (GlulxeVM._execute_instruction) decodes a
# synthetic instruction, fetches the operand-table Load values, dispatches to the
# registered family handler with exactly those values, and store_operand-s the
# returned value into the Store operand (memory write / stack push); and the RNG
# wiring (op_random/op_setrandom) reproduces the inform7-godot#11 reference
# sequence. Reference ground: .tools/ref-terp/src/glulxe/operand.c parse_operands
# (353-597), exec.c store dispatch + op_random (663-675) — never edited to make an
# assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")

var bad := 0
var fatals: Array = []


class StubFamily extends RefCounted:
	var last_loads: Array = []
	var calls: int = 0

	func add(loads: Array) -> int:
		calls += 1
		last_loads = loads.duplicate()
		var total: int = 0
		for v in loads:
			total += v
		return total


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


## Fabricate a VM whose memory carries the op_add L,L,S stream at 0x40:
##   [0x10, 0x11, 0x05, 0x07, 0x09, 0x80] — opcode, then mode bytes
##   0x11 (loads: one-byte constants), 0x05 (store: main-memory one-byte addr),
##   then const bytes 7, 9 and the store-addr byte 0x80. Stack plane resized.
func _fab_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(256)
	vm.state.stack.resize(0x100)
	vm.state.stacksize = 0x100
	vm.state.pc = 0x40
	var code := [0x10, 0x11, 0x05, 0x07, 0x09, 0x80]
	for i in range(code.size()):
		vm.state.mem.mem[0x40 + i] = code[i]
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


func _stk_word(vm: GlulxeVM, addr: int) -> int:
	return (vm.state.stack[addr] << 24) | (vm.state.stack[addr + 1] << 16) \
			| (vm.state.stack[addr + 2] << 8) | vm.state.stack[addr + 3]


func _put(vm: GlulxeVM, bytes: Array) -> void:
	for i in range(bytes.size()):
		vm.state.mem.mem[0x40 + i] = bytes[i]


func _initialize() -> void:
	# --- SC-5 leg 1: dispatch to the registered family with the fetched loads,
	# store the returned value into the Store operand (memory destination).
	var vm := _fab_vm()
	var stub := StubFamily.new()
	vm.register(0x10, Callable(stub, "add"))
	var ran: bool = vm._execute_instruction()
	_check("instruction ran without fatal", ran and fatals.is_empty())
	_check("family called once", stub.calls == 1)
	_check("family received the fetched Load values [7, 9]", stub.last_loads == [7, 9])
	var stored := [vm.state.mem.mem[0x80], vm.state.mem.mem[0x81], vm.state.mem.mem[0x82], vm.state.mem.mem[0x83]]
	_check("returned value store_operand-ed to memory 0x80 (16 big-endian)", stored == [0, 0, 0, 16])
	_check("pc advanced past the instruction (6 bytes)", vm.state.pc == 0x46)

	# --- SC-5 leg 2: Store destination mode 8 (push): the value lands on the stack.
	vm = _fab_vm()
	_put(vm, [0x10, 0x11, 0x08, 0x07, 0x09])
	vm.state.valstackbase = 0x80
	vm.state.stackptr = 0x80
	stub = StubFamily.new()
	vm.register(0x10, Callable(stub, "add"))
	vm._execute_instruction()
	_check("pushed value 16 at stackptr 0x80", _stk_word(vm, 0x80) == 16)
	_check("stackptr advanced by 4", vm.state.stackptr == 0x84)

	# --- SC-5 leg 3: unregistered opcode is fatal (no family handler). The
	# arithmetic family (inform7-godot#19) registers the 0x10 row in the delivered
	# composition, so the leg fabricates the state it tests — the harness-
	# controlled registry with the handler removed (its injected-handler
	# capability; inform7-godot#19 plan amendment, 2026-12-31).
	vm = _fab_vm()
	vm.families.erase(0x10)
	ran = vm._execute_instruction()
	_check("unregistered opcode stops the machine", ran == false and vm.stopped)
	_check("fatal surfaced with the opcode name", fatals.size() == 1 and str(fatals[0]).contains("00000010"))

	# --- SC-5 leg 4: Load mode 8 (pop) fetches from the stack plane.
	vm = _fab_vm()
	vm.state.valstackbase = 0x80
	vm.state.stackptr = 0x88
	var push_bytes := [0, 0, 0, 5, 0, 0, 0, 11]
	for i in range(8):
		vm.state.stack[0x80 + i] = push_bytes[i]
	# op_add (LLS) with load modes 8, 8 and store mode 5 into 0x90:
	# mode bytes 0x88, 0x05; stack pops fetch stackptr 0x84 (11) then 0x80 (5).
	_put(vm, [0x10, 0x88, 0x05, 0x90])
	stub = StubFamily.new()
	vm.register(0x10, Callable(stub, "add"))
	vm._execute_instruction()
	_check("pop loads fetched [11, 5] in order", stub.last_loads == [11, 5])
	_check("pop result stored at 0x90",
			[vm.state.mem.mem[0x90], vm.state.mem.mem[0x91], vm.state.mem.mem[0x92], vm.state.mem.mem[0x93]] == [0, 0, 0, 16])
	_check("pops returned stackptr to 0x80", vm.state.stackptr == 0x80)

	# --- SC-5 leg 5: multi-byte opcode encoding — op_random (0x110) reads as two
	# bytes (exec.c: first byte 0x81 → (0x81 & 0x7F) << 8 | 0x10 = 0x110). With
	# the RNG handler registered (I-7) the instruction executes cleanly (its load
	# fetches memory operand 0x07 and its value is discarded), consuming
	# opcode(2) + mode byte(1) + load addr(1).
	vm = _fab_vm()
	_put(vm, [0x81, 0x10])
	fatals.clear()
	ran = vm._execute_instruction()
	_check("two-byte opcode decoded and executed cleanly", ran and fatals.is_empty())
	_check("pc advanced past the encoded opcode's operand bytes", vm.state.pc == 0x44)

	# --- SC-6: RNG wiring — op_random (0x110, LS)/op_setrandom (0x111, L) dispatch
	# to GlulxRNG and reproduce the inform7-godot#11 reference sequence (seed 1).
	# Golden stream (extracted constants; same values as test/harness/rng_test.gd
	# seed 1 — never edited to make an assertion pass).
	const GOLDEN_SEED_1 := [
		0x443636e7, 0x4ce753de, 0xd9a8ad4a, 0x2550aade, 0xd5910424, 0x05f46eb6,
		0x7db5cafa, 0x28bf8c15, 0xef7f9583, 0x3dbb643c, 0x35cf826b, 0xf3bf9030,
		0xb5b27aae, 0x9085e8d7, 0xfb797a74, 0xe23f5105,
	]
	var vm_rng := _fab_vm()
	vm_rng.state.valstackbase = 0x80
	vm_rng.state.stackptr = 0x80
	# op_setrandom(1): two-byte encoded [0x81, 0x11], one Load operand mode 1
	# (one-byte constant 1), no store: mode byte 0x01.
	_put(vm_rng, [0x81, 0x11, 0x01, 0x01])
	vm_rng.state.pc = 0x40
	_check("op_setrandom ran", vm_rng._execute_instruction())
	_check("seed 1 taken (non-native)", vm_rng.rng.use_native == false)
	var draws: Array = []
	for i in range(16):
		# op_random(0): [0x81, 0x10] + mode byte 0x80 (load constant-zero mode 0
		# in the low nibble, store push mode 8 in the high nibble).
		_put(vm_rng, [0x81, 0x10, 0x80])
		vm_rng.state.pc = 0x40
		var okr: bool = vm_rng._execute_instruction()
		if not okr:
			break
		vm_rng.state.stackptr -= 4
		draws.append(_stk_word(vm_rng, 0x80))
	_check("op_random dispatches to GlulxRNG — 16 raw draws match seed-1 golden",
			draws == GOLDEN_SEED_1)
	# op_random(5) after a fresh seed: expected = golden[0] % 5.
	_put(vm_rng, [0x81, 0x11, 0x01, 0x01])
	vm_rng.state.pc = 0x40
	_check("reseed for the mod leg", vm_rng._execute_instruction())
	_put(vm_rng, [0x81, 0x10, 0x81, 0x05])
	vm_rng.state.pc = 0x40
	_check("op_random(5) ran with a Store push", vm_rng._execute_instruction())
	_check("op_random(5) == draw % 5", _stk_word(vm_rng, vm_rng.state.stackptr - 4) == (GOLDEN_SEED_1[0] % 5))
	# op_random(-5): one-byte constant 0xFB sign-extends to -5; expected = -(draw % 5).
	_put(vm_rng, [0x81, 0x11, 0x01, 0x01])
	vm_rng.state.pc = 0x40
	_check("reseed for the negative-mod leg", vm_rng._execute_instruction())
	_put(vm_rng, [0x81, 0x10, 0x81, 0xFB])
	vm_rng.state.pc = 0x40
	_check("op_random(-5) ran with a Store push", vm_rng._execute_instruction())
	var nw: int = _stk_word(vm_rng, vm_rng.state.stackptr - 4)
	var nw_expect: int = (-(GOLDEN_SEED_1[0] % 5)) & 0xFFFFFFFF
	_check("op_random(-5) equals -(draw mod 5) [observed 0x%08X, expected 0x%08X]" % [nw, nw_expect], nw == nw_expect)
	# op_setrandom(0) passes through native (the wiring never fixes seed 0):
	_put(vm_rng, [0x81, 0x11, 0x01, 0x00])
	vm_rng.state.pc = 0x40
	vm_rng._execute_instruction()
	_check("op_setrandom(0) passthrough -> native", vm_rng.rng.use_native == true)

	if bad != 0:
		printerr("router_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("RouterTest: all assertions passed")
	quit(0)
