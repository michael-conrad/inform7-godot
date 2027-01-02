# StringOps harness — inform7-godot#24 (M1 String family: streamchar 0x70/
# streamnum 0x71/streamstr 0x72/streamunichar 0x73 + getstringtbl 0x140/
# setstringtbl 0x141/getiosys 0x148/setiosys 0x149 + string.c's decoder).
# Tier: pr-validation — per-spec tag: pr-validation-ig24 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_ops_test.gd
# Behavior asserted (SC-1, item 1): vm/StringOps.gd exists as a RefCounted with
# the 8 opcode methods plus the decode entry points (stream_string/stream_num —
# the C names); the 8 rows are registered in the handler registry (every value
# row's Stores are router-applied — no store-class row in this family) and each
# dispatches to its family handler — never the unregistered-opcode fatal —
# with the family fatal signal reaching the router's shared fatal surface.
# Delivered families are untouched (0x10 add + 0x110 random + 0x171 mcopy
# guards). Sections carried forward by items 2-4 join the tag.
# Reference ground: .tools/ref-terp/src/glulxe/string.c (stream_string/stream_num/
# stream_get+set_table/stream_set_iosys), vm.c:199 (initial iosys 0/0) —
# never edited to make an assertion pass.

extends SceneTree

const GlulxeVM := preload("res://addons/glulxe_gd/vm/GlulxeVM.gd")
const StringOps := preload("res://addons/glulxe_gd/vm/StringOps.gd")

## The 8 opcode methods R-1 names, plus the decode machinery's entry points.
const METHODS := ["streamchar", "streamnum", "streamstr", "streamunichar",
	"getstringtbl", "setstringtbl", "getiosys", "setiosys"]
const DECODE_ENTRY := ["stream_string", "stream_num"]

## Row table: opcode → [method, stream bytes]. The 0x70-0x73 rows use the
## one-byte opcode form; the 0x140/0x141/0x148/0x149 rows use the two-byte
## form ([0x81, 0x40] → (0x81 & 0x7F) << 8 | 0x40 = 0x140 — the heap test's
## precedent). The operand mode-nibble bytes are 0x00 (constant-zero loads,
## discard stores) supplied implicitly by the fresh fixture's zeroed memory,
## so the streams carry only the opcode bytes. At the scaffold the
## instruction's only observable is which fatal surfaces.
const ROWS := {
	0x70: ["streamchar", [0x70]],
	0x71: ["streamnum", [0x71]],
	0x72: ["streamstr", [0x72]],
	0x73: ["streamunichar", [0x73]],
	0x140: ["getstringtbl", [0x81, 0x40]],
	0x141: ["setstringtbl", [0x81, 0x41]],
	0x148: ["getiosys", [0x81, 0x48]],
	0x149: ["setiosys", [0x81, 0x49]],
}

var bad := 0
var fatals: Array = []


func _check(what: String, cond: bool) -> void:
	if not cond:
		printerr("FAIL: %s" % what)
		bad += 1


func _fab_vm() -> GlulxeVM:
	var vm: GlulxeVM = GlulxeVM.new()
	vm.state.mem.mem.resize(256)
	# Load-path parity (the #23 fixture shape): endmem/origendmem = the
	# initial 256-byte memory.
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


## Big-endian 4-byte memory write (the GlulxMemory.write4 semantics, as bytes —
## the harness fabricates fixture bytes directly, the established harness form).
func _w4(vm: GlulxeVM, addr: int, val: int) -> void:
	vm.state.mem.mem[vm.state.mem.mask32(addr)] = (val >> 24) & 0xFF
	vm.state.mem.mem[vm.state.mem.mask32(addr + 1)] = (val >> 16) & 0xFF
	vm.state.mem.mem[vm.state.mem.mask32(addr + 2)] = (val >> 8) & 0xFF
	vm.state.mem.mem[vm.state.mem.mask32(addr + 3)] = val & 0xFF


