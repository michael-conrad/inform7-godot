class_name StringOps
extends RefCounted
## The string.c port's class home (inform7-godot#17 Stream output +
## stringtbl/iosys rows — the M1 String family, inform7-godot#24). The 8
## opcode methods plus the decode machinery: stream.c's stream_string/stream_num
## decode-on-demand (landmine #3 — no tablecache; the cache is perf-only, M7).
##
## Verbatim reference ground (.tools/ref-terp/src/glulxe/, string.c — read in
## full in the #24 cycle):
##   stream_get_iosys/stream_set_iosys  — string.c 50-98; vm.c:199 initializes
##                                        the pair to (0, 0) at startup.
##   stream_num                         — string.c 129-195.
##   stream_string                      — string.c 203-671 (the
##                                        tablecache_valid == FALSE plain
##                                        branch, 423-592, is the landing
##                                        path; decode-on-demand).
##   stream_get_table/stream_set_table  — string.c 673-712 (the cache work is
##                                        not ported; set is a no-op when the
##                                        address is unchanged, 686-687).
## `stringtable` lives on MachineState (the glulxe.h global's delivered home —
## the port-notes "Global state -> one class" list); the iosys pair is a
## string.c static, so it is family-private here.
##
## Emission seam (spec KDD #2 realized): the Glk arm's glk_put_char /
## glkio_unichar_han_ptr call sites emit through the two injected callables —
## `emit_char` and `emit_char_uni`. The composition root injects interim
## callables that surface the shared fatal ("headless output buffer pending,
## inform7-godot#28"); the Integration record (#28) replaces them by wiring
## the shim's real buffer methods (its spec R-1). No bespoke output path.
##
## The string-on-string print chains (string.c's iosys_Filter function
## printing, the E1 indirect-reference leaves 0x08-0x0B, funcs.c's
## pop_callstub_string) are pending machinery (D-1 in the plan): those paths
## surface the fatal naming the pending surface — the CallOps pending-string
## fatal precedent — never a silently invented path.
##
## Fatal conditions surface as the fatal signal (the C fatal_error analogue;
## StoreTarget/ArithmeticOps/CallOps precedent) — the composition root
## connects it.

signal fatal(message: String)

const MachineState = preload("res://addons/glulxe_gd/vm/MachineState.gd")

## The I/O-system modes (string.c 12-14; Glulx spec §7.5.3.1).
const IOSYS_NONE := 0
const IOSYS_FILTER := 1
const IOSYS_GLK := 2

var state: MachineState = null

## The string.c statics (string.c 9-10). vm.c:199 initializes the pair to
## (0, 0) at startup — the reference's initial silent-output state.
var iosys_mode: int = 0
var iosys_rock: int = 0

## The emission seam (see the class doc): injected, never constructed here.
var emit_char: Callable = Callable()
var emit_char_uni: Callable = Callable()


func _init(p_state: MachineState = null, p_emit_char: Callable = Callable(),
		p_emit_char_uni: Callable = Callable()) -> void:
	state = p_state
	emit_char = p_emit_char
	emit_char_uni = p_emit_char_uni
	# vm.c:199 — stream_set_iosys(0, 0) at startup: the reference's initial
	# silent-output state, recorded here in the family's own record.


## The family's fatal forwarder (the C fatal_error analogue; the composition
## root connects the signal to the shared fatal surface).
func _fam_fatal(message: String) -> void:
	push_error(message)
	fatal.emit(message)


func streamchar(ch: int) -> void:
	# string.c's stream_char_handler split (89-127): Glk -> glk_put_char
	# through the seam (the byte door — the C's unsigned char parameter);
	# Filter -> the pending D-1 print chain (the reference enters the filter
	# function); None -> the no-op handler, verbatim silence.
	_emit_glk_char(ch & 0xFF)


func streamnum(val: int) -> void:
	# string.c's stream_num(val, inmiddle, charnum) 129-195, at the opcode's
	# whole-number entry (inmiddle 0, charnum 0). The signed-32 view of the
	# masked operand (exec.c's glsi32); the digit buffer builds low-order
	# first, '-' appended for negatives, and the Glk emission runs from the
	# buffer's top (`ix -= charnum` with charnum 0 — string.c 163-169).
	stream_num(val)


