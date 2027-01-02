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
##   stream_string                      — string.c 203-670 (the
##                                        tablecache_valid == FALSE plain
##                                        branch, 423-592, is the landing
##                                        path; decode-on-demand; the
##                                        Filter-mode print chains deliver
##                                        with inform7-godot#37).
##   stream_num                         — string.c 129-195 (the Filter-mode
##                                        restart chain, inform7-godot#37).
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
## pop_callstub_string) are delivered machinery (inform7-godot#37, the D-1
## deferral's completion): the Filter-mode arms route the filter function
## through the injected `calls` owner (CallOps), the walk restarts through
## pop_callstub_string's (addr, bitnum) pair, and the string-on-string fatal
## (string.c 193) surfaces verbatim; the 0x08-0x0B leaf arms land with the
## item-3 section.
##
## Fatal conditions surface as the fatal signal (the C fatal_error analogue;
## StoreTarget/ArithmeticOps/CallOps precedent) — the composition root
## connects it.

signal fatal(message: String)

const CallOps := preload("res://addons/glulxe_gd/vm/CallOps.gd")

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

## The funcs.c class home (CallOps), injected post-construction by the
## composition root (typed — StringOps preloads CallOps; no cycle, since
## CallOps reaches back only through the untyped `strings` var). The
## Filter-mode print chain's stub/filer-function route (inform7-godot#37).
var calls: CallOps = null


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
	# Filter -> the filio route (string.c 108-112 — the chain, inform7-godot#37);
	# None -> the no-op handler, verbatim silence.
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
	# seam, #28's buffer layer, D-4); Filter -> the filio route (115-118);
	# None -> verbatim silence.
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
	# emission mode split, applied at the stream paths (items 3-4 + #37's
	# chains): the Glk arm emits through the injected seam; the Filter arm
	# routes the filter function through the injected `calls` owner.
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