func _w_str(vm: GlulxeVM, addr: int, bytes: Array) -> void:
	for i in range(bytes.size()):
		vm.state.mem.mem[addr + i] = bytes[i]


## A string-family fixture with captured emission callables: the DI test
## pattern (the ResizeFailsHeapOps precedent) — the family is unchanged; the
## captures live on the harness side. The replaced instance's fatal still
## routes to the harness's fatals ledger (the VM's interim instance — whose
## seam fatals on emission — is not used in the decode sections).
var cap_chars: Array = []
var cap_unis: Array = []


func _fab_string_vm() -> GlulxeVM:
	var vm := _fab_vm()
	# The decode sections fabricate tables up to 0x1E8 — the fixture memory
	# grows for them (the item-1/2 fixtures keep the 256-byte parity shape).
	vm.state.mem.mem.resize(0xC00)
	cap_chars.clear()
	cap_unis.clear()
	vm.string_ops = StringOps.new(vm.state,
			func(c: int) -> void: cap_chars.append(c),
			func(v: int) -> void: cap_unis.append(v))
	vm.string_ops.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	# The print-chain wiring (inform7-godot#37 item 2's contract): the chain's
	# stub/filter-function route rides the VM's injected calls surface —
	# re-wired here because the fixture replaces the VM's string_ops instance.
	vm.string_ops.calls = vm.calls
	return vm


## Table 1's builder: the fabricated decoding table + the 0xE1/'AB' string
## (stringtable 0x80, root 0x90, 'AB' at 0x20) — returns the fixture VM with
## the table already set (setstringtbl) in the pre-setiosys state.
## The banner bytes (SC-3's reference anchor, provenance in the section
## comment): the adopted sample story's banner first line, from the dated
## reference run (2027-01-01, command in the harness header comment).
func _banner_bytes() -> Array:
	var out: Array = []
	var b := "Disenchantment Bay".to_utf8_buffer()
	for i in range(b.size()):
		out.append(b[i])
	return out


## The banner tree builder: a table whose root bit0 -> a 0x03 C-string leaf
## carrying the banner line, bit1 -> the terminator; the 0xE1 string at 0x20
## (bits 0, 1 -> 0x02).
func _build_banner_tree(vm: GlulxeVM) -> void:
	var text: Array = _banner_bytes()
	_w4(vm, 0x80, 0x1C + text.size())
	_w4(vm, 0x84, 0)
	_w4(vm, 0x88, 0x90)
	_w_str(vm, 0x90, [0x00])
	_w4(vm, 0x91, 0xA0)
	_w4(vm, 0x95, 0xB4)
	var leaf: Array = [0x03]
	leaf.append_array(text)
	leaf.append(0)
	_w_str(vm, 0xA0, leaf)
	_w_str(vm, 0xB4, [0x01])
	_w_str(vm, 0x20, [0xE1, 0x02])
	vm.string_ops.setstringtbl(0x80)


func _build_tree_ab() -> GlulxeVM:
	var vm := _fab_string_vm()
	_w4(vm, 0x80, 0x1C)
	_w4(vm, 0x84, 0)
	_w4(vm, 0x88, 0x90)
	_w_str(vm, 0x90, [0x00])
	_w4(vm, 0x91, 0xA0)
	_w4(vm, 0x95, 0xA8)
	_w_str(vm, 0xA0, [0x02, 0x41])
	_w_str(vm, 0xA8, [0x00])
	_w4(vm, 0xA9, 0xB2)
	_w4(vm, 0xAD, 0xB8)
	_w_str(vm, 0xB2, [0x02, 0x42])
	_w_str(vm, 0xB8, [0x01])
	_w_str(vm, 0x20, [0xE1, 0x1A])
	vm.string_ops.setstringtbl(0x80)
	return vm