func streamunichar(ch: int) -> void:
	# string.c's stream_unichar_handler split (115-127): Glk -> the unicode
	# handler (glkio_unichar_han_ptr = glk_put_char_uni — the GLK_MODULE_UNICODE
	# present route; the no-Unicode shim fallback's "?" mapping is below the
	# seam, #28's buffer layer, D-4); Filter -> the pending D-1 chain; None ->
	# verbatim silence.
	_emit_glk_unichar(ch)


func streamstr(addr: int) -> void:
	# stream.c op_streamstr's landing: the whole-string decode entry
	# (inmiddle 0, bitnum 0). Landed with item 3's decode machinery (the
	# re-evaluation pass, 2027-01-01); the banner coverage rides item 4.
	stream_string(addr, 0, 0)


func getstringtbl() -> int:
	# stream.c stream_get_table (676-679): return stringtable.
	return state.stringtable


func setstringtbl(addr: int) -> void:
	# stream.c stream_set_table (684-712), minus the cache work (landmine #3 —
	# decode-on-demand): an unchanged address is a no-op (686-687); the new
	# address takes, and the stringtable is the glulxe.h global's delivered
	# home on MachineState. No cache build — the walk consults the table
	# on demand (item 3's landing path).
	addr = state.mem.mask32(addr)
	if state.stringtable == addr:
		return
	state.stringtable = addr


func getiosys() -> Array:
	# stream.c stream_get_iosys (50-54): the pair (mode, rock) — the router
	# applies both SS Stores across the returned two-element value list.
	return [iosys_mode, iosys_rock]


func setiosys(mode: int, rock: int) -> void:
	# stream.c stream_set_iosys (72-98), verbatim: an unknown mode becomes 0
	# and shares the iosys_None arm; None and Glk force rock = 0 (78-79, 91);
	# Filter keeps its rock. The handler-pointer work in the C is this port's
	# emission mode split, applied at the stream paths (items 3-4): the Glk
	# arm emits through the injected seam; the Filter arm's print chain is
	# the pending D-1 machinery — its stream paths fatal, never emit.
	mode = state.mem.mask32(mode)
	rock = state.mem.mask32(rock)
	if mode != IOSYS_NONE and mode != IOSYS_FILTER and mode != IOSYS_GLK:
		mode = IOSYS_NONE
	match mode:
		IOSYS_FILTER:
			iosys_rock = rock
		_:
			iosys_rock = 0
	iosys_mode = mode


## The stream.c stream_string entry (string.c 203-671) — the decode machinery's
## anchor; the plain branch (the tablecache-ineligible arm, 423-592; and the
## E0/E2 arms) is this port's landing path, decode-on-demand (landmine #3 —
## no tablecache): decode-on-demand is simpler and correct; the cache is
## perf-only (M7).
func stream_string(addr: int, inmiddle: int, bitnum: int) -> void:
	if addr == 0:
		_fam_fatal("Called stream_string with null address.")
		return
	# inmiddle carries the string-restart entries (the substring continuation
	# and Filter arms) — the pending D-1 print-chain machinery; a nonzero
	# entry fatals naming the surface, never continuing a silently invented
	# restart (the CallOps pending-string precedent).
	if inmiddle != 0:
		_fam_fatal("StringOps: the string-restart (in-middle) machinery is pending, inform7-godot#24 D-1")
		return
	var type := state.mem.read1(addr)
	if type == 0xE2:
		addr += 4
	else:
		addr += 1
	# bitnum is 0 at the whole-string entry; the nonzero restarts are D-1.
	if type == 0xE1:
		_decode_compressed(addr, bitnum)
	elif type == 0xE0:
		_decode_unencoded(addr)
	elif type == 0xE2:
		_decode_unicode(addr)
	elif type >= 0xE0 and type <= 0xFF:
		_fam_fatal("Attempt to print unknown type of string.")
	else:
		_fam_fatal("Attempt to print non-string.")


