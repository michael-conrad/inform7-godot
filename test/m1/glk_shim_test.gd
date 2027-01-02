# GlkShim harness — inform7-godot#28 (M1 Integration: the minimal Glk slice —
# the headless output buffer + put_char 0x0080 / select 0x00C0 / exit 0x0001 +
# the stream-context pair window_open 0x0023 / set_window 0x002F, the 0x130
# op_glk dispatch route, and the #24 StringOps emission-seam wiring).
# Tier: pr-validation — per-spec tag: pr-validation-ig28 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/glk_shim_test.gd
# Behavior asserted (SC-1 + the R-1 amendment's stream-context pair):
#   - GlkShim exposes the buffer (drain-to-transcript accessor) and the six
#     surfaces; GlulxeVM constructs the shim at composition and registers 0x130
#     (the value row — the router applies the Store operand; exec.c 650-661
#     parity, the store unconditional: perform_glk's retval, 0 for void).
#   - Decoded 0x130 routes each selector: window_open returns the context id
#     and puts it live; set_window selects it; put_char lands the byte (& 0xFF)
#     in the buffer (and is a silent no-op with no established context —
#     cgstream.c 636-639 gli_currentstr NULL parity); select resolves on the
#     no-input run (the zero event: evtype_None 0 written into the 4-word
#     struct {type, win, val1, val2} — gi_dispa.c 992-996) and stores 0
#     (perform_glk's void retval); exit lands the terminal stop with the
#     Store operand never applied (glk_exit's noreturn parity, glk.h 206);
#     WrongArgNum parity ("Wrong number of arguments to Glk function.",
#     glkop.c) and unknown-selector parity ("Unknown Glk function.", glkop.c).
#   - The #24 seam: the composition's own string_ops carries the shim's buffer
#     methods as its emission callables — streamchar (iosys Glk) lands in the
#     buffer, the interim "headless output buffer pending" fatal is gone.
# Reference ground: .tools/ref-terp/src/glulxe/glkop.c (perform_glk 225-340,
# fast paths), exec.c 650-661 (op_glk), vm.c 260+ pop_arguments (the delivered
# CallOps.pop_arguments), cheapglk cgstream.c (636-639 gli_put_char /
# gli_currentstr 18/519, 1492 glk_put_char), cgmisc.c 80-99
# (gli_event_clearevent + the no-input branch), gi_dispa.c (selector IDs
# 195/207/230/247; select struct write 990-997), glk.h 83-92 (evtypes) and
# 206 (glk_exit noreturn) — never edited to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const GlkShim := preload("res://addons/glulxe_gd/glk/GlkShim.gd")

const SEL_EXIT := 0x0001
const SEL_WINDOW_OPEN := 0x0023
const SEL_SET_WINDOW := 0x002F
const SEL_PUT_CHAR := 0x0080
const SEL_SELECT := 0x00C0
const SEL_UNKNOWN := 0x1234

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
	fatals.clear()
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	return vm


## The fixture's stack args: the vm.c pop_arguments read shape — argv[0] is
## the window's topmost word (C: array[ix] = Stk4(stackptr + 4*((count-1)-ix)),
## vm.c 304-309 — the #21-precedent call route), so arg i lands at
## slot 4*((n-1)-i), and stackptr ends at 4*n.
func _push_args(vm: GlulxeVM, args: Array) -> void:
	var n := args.size()
	for i in range(n):
		var slot: int = 4 * ((n - 1) - i)
		var a: int = args[i]
		vm.state.stack[slot] = (a >> 24) & 0xFF
		vm.state.stack[slot + 1] = (a >> 16) & 0xFF
		vm.state.stack[slot + 2] = (a >> 8) & 0xFF
		vm.state.stack[slot + 3] = a & 0xFF
	vm.state.stackptr = 4 * n


func _stk_word_at(vm: GlulxeVM, addr: int) -> int:
	return (vm.state.stack[addr] << 24) | (vm.state.stack[addr + 1] << 16) \
			| (vm.state.stack[addr + 2] << 8) | vm.state.stack[addr + 3]


func _mem_word(vm: GlulxeVM, addr: int) -> int:
	return vm.state.mem.read4(addr)