func _initialize() -> void:
	# --- Structural fact check (SC-1): RefCounted carrying the 8 opcode
	# methods plus the decode entry points.
	var ops = StringOps.new(null, func(_c: int) -> void: pass, func(_v: int) -> void: pass)
	_check("StringOps is a RefCounted", ops is RefCounted)
	for method: String in METHODS:
		_check("method present: %s" % method, ops.has_method(method))
	for entry: String in DECODE_ENTRY:
		_check("decode entry present: %s" % entry, ops.has_method(entry))

	# --- Router wiring (SC-1): the composition root constructs the family and
	# registers the 8 rows in the handler registry (every Store operand of the
	# family's value rows is router-applied — no store-class row).
	var vm := _fab_vm()
	_check("GlulxeVM constructs string_ops", vm.string_ops != null)
	for key: int in ROWS:
		_check("opcode %08X registered in families" % key, vm.families.has(key))
		_check("opcode %08X not in store_families" % key, not vm.store_families.has(key))

	# --- Dispatch (SC-1): every row reaches its family handler — the surfaced
	# fatal is never the unregistered-opcode fatal (at the scaffold the
	# family's unimplemented fatal surfaces; once a body lands, the row
	# completes cleanly — the invariant is "no Illegal-or-unimplemented").
	for key: int in ROWS:
		var v2 := _fab_vm()
		_dispatch(v2, ROWS[key][1])
		var reached: bool = not fatals.any(
				func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented"))
		_check("opcode %08X (%s) dispatched to its handler (no unregistered-opcode fatal)"
				% [key, ROWS[key][0]], reached)

	# --- Guard: delivered families untouched — op_add (0x10, from #19) still
	# dispatches and stores through the router, op_random (0x110, the #18 RNG
	# wiring) still dispatches, and op_mcopy (0x171, the #23 heap family) still
	# copies through its byte machine.
	var vg := _fab_vm()
	var code := [0x10, 0x11, 0x05, 0x07, 0x09, 0x80]
	for i in range(code.size()):
		vg.state.mem.mem[0x40 + i] = code[i]
	vg.state.pc = 0x40
	fatals.clear()
	_check("guard: delivered op_add row ran without fatal", vg._execute_instruction() and fatals.is_empty())
	_check("guard: op_add stored 16 to 0x80",
			[vg.state.mem.mem[0x80], vg.state.mem.mem[0x81], vg.state.mem.mem[0x82], vg.state.mem.mem[0x83]] == [0, 0, 0, 16])
	var vr := _fab_vm()
	_dispatch(vr, [0x81, 0x10, 0x80])
	_check("guard: delivered op_random row ran without fatal", not fatals.any(
			func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented")))
	var vmc := _fab_vm()
	_dispatch(vmc, [0x81, 0x71, 0x11, 0x01, 0x04, 0x10, 0x12])
	_check("guard: delivered op_mcopy row ran without fatal", not fatals.any(
			func(msg: String) -> bool: return str(msg).contains("Illegal or unimplemented")))

	# --- SC-4 (item 2): the get/set pairs — stringtbl + iosys. Reference
	# ground: string.c stream_get/set_table (673-712), stream_get/set_iosys
	# (50-98), vm.c:199 (initial 0/0 — a fresh machine reads (0, 0) before
	# any setiosys). Verbatim forcing: unknown mode -> the no-op arm's (0, 0);
	# None/Glk force rock 0; Filter keeps its rock. Every value row round-trips
	# through the router (push-store 0x08 mode — the malloc-row precedent).
	var m2 := _fab_vm()
	var so = m2.string_ops

	_check(" getiosys on a fresh machine reads (0, 0) — vm.c:199",
			so.getiosys() == [0, 0])
	_dispatch(m2, [0x81, 0x48, 0x88])
	_check(" decoded 0x148: two values pushed (mode, rock) — the SS row",
			m2.state.stackptr == 8 and _stk_word_at(m2, 0) == 0
			and _stk_word_at(m2, 4) == 0)

	so.setstringtbl(0x1234)
	_check(" setstringtbl sets state.stringtable", m2.state.stringtable == 0x1234)
	_check(" getstringtbl returns it", so.getstringtbl() == 0x1234)
	m2 = _fab_vm()
	_dispatch(m2, [0x81, 0x41, 0x03, 0x00, 0x00, 0x12, 0x34])
	_check(" decoded 0x141: the fabricated address stored",
			m2.state.stringtable == 0x1234)
	_dispatch(m2, [0x81, 0x40, 0x08])
	_check(" decoded 0x140: the address pushed through the router",
			m2.state.stackptr == 4 and _stk_word_at(m2, 0) == 0x1234)

	m2 = _fab_vm()
	var so2 = m2.string_ops
	so2.setiosys(2, 5)
	_check(" setiosys(2, 5) forces the Glk rock to 0 — (2, 0) read back",
			so2.getiosys() == [2, 0])
	so2.setiosys(1, 77)
	_check(" setiosys(1, 77) keeps the Filter rock — (1, 77) read back",
			so2.getiosys() == [1, 77])
	so2.setiosys(9, 3)
	_check(" setiosys(9, 3): unknown mode -> the no-op arm — (0, 0) read back",
			so2.getiosys() == [0, 0])
	m2 = _fab_vm()
	_dispatch(m2, [0x81, 0x49, 0x33, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x4D])
	_check(" decoded 0x148 after setiosys(1, 77): the Filter pair read back",
			m2.string_ops.getiosys() == [1, 77])
	_dispatch(m2, [0x81, 0x48, 0x88])
	_check(" decoded 0x148: the two values pushed in operand order",
			m2.state.stackptr == 8 and _stk_word_at(m2, 0) == 1
			and _stk_word_at(m2, 4) == 77)

	# --- SC-2 (item 3): the decode machinery — the E1 tree walk (the plain
	# branch: decode-on-demand, landmine #3), leaf-level table expansion
	# (0x03/0x05 leaves), and the E0/E2 byte-expansion forms. Reference
	# ground: string.c 203-671, plain arm 423-592; the verbatim fatal texts
	# at 211 ("null address"), 429-430 ("no table set"), 580/601, 650/653.
	# Table 1 ("tree walk"): root bit0 -> leaf-'A', bit1 -> inner;
	# inner bit0 -> leaf-'B', bit1 -> terminator — both branch directions
	# land at both nodes. Bit stream after 0xE1: A=0, B=1-0, EOS=1-1 → 0x1A
	# (LSB-first consumption, string.c 441-454).
	var m3 := _build_tree_ab()

	m3.string_ops.setiosys(2, 0)
	_dispatch(m3, [0x72, 0x03, 0x00, 0x00, 0x00, 0x20])
	_check(" E1 tree walk (char leaves) decodes 'AB' byte-identically",
			cap_chars == [0x41, 0x42])
	_check(" E1 walk both branch directions landed (the fabricated table)",
			m3.string_ops.getiosys() == [2, 0] and fatals.is_empty())

	# Table 2 ("table lookup" — the 0x03 C-string leaf): stringtable 0x120,
	# root bit0 -> the 'Hi' C-string leaf, bit1 -> terminator; bits 0,1 → 0x02.
	var m3b := _fab_string_vm()
	_w4(m3b, 0x120, 0x20)
	_w4(m3b, 0x124, 0)
	_w4(m3b, 0x128, 0x130)
	_w_str(m3b, 0x130, [0x00])
	_w4(m3b, 0x131, 0x140)
	_w4(m3b, 0x135, 0x150)
	_w_str(m3b, 0x140, [0x03, 0x48, 0x69, 0x00])
	_w_str(m3b, 0x150, [0x01])
	_w_str(m3b, 0x22, [0xE1, 0x02])
	m3b.string_ops.setstringtbl(0x120)
	m3b.string_ops.setiosys(2, 0)
	_dispatch(m3b, [0x72, 0x03, 0x00, 0x00, 0x00, 0x22])
	_check(" E1 0x03 leaf expansion 'Hi' byte-identical",
			cap_chars == [0x48, 0x69])

	# Table 3 (the 0x05 unicode-string leaf): root bit0 -> the 0x263A leaf,
	# bit1 -> terminator; bits 0,1 → 0x02.
	var m3c := _fab_string_vm()
	_w4(m3c, 0x180, 0x24)
	_w4(m3c, 0x184, 0)
	_w4(m3c, 0x188, 0x190)
	_w_str(m3c, 0x190, [0x00])
	_w4(m3c, 0x191, 0x1A0)
	_w4(m3c, 0x195, 0x1B0)
	_w_str(m3c, 0x1A0, [0x05])
	_w4(m3c, 0x1A1, 0x263A)
	_w4(m3c, 0x1A5, 0)
	_w_str(m3c, 0x1B0, [0x01])
	_w_str(m3c, 0x24, [0xE1, 0x02])
	m3c.string_ops.setstringtbl(0x180)
	m3c.string_ops.setiosys(2, 0)
	_dispatch(m3c, [0x72, 0x03, 0x00, 0x00, 0x00, 0x24])
	_check(" E1 0x05 leaf delivers the full unicode codepoint (0x263A)",
			cap_unis == [0x263A] and cap_chars.is_empty())

	# E2 unicode byte-expansion: the marker byte sits at the address (string.c
	# 216-221 — `type == 0xE2` is the one-byte marker; `addr += 4` skips the
	# three spec padding bytes), then zero-terminated 32-bit codepoints.
	var m3d := _fab_string_vm()
	m3d.string_ops.setiosys(2, 0)
	_w_str(m3d, 0x26, [0xE2])
	_w4(m3d, 0x2A, 0x263A)
	_w4(m3d, 0x2E, 0)
	_dispatch(m3d, [0x72, 0x03, 0x00, 0x00, 0x00, 0x26])
	_check(" E2 unicode expansion delivers the full codepoint (0x263A)",
			cap_unis == [0x263A] and cap_chars.is_empty())
	m3d = _fab_string_vm()
	m3d.string_ops.setiosys(2, 0)
	_w_str(m3d, 0x2E, [0xE0, 0x41, 0x42, 0x00])
	_dispatch(m3d, [0x72, 0x03, 0x00, 0x00, 0x00, 0x2E])
	_check(" E0 unencoded expansion 'AB' byte-identical",
			cap_chars == [0x41, 0x42])

	# Verbatim error cases: no set table; unknown type; non-string; null addr.
	var m3e := _fab_string_vm()
	_w_str(m3e, 0x20, [0xE1, 0x1A])
	_dispatch(m3e, [0x72, 0x03, 0x00, 0x00, 0x00, 0x20])
	_check(" E1 with no set table fatals verbatim ('with no table set.')",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("with no table set.")))
	_check(" E1 with no set table emits nothing", cap_chars.is_empty() and cap_unis.is_empty())
	m3e = _fab_string_vm()
	m3e.string_ops.setiosys(2, 0)
	_w_str(m3e, 0x30, [0xE3, 0x01])
	_dispatch(m3e, [0x72, 0x03, 0x00, 0x00, 0x00, 0x30])
	_check(" unknown string type fatals verbatim",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("unknown type of string")))
	m3e = _fab_string_vm()
	m3e.string_ops.setiosys(2, 0)
	_w_str(m3e, 0x32, [0x41, 0x00])
	_dispatch(m3e, [0x72, 0x03, 0x00, 0x00, 0x00, 0x32])
	_check(" non-string type fatals verbatim",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("Attempt to print non-string")))
	m3e = _fab_string_vm()
	m3e.string_ops.setiosys(2, 0)
	m3e.string_ops.stream_string(0, 0, 0)
	_check(" null-address fatals verbatim",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("null address")))

	# The delivered indirect-reference arms (inform7-godot#37 item 3 — the
	# D-1-marker assertion amended per the test-contract currency): the 0x09
	# leaf's deref chain resolves to a null-address object whose type byte
	# is neither string nor function — the unknown-object fatal (string.c
	# 580), never a silently invented continuation.
	var m3f := _fab_string_vm()
	_w4(m3f, 0x1C0, 0x18)
	_w4(m3f, 0x1C4, 0)
	_w4(m3f, 0x1C8, 0x1D0)
	_w_str(m3f, 0x1D0, [0x00])
	_w4(m3f, 0x1D1, 0x1E0)
	_w4(m3f, 0x1D5, 0x1E8)
	_w_str(m3f, 0x1E0, [0x09])
	_w4(m3f, 0x1E1, 0)
	_w_str(m3f, 0x1E8, [0x01])
	_w_str(m3f, 0x36, [0xE1, 0x02])
	m3f.string_ops.setstringtbl(0x1C0)
	m3f.string_ops.setiosys(2, 0)
	_dispatch(m3f, [0x72, 0x03, 0x00, 0x00, 0x00, 0x36])
	_check(" E1 indirect-reference leaf: null-object otype fatals verbatim (0x37 item 3)",
			fatals.any(func(msg: String) -> bool: return str(msg).contains("Unknown object while decoding string indirect reference")))

	# None mode: the walk runs (the walk's only observable is silence —
	# zero emitted chars, zero fatals) — the absence-observing disposition.
	var m3g := _build_tree_ab()
	_dispatch(m3g, [0x72, 0x03, 0x00, 0x00, 0x00, 0x20])
	_check(" None mode: the walk runs with zero emission and zero fatals",
			fatals.is_empty() and cap_chars.is_empty() and cap_unis.is_empty())

	# --- SC-3 (item 4): the four stream opcodes' emission. Reference ground:
	# string.c stream_num 129-195 (digit buffer, '-' appended, reversed Glk
	# emission from the buffer top), the char/unichar handler split (89-127),
	# and the banner ground truth: the dated reference run (2027-01-01,
	# .tools/ref-terp/bin/glulxe dev/builds/disenchantment-bay.ulx < /dev/null)
	# — the game's banner text bytes (the cheapglk library preamble excluded).
	# The fabricated tree encodes the banner's first line; byte equality is
	# the family-level assert (the composed end-to-end transcript diff is #28's
	# SC-3 gate).
	var m4 := _fab_string_vm()
	_build_banner_tree(m4)
	m4.string_ops.setiosys(2, 0)
	_dispatch(m4, [0x72, 0x03, 0x00, 0x00, 0x00, 0x20])
	_check(" banner round-trip: streamstr emits the reference transcript's banner bytes",
			cap_chars == _banner_bytes())

	var mc := _fab_string_vm()
	mc.string_ops.setiosys(2, 0)
	mc.string_ops.streamchar(0x48)
	_check(" streamchar emits 'H' through the seam", cap_chars == [0x48])
	mc = _fab_string_vm()
	mc.string_ops.setiosys(2, 0)
	mc.string_ops.streamnum(42)
	_check(" streamnum emits \"42\"", cap_chars == [0x34, 0x32])
	mc = _fab_string_vm()
	mc.string_ops.setiosys(2, 0)
	mc.string_ops.streamnum(-7)
	_check(" streamnum emits \"-7\"", cap_chars == [0x2D, 0x37])
	mc = _fab_string_vm()
	mc.string_ops.setiosys(2, 0)
	mc.string_ops.streamnum(0)
	_check(" streamnum emits \"0\" (the zero case, verbatim)",
			cap_chars == [0x30])
	var md := _fab_string_vm()
	md.string_ops.setiosys(2, 0)
	md.state.mem.mem[0x40] = 0x71
	md.state.mem.mem[0x41] = 0x03
	md.state.mem.mem[0x42] = 0xFF
	md.state.mem.mem[0x43] = 0xFF
	md.state.mem.mem[0x44] = 0xFF
	md.state.mem.mem[0x45] = 0xF9
	md.state.pc = 0x40
	fatals.clear()
	md._execute_instruction()
	_check(" decoded 0x71 with the unsigned -7 constant emits \"-7\"",
			cap_chars == [0x2D, 0x37])
	md = _fab_string_vm()
	md.string_ops.setiosys(2, 0)
	md.state.mem.mem[0x50] = 0x73
	md.state.mem.mem[0x51] = 0x03
	_w4(md, 0x52, 0x263A)
	md.state.pc = 0x50
	fatals.clear()
	md._execute_instruction()
	_check(" decoded 0x73 delivers the full codepoint to the seam",
			cap_unis == [0x263A] and cap_chars.is_empty())
	md.string_ops.streamunichar(0x41)
	_check(" streamunichar(0x41) delivers 'A' to the seam",
			cap_unis == [0x263A, 0x41])

	# None mode: all four stream opcodes emit nothing (the no-op/disabled
	# handlers; streamstr's walk silence is item 3's m3g case) — zero caps,
	# zero fatals on a fresh machine (iosys (0, 0) by construction).
	var mn := _fab_string_vm()
	_dispatch(mn, [0x70, 0x00])
	_check(" None mode: streamchar emits nothing, no fatal",
			fatals.is_empty() and cap_chars.is_empty())
	var mn2 := _fab_string_vm()
	_dispatch(mn2, [0x71, 0x00])
	_check(" None mode: streamnum emits nothing, no fatal",
			fatals.is_empty() and cap_chars.is_empty())
	var mn3 := _fab_string_vm()
	_w_str(mn3, 0x20, [0xE1, 0x1A])
	mn3.string_ops.setstringtbl(0x80)
	_dispatch(mn3, [0x73, 0x00])
	_check(" None mode: streamunichar emits nothing, no fatal",
			fatals.is_empty() and cap_unis.is_empty())

	# Filter mode: the delivered print chains (inform7-godot#37 item 2 — the
	# D-1 deferral's completion, amending this file's D-1-marker sections
	# against the delivered behavior): the filio route pushes the stub and
	# enters the filter function — a fabricated ret-only filter at 0x48 has
	# its frame entered on the first dispatch (pc = the filter's body after
	# enter_function's locals walk: filter addr + 3), zero pending fatals.
	var mf := _fab_string_vm()
	_w_str(mf, 0x48, [0xC0, 0x00, 0x00])
	mf.string_ops.setiosys(1, 0x48)
	_dispatch(mf, [0x70, 0x00])
	_check(" Filter mode: streamchar routes the filter function (0x37 chain)",
			fatals.is_empty() and mf.state.pc == 0x4B)
	mf = _fab_string_vm()
	_w_str(mf, 0x48, [0xC0, 0x00, 0x00])
	mf.string_ops.setiosys(1, 0x48)
	_dispatch(mf, [0x71, 0x00])
	_check(" Filter mode: streamnum routes the filter function (0x37 chain)",
			fatals.is_empty() and mf.state.pc == 0x4B)
	mf = _fab_string_vm()
	_w_str(mf, 0x48, [0xC0, 0x00, 0x00])
	mf.string_ops.setiosys(1, 0x48)
	mf.string_ops.streamunichar(0x41)
	_check(" Filter mode: streamunichar routes the filter function (0x37 chain)",
			fatals.is_empty() and mf.state.pc == 0x4B)

	if bad != 0:
		printerr("string_ops_test.gd: %d assertion(s) failed" % bad)
		quit(1)
		return
	print("StringOpsTest: all assertions passed")
	quit(0)