## The stream.c stream_string entry (string.c 203-670) — the reference's
## top-level loop with the Filter-mode print chains (inform7-godot#37, the
## D-1 completion): the restart entries (inmiddle carrying 0xE0/0xE1/0xE2 —
## the walk continues, type = inmiddle — string.c 224-226), the Filter-mode
## leaf arms routing the filter function (292-411/458-539, 605-618, 633-645),
## and the walk bottom's pop_callstub_string restart (656-669). The walk
## consults the decoding table on demand (no buildcache — landmine #3,
## decode-on-demand, M7): the tablecache-ineligible plain branch
## (string.c 423-592) is the landing path.
func stream_string(addr: int, inmiddle: int, bitnum: int) -> void:
	if addr == 0:
		_fam_fatal("Called stream_string with null address.")
		return
	var substring := (inmiddle != 0)
	var alldone := false
	while not alldone:
		var type: int
		if inmiddle == 0:
			type = state.mem.read1(addr)
			addr += 4 if type == 0xE2 else 1
			bitnum = 0
		else:
			type = inmiddle
		if type == 0xE1:
			if state.stringtable == 0:
				_fam_fatal("Attempted to print a compressed string with no table set.")
				return
			# The plain-branch walk, string.c 423-592 verbatim: `byte` is the
			# current bit-bearing byte, consumed LSB-first within the 0x00
			# arm (441-454); char/unichar leaves re-read the root after each
			# leaf (475, 493, 500, 522); the C-string/Unicode leaves jump the
			# walk into the 0xE0/0xE2 continuations (done = 2 — the C's
			# `continue` at 589-591).
			var node := state.mem.read4(state.stringtable + 8)
			var byte := state.mem.read1(addr)
			var bitn := bitnum
			if bitn != 0:
				byte >>= bitn
			var done := 0
			while done == 0:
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
						done = 1
					0x02:
						var ch := state.mem.read1(node)
						match iosys_mode:
							IOSYS_GLK:
								_emit_glk_char(ch)
							IOSYS_FILTER:
								# string.c 458-473 (the plain-branch arm):
								# the 0x11 termination stub pushes once, then
								# the 0x10 restart stub saves (addr, bitn)
								# and the filter call enters.
								if not substring:
									calls.push_callstub(0x11, 0)
									substring = true
								state.pc = addr
								calls.push_callstub(0x10, bitn)
								calls.enter_function(iosys_rock, 1, [ch & 0xFF])
								return
							_:
								pass
						node = state.mem.read4(state.stringtable + 8)
					0x04:
						var uch := state.mem.read4(node)
						match iosys_mode:
							IOSYS_GLK:
								_emit_glk_unichar(uch)
							IOSYS_FILTER:
								if not substring:
									calls.push_callstub(0x11, 0)
									substring = true
								state.pc = addr
								calls.push_callstub(0x10, bitn)
								calls.enter_function(iosys_rock, 1, [uch])
								return
							_:
								pass
						node = state.mem.read4(state.stringtable + 8)
					0x03:
						match iosys_mode:
							IOSYS_GLK:
								while true:
									var ch := state.mem.read1(node)
									if ch == 0:
										break
									_emit_glk_char(ch)
									node += 1
								node = state.mem.read4(state.stringtable + 8)
							IOSYS_FILTER:
								# string.c 495-511: jump the walk into the
								# 0xE0 continuation (the 0x10 stub saved the
								# walk state; done = 2 restarts the top-level
								# loop at the C-string).
								if not substring:
									calls.push_callstub(0x11, 0)
									substring = true
								state.pc = addr
								calls.push_callstub(0x10, bitn)
								inmiddle = 0xE0
								addr = node
								done = 2
							_:
								node = state.mem.read4(state.stringtable + 8)
					0x05:
						match iosys_mode:
							IOSYS_GLK:
								while true:
									var uch := state.mem.read4(node)
									if uch == 0:
										break
									_emit_glk_unichar(uch)
									node += 4
								node = state.mem.read4(state.stringtable + 8)
							IOSYS_FILTER:
								if not substring:
									calls.push_callstub(0x11, 0)
									substring = true
								state.pc = addr
								calls.push_callstub(0x10, bitn)
								inmiddle = 0xE2
								addr = node
								done = 2
							_:
								node = state.mem.read4(state.stringtable + 8)
					0x08, 0x09, 0x0A, 0x0B:
						# The indirect-reference leaves (string.c 541-582,
						# the plain-branch arms, verbatim — #37 item 3): the
						# deref rules, the otype split, the nested-string
						# restart and the function-call chains.
						var oaddr := state.mem.read4(node)
						if nodetype == 0x09 or nodetype == 0x0B:
							oaddr = state.mem.read4(oaddr)
						var otype := state.mem.read1(oaddr)
						if not substring:
							calls.push_callstub(0x11, 0)
							substring = true
						if otype >= 0xE0 and otype <= 0xFF:
							# The nested-string restart: the walk continues
							# at the referenced string (inmiddle = 0 — the
							# referenced string's own header is read fresh).
							state.pc = addr
							calls.push_callstub(0x10, bitn)
							inmiddle = 0
							addr = oaddr
							done = 2
						elif otype >= 0xC0 and otype <= 0xDF:
							# The function-call chain: the 0x0A/0x0B forms
							# walk their argument table (argc at node+4, the
							# args via the memory variant of pop_arguments).
							var argc := 0
							var argv: Variant = []
							if nodetype == 0x0A or nodetype == 0x0B:
								argc = state.mem.read4(node + 4)
								argv = calls.pop_arguments(argc, node + 8)
								if argv == null:
									return
							state.pc = addr
							calls.push_callstub(0x10, bitn)
							calls.enter_function(oaddr, argc, argv)
							return
						else:
							_fam_fatal("Unknown object while decoding string indirect reference.")
							done = 1
					_:
						_fam_fatal("Unknown entity in string decoding.")
						done = 1
			if done == 2:
				continue
		elif type == 0xE0:
			# string.c 594-620: the Glk arm walks and emits; the Filter arm
			# pushes one char per filter call (the 0x13 restart stub); None
			# silence (the default-less C switch).
			match iosys_mode:
				IOSYS_GLK:
					while true:
						var ch := state.mem.read1(addr)
						addr += 1
						if ch == 0:
							break
						_emit_glk_char(ch)
				IOSYS_FILTER:
					if not substring:
						calls.push_callstub(0x11, 0)
						substring = true
					var ch := state.mem.read1(addr)
					addr += 1
					if ch != 0:
						state.pc = addr
						calls.push_callstub(0x13, 0)
						calls.enter_function(iosys_rock, 1, [ch & 0xFF])
						return
				_:
					pass
		elif type == 0xE2:
			# string.c 622-647: zero-terminated 32-bit codepoints; the Filter
			# arm's per-char filter call rides the 0x14 restart stub.
			match iosys_mode:
				IOSYS_GLK:
					while true:
						var ival := state.mem.read4(addr)
						addr += 4
						if ival == 0:
							break
						_emit_glk_unichar(ival)
				IOSYS_FILTER:
					if not substring:
						calls.push_callstub(0x11, 0)
						substring = true
					var ival := state.mem.read4(addr)
					addr += 4
					if ival != 0:
						state.pc = addr
						calls.push_callstub(0x14, 0)
						calls.enter_function(iosys_rock, 1, [ival])
						return
				_:
					pass
		elif type >= 0xE0 and type <= 0xFF:
			_fam_fatal("Attempt to print unknown type of string.")
		else:
			_fam_fatal("Attempt to print non-string.")
		# The walk bottom (string.c 656-669): a whole-string entry ends
		# straight out; a continuation pops the next stub — the 0x11
		# termination ends the walk, others restart at (addr, bitnum).
		if not substring:
			alldone = true
		else:
			var res: Array = calls.pop_callstub_string()
			addr = res[0]
			bitnum = res[1]
			if addr == 0:
				alldone = true
			else:
				inmiddle = 0xE1