## A decoded @glk stream (the operand.c grammar: the packed mode bytes come
## first — ceil(numops/2) = 2 bytes for the [load, load, store] row, low
## nibble = even-ix — then the operand values in order): two-byte 0x130
## opcode; mode bytes 0x33 (both Loads = 4-byte constants) + the store's
## mode nibble byte ([0x00] discard / [0x08] push / 0x0E + 4-byte address
## for direct memory); the selector-load, count-load, then the store's
## address bytes (memory mode only).
func _glk_stream(selector: int, count: int, store: Array = []) -> Array:
	var mode: int = store[0] if not store.is_empty() else 0x00
	var stream: Array = [0x81, 0x30, 0x33, mode]
	stream.append_array([(selector >> 24) & 0xFF, (selector >> 16) & 0xFF,
			(selector >> 8) & 0xFF, selector & 0xFF])
	stream.append_array([(count >> 24) & 0xFF, (count >> 16) & 0xFF,
			(count >> 8) & 0xFF, count & 0xFF])
	stream.append_array(store.slice(1))
	return stream


func _dispatch(vm: GlulxeVM, stream: Array) -> void:
	for i in range(stream.size()):
		vm.state.mem.mem[0x40 + i] = stream[i]
	vm.state.pc = 0x40
	fatals.clear()
	vm._execute_instruction()


## A fresh VM with the headless output context established through the
## decoded context pair (window_open 5 args -> set_window id), returning the
## VM. The pair's returns are asserted here (id 1; clean dispatch).
func _fab_ctx_vm() -> GlulxeVM:
	var vm := _fab_vm()
	_push_args(vm, [0, 0, 0, 3, 0xC9])  # window_open(0, 0, 0, 3, 201)
	_dispatch(vm, _glk_stream(SEL_WINDOW_OPEN, 5, [0x08]))
	_check("window_open returns the context id (nonzero, 1)",
			vm.state.stackptr == 4 and _stk_word_at(vm, 0) == 1)
	# set_window on the id: the pushed id is at stack[0..4), stackptr 4 —
	# exactly the stack shape the next @glk's arg pop reads (id as arg).
	_dispatch(vm, _glk_stream(SEL_SET_WINDOW, 1, [0x08]))
	_check("set_window dispatches clean (no fatal)", fatals.is_empty())
	return vm