## The E1 compressed walk — string.c's plain arm 423-592, verbatim: the walk
## consults the decoding table on demand (no buildcache); `byte` is the
## current bit-bearing byte, consumed LSB-first within the 0x00 arm
## (441-454); char/unichar leaves re-read the root after each leaf
## (475, 493, 500, 522).
func _decode_compressed(addr: int, bitnum: int) -> void:
	if state.stringtable == 0:
		_fam_fatal("Attempted to print a compressed string with no table set.")
		return
	var node := state.mem.read4(state.stringtable + 8)
	var byte := state.mem.read1(addr)
	var bitn := bitnum
	if bitn != 0:
		byte >>= bitn
	var done := false
	while not done:
		var nodetype := state.mem.read1(node)
		node += 1
		match nodetype:
			0x00:
				if (byte & 1) != 0:
					node = state.mem.read4(node + 4)
				else:
					node = state.mem.read4(node + 0)
				if bitn == 7:
					bitn = 0
					addr += 1
					byte = state.mem.read1(addr)
				else:
					bitn += 1
					byte >>= 1
			0x01:
				done = true
			0x02:
				_emit_glk_char(state.mem.read1(node))
				node = state.mem.read4(state.stringtable + 8)
			0x04:
				_emit_glk_unichar(state.mem.read4(node))
				node = state.mem.read4(state.stringtable + 8)
			0x03:
				while true:
					var ch := state.mem.read1(node)
					if ch == 0:
						break
					_emit_glk_char(ch)
					node += 1
				node = state.mem.read4(state.stringtable + 8)
			0x05:
				while true:
					var uch := state.mem.read4(node)
					if uch == 0:
						break
					_emit_glk_unichar(uch)
					node += 4
				node = state.mem.read4(state.stringtable + 8)
			0x08, 0x09, 0x0A, 0x0B:
				# The indirect-reference leaves (the substring/function-call
				# continuation, string.c 541-582) — the pending D-1
				# print-chain machinery: fatal naming the surface, never a
				# silently invented continuation.
				_fam_fatal("StringOps: the indirect-reference/print-chain machinery is pending, inform7-godot#24 D-1")
				done = true
			_:
				_fam_fatal("Unknown entity in string decoding.")
				done = true


## The E0 unencoded arm (string.c 594-620): Glk mode walks the zero-terminated
## byte string and emits (599-604); the other modes do nothing (the
## default-less C switch — None silence is verbatim).
func _decode_unencoded(addr: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			while true:
				var ch := state.mem.read1(addr)
				addr += 1
				if ch == 0:
					break
				_emit_glk_char(ch)
		IOSYS_FILTER:
			_fam_fatal("StringOps: the Filter print chain is pending, inform7-godot#24 D-1")
		_:
			pass


## The E2 unicode arm (string.c 622-647): zero-terminated 32-bit codepoints.
func _decode_unicode(addr: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			while true:
				var ival := state.mem.read4(addr)
				addr += 4
				if ival == 0:
					break
				_emit_glk_unichar(ival)
		IOSYS_FILTER:
			_fam_fatal("StringOps: the Filter print chain is pending, inform7-godot#24 D-1")
		_:
			pass


## The leaf emission split (the handler-pointer work in string.c's
## cache/plain paths): Glk mode routes through the injected seam; the Filter
## arm is the pending D-1 print chain — fatal, never emit; None silence.
func _emit_glk_char(ch: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			emit_char.call(ch)
		IOSYS_FILTER:
			_fam_fatal("StringOps: the Filter print chain is pending, inform7-godot#24 D-1")
		_:
			pass


func _emit_glk_unichar(ival: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			emit_char_uni.call(ival)
		IOSYS_FILTER:
			_fam_fatal("StringOps: the Filter print chain is pending, inform7-godot#24 D-1")
		_:
			pass


## The stream.c stream_num entry (string.c 132-195) — the number-format path
## (inmiddle/charnum are opcode-level 0 this cycle; the string-restart arms
## the C's stub path carries are the pending D-1 machinery). Verbatim:
## val == 0 -> '0'; otherwise the digit buffer builds low-order first with
## '-' appended for negatives (the signed-32 view of the masked operand);
## the Glk emission runs from the buffer's top (`ix -= charnum` — charnum 0
## at the opcode entry, 163-169); None emits nothing (the C's default arm).
func stream_num(val: int) -> void:
	var sval: int = val & 0xFFFFFFFF
	if sval >= 0x80000000:
		sval -= 0x100000000
	var buf: Array = []
	if sval == 0:
		buf.append(0x30)
	else:
		var ival: int = -sval if sval < 0 else sval
		while ival != 0:
			buf.append((ival % 10) + 0x30)
			ival /= 10
		if sval < 0:
			buf.append(0x2D)
	match iosys_mode:
		IOSYS_GLK:
			for i in range(buf.size()):
				emit_char.call(buf[buf.size() - 1 - i] & 0xFF)
		IOSYS_FILTER:
			_fam_fatal("StringOps: the Filter print chain is pending, inform7-godot#24 D-1")
		_:
			pass