## The leaf emission split (the handler-pointer work in string.c's
## cache/plain paths): Glk mode routes through the injected seam; the Filter
## arm is the filio route (string.c 108-118 — push_callstub(0, 0) then the
## filter call, #37's chain); None silence.
func _emit_glk_char(ch: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			emit_char.call(ch)
		IOSYS_FILTER:
			calls.push_callstub(0, 0)
			calls.enter_function(iosys_rock, 1, [ch & 0xFF])
		_:
			pass


func _emit_glk_unichar(ival: int) -> void:
	match iosys_mode:
		IOSYS_GLK:
			emit_char_uni.call(ival)
		IOSYS_FILTER:
			calls.push_callstub(0, 0)
			calls.enter_function(iosys_rock, 1, [ival])
		_:
			pass


## The stream.c stream_num entry (string.c 132-195) — the full
## (val, inmiddle, charnum) reference shape (inform7-godot#37, the D-1
## completion): the number-format path is verbatim; the Glk emission skips
## the low-order charnum digits (`ix -= charnum`); the Filter arm pushes the
## 0x11 termination stub on a fresh entry, then one digit per filter call
## (pc = val — the C's restart-address quirk at string.c 178 — then the 0x12
## stub); the tail's pop_callstub_string surfaces the string-on-string fatal
## (string.c 190-194) when the popped stub is a string restart.
func stream_num(val: int, inmiddle: int = 0, charnum: int = 0) -> void:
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
			for i in range(buf.size() - charnum):
				emit_char.call(buf[buf.size() - 1 - i] & 0xFF)
		IOSYS_FILTER:
			if inmiddle == 0:
				calls.push_callstub(0x11, 0)
				inmiddle = 1
			if charnum < buf.size():
				var dval: int = buf[(buf.size() - 1) - charnum] & 0xFF
				state.pc = state.mem.mask32(val)
				calls.push_callstub(0x12, charnum + 1)
				calls.enter_function(iosys_rock, 1, [dval])
				return
		_:
			pass
	if inmiddle != 0:
		var res: Array = calls.pop_callstub_string()
		if res[0] != 0:
			_fam_fatal("String-on-string call stub while printing number.")