func _initialize() -> void:
	# --- Structural (SC-1 + the R-1 amendment): the shim surfaces and the
	# composition wiring.
	var shim = GlkShim.new()
	_check("GlkShim is a RefCounted", shim is RefCounted)
	for method: String in ["put_char", "put_char_uni", "select", "exit",
			"window_open", "set_window", "drain"]:
		_check("surface present: %s" % method, shim.has_method(method))
	var drained: Variant = null
	if shim.has_method("drain"):
		drained = shim.drain()
	_check("the drain accessor returns a PackedByteArray", drained is PackedByteArray)

	var vm := _fab_vm()
	_check("GlulxeVM constructs glk (the composition wiring)", vm.glk != null)
	if vm.glk != null:
		_check("opcode 0x130 registered in families",
				vm.families.has(0x130) and not vm.store_families.has(0x130))
		_check("the shim's exit lands the composition's stop surface (the wiring)",
				vm.glk.exit_requested.is_connected(vm._on_control_done))
		_check("the #24 seam is wired to the shim's buffer methods (no interim fatal)",
				vm.string_ops.emit_char == Callable(vm.glk, "put_char")
				and vm.string_ops.emit_char_uni == Callable(vm.glk, "put_char_uni"))

	if bad != 0 or vm.glk == null:
		printerr("glk_shim_test.gd RED: %d failing check(s); the surfaces/wiring are absent" % bad)
		quit(1)
		return

	# --- Decoded 0x130: put_char with no established context — silent no-op
	# (cgstream.c 636-639 parity), the void retval 0 pushed through the router.
	var m1 := _fab_vm()
	_push_args(m1, [0x48])
	_dispatch(m1, _glk_stream(SEL_PUT_CHAR, 1, [0x08]))
	_check("put_char with no context writes nothing to the buffer",
			m1.glk.drain().is_empty())
	_check("put_char with no context pops the arg and stores the void retval 0",
			fatals.is_empty() and m1.state.stackptr == 4
			and _stk_word_at(m1, 0) == 0)

	# --- put_char after the context pair: the byte lands in the buffer
	# (& 0xFF masking), the void retval 0.
	var m3 := _fab_ctx_vm()
	_check("the set_window dispatch also cleared the arg and stored 0",
			m3.state.stackptr == 4 and _stk_word_at(m3, 0) == 0)
	_push_args(m3, [0x48])
	_dispatch(m3, _glk_stream(SEL_PUT_CHAR, 1, [0x08]))
	_check("put_char lands 'H' (0x48) in the buffer after the context pair",
			m3.glk.drain() == PackedByteArray([0x48]))
	# Masking: the arg's high bytes are discarded (glk_put_char(arglist[0] & 0xFF)).
	var m3b := _fab_ctx_vm()
	m3b.state.stack.fill(0)
	m3b.state.stackptr = 0
	_push_args(m3b, [0x2FF])
	_dispatch(m3b, _glk_stream(SEL_PUT_CHAR, 1, [0x08]))
	_check("put_char masks & 0xFF (0x2FF lands 0xFF)",
			m3b.glk.drain() == PackedByteArray([0xFF]))

	# --- select on the no-input run: resolves immediately with the zero event
	# written into the 4-word struct {type, win, val1, val2} and stores the
	# void retval 0 (cgmisc.c gli_event_clearevent; gi_dispa.c 990-997).
	var m4 := _fab_ctx_vm()
	var struct_addr := 0xC0
	m4.state.mem.write4(struct_addr, 0xDEADBEEF)
	m4.state.mem.write4(struct_addr + 4, 0x11)
	m4.state.mem.write4(struct_addr + 8, 0x22)
	m4.state.mem.write4(struct_addr + 12, 0x33)
	_push_args(m4, [struct_addr])
	_dispatch(m4, _glk_stream(SEL_SELECT, 1, [0x08]))
	_check("select resolves on the no-input run (no blocking, no fatal)",
			fatals.is_empty())
	_check("select writes the zero event into the struct {type, win, val1, val2}",
			_mem_word(m4, struct_addr) == 0 and _mem_word(m4, struct_addr + 4) == 0
			and _mem_word(m4, struct_addr + 8) == 0 and _mem_word(m4, struct_addr + 12) == 0)
	_check("select stores the void retval 0 (pushed through the router)",
			m4.state.stackptr == 4 and _stk_word_at(m4, 0) == 0)

	# --- exit: the terminal stop lands (glk_exit's noreturn parity) — the
	# Store operand is never applied (no push step after the pop of 0 args).
	var m5 := _fab_ctx_vm()
	m5.state.stack.fill(0)
	m5.state.stackptr = 0
	_dispatch(m5, _glk_stream(SEL_EXIT, 0, [0x08]))
	_check("exit lands the terminal stop (stopped; no further execution)",
			m5.stopped)
	_check("exit never applies the Store operand (no push step runs)",
			m5.state.stackptr == 0)

	# --- WrongArgNum parity: put_char with 2 args fatals verbatim.
	var m6 := _fab_ctx_vm()
	_push_args(m6, [0x48, 0x49])
	_dispatch(m6, _glk_stream(SEL_PUT_CHAR, 2, [0x08]))
	_check("put_char with 2 args fatals verbatim (WrongArgNum)",
			fatals.any(func(msg: String) -> bool:
				return str(msg).contains("Wrong number of arguments to Glk function.")))
	_check("WrongArgNum: the buffer stays empty", m6.glk.drain().is_empty())

	# --- Unknown-selector parity: an unknown function id fatals verbatim.
	var m7 := _fab_ctx_vm()
	_dispatch(m7, _glk_stream(SEL_UNKNOWN, 0, [0x08]))
	_check("an unknown selector fatals verbatim (Unknown Glk function.)",
			fatals.any(func(msg: String) -> bool:
				return str(msg).contains("Unknown Glk function.")))

	# --- The #24 seam end-to-end: the composition's own string_ops lands
	# streamchar output in the shim's buffer (crossing the StringOps->shim
	# boundary as one assertion).
	var m8 := _fab_ctx_vm()
	m8.glk.drain()
	m8.string_ops.setiosys(2, 0)
	m8.string_ops.streamchar(0x48)  # 'H'
	_check("the seam: streamchar lands 'H' in the shim's buffer (the wired composition)",
			m8.glk.drain() == PackedByteArray([0x48]))

	# --- Guards: the delivered families are untouched — op_add (0x10, #19)
	# still dispatches and stores; op_quit (0x120, #27) still lands the stop.
	var vg := _fab_vm()
	var code := [0x10, 0x11, 0x05, 0x07, 0x09, 0x80]
	for i in range(code.size()):
		vg.state.mem.mem[0x40 + i] = code[i]
	vg.state.pc = 0x40
	fatals.clear()
	_check("guard: delivered op_add row ran without fatal",
			vg._execute_instruction() and fatals.is_empty())
	_check("guard: op_add stored 16 to 0x80",
			[vg.state.mem.mem[0x80], vg.state.mem.mem[0x81],
			vg.state.mem.mem[0x82], vg.state.mem.mem[0x83]] == [0, 0, 0, 16])
	var vq := _fab_vm()
	_dispatch(vq, [0x120])
	_check("guard: delivered op_quit row still lands the stop", vq.stopped)

	if bad != 0:
		printerr("glk_shim_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("GlkShimTest: all assertions passed")
	quit(0)
