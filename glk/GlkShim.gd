class_name GlkShim
extends RefCounted
## The Glk API surface of the port: the ONLY door between Glulx bytecode and Godot.
## Port of glulxe.c glkop.c's dispatch side; the VM (GlulxeVM) calls perform_glk()-equivalent
## methods here, and this class routes them to Godot nodes / awaits player input.
##
## Selector IDs below are verified against cheapglk gi_dispa.c + glk.h (see
## docs/spec/glk-shim-api.md for the full table and Godot node mapping).

# --- verified Glk selector IDs (subset the port supports; expand per spec) ---
const SEL_EXIT := 0x0001
const SEL_WINDOW_OPEN := 0x0023
const SEL_SET_WINDOW := 0x002F
const SEL_PUT_CHAR := 0x0080
const SEL_SELECT := 0x00C0
const SEL_CANCEL_LINE_EVENT := 0x00D1
const SEL_REQUEST_CHAR_EVENT := 0x00D2
const SEL_CANCEL_CHAR_EVENT := 0x00D3
const SEL_REQUEST_MOUSE_EVENT := 0x00D4
const SEL_CANCEL_MOUSE_EVENT := 0x00D5
const SEL_REQUEST_TIMER_EVENTS := 0x00D6
const SEL_IMAGE_GET_INFO := 0x00E0
const SEL_IMAGE_DRAW := 0x00E1
const SEL_IMAGE_DRAW_SCALED := 0x00E2
const SEL_WINDOW_FLOW_BREAK := 0x00E8
const SEL_WINDOW_ERASE_RECT := 0x00E9
const SEL_WINDOW_FILL_RECT := 0x00EA
const SEL_WINDOW_SET_BACKGROUND_COLOR := 0x00EB
const SEL_IMAGE_DRAW_SCALED_EXT := 0x00EC
const SEL_SCHANNEL_ITERATE := 0x00F0
const SEL_SCHANNEL_GET_ROCK := 0x00F1
const SEL_SCHANNEL_CREATE := 0x00F2
const SEL_SCHANNEL_DESTROY := 0x00F3
const SEL_SCHANNEL_CREATE_EXT := 0x00F4
const SEL_SCHANNEL_PLAY_MULTI := 0x00F7
const SEL_SCHANNEL_PLAY := 0x00F8
const SEL_SCHANNEL_PLAY_EXT := 0x00F9
const SEL_SCHANNEL_STOP := 0x00FA
const SEL_SCHANNEL_SET_VOLUME := 0x00FB
const SEL_SOUND_LOAD_HINT := 0x00FC
const SEL_SCHANNEL_SET_VOLUME_EXT := 0x00FD
const SEL_SCHANNEL_PAUSE := 0x00FE
const SEL_SCHANNEL_UNPAUSE := 0x00FF

# The wintype values (glk.h 62+): only the TextBuffer window is established
# in the headless minimal slice — every other type's open returns 0 (the C
# glk_window_open failure value).
const WINTYPE_ALL_TEXT := 3

signal ev_line_input(win_id: int, text: String)
signal ev_char_input(win_id: int, char_code: int)
signal ev_timer()
signal ev_notify(sound_channel: int, notify_type: int)
signal ev_hyperlink(win_id: int, linkval: int)
signal ev_mouse(win_id: int, x: int, y: int)
## exit's terminal stop (the C glk_exit noreturn, glk.h 206): the composition
## root connects this to its stop surface — the never-returning exit lands in
## the dispatch before any Store operand is applied (exec.c 650-661 parity).
signal exit_requested()

## The headless output context: the headless analogue of the C
## gli_currentstr (cgstream.c 18/519) — set only through the window_open /
## set_window pair, and 0 (no context) until then. put_char/put_char_uni with
## no context is a silent no-op (cgstream.c 636-639: gli_put_char(NULL) --
## `if (!str || !str->writable) return`).
var _context: int = 0

## The headless output buffer: glk text lands here as bytes, drained
## transcript-side (the M1 gate's port transcript capture; the M2 window
## layer replaces this accumulator's consumption surface, not the seam).
var _out: PackedByteArray = PackedByteArray()

var _next_id: int = 0


## put_char (the 0x0080 fast path, glkop.c 256-260): land the byte,
## & 0xFF — the C's unsigned char parameter. Silent when no output context
## is established (the gli_currentstr NULL no-op parity above).
func put_char(ch: int) -> void:
	if _context == 0:
		return
	_out.append(ch & 0xFF)


## put_char_uni (the 0x0128 route's buffer layer — #24's D-4 site): the
## codepoint lands UTF-8-encoded, honoring the same context gate. (The GLK
## MODULE_UNICODE dispatch and the fallback's "?" mapping are M2's selector
## surface; this is the buffer method the composition wire rides.)
func put_char_uni(val: int) -> void:
	if _context == 0:
		return
	_out.append_array(String.chr(val).to_utf8_buffer())


## window_open (0x0023, cgwin.c parity at the minimal slice): the headless
## context registration — only the TextBuffer window (wintype 3) establishes
## a context, split-window forms are refused (0 — the C's failure value),
## and the opened context is NOT auto-selected (the story calls set_window).
func window_open(split: int, method: int, size: int, wintype: int, rock: int) -> int:
	if split != 0:
		return 0
	if wintype != WINTYPE_ALL_TEXT:
		return 0
	_next_id += 1
	return _next_id


## set_window (0x002F, cgstream.c 519 parity): select the current output
## context; 0 disengages (the C gli_currentstr = NULL route, cgstream.c 72-73);
## an unopened id is ignored (the C's glk_set_window invalid-ref route).
func set_window(win_id: int) -> void:
	if win_id == 0:
		_context = 0
		return
	if win_id >= 1 and win_id <= _next_id:
		_context = win_id


## Called by GlulxeVM instead of C's blocking glk_select():
##   ev = glk.select()  # {type, win, val1, val2}
## Headless no-input form: resolves immediately with the zero event (the C's
## gli_event_clearevent, cgmisc.c 87/92) — the reference's wait-forever
## branch (cgmisc.c 93-96) is a terminal-input-library form the headless
## composition cannot block on; the wait RESOLVES, and the story's path to
## its own quit completes (the M1 gate's SC-4 fact). The M2 event loop
## replaces this surface behind the same signature.
func select() -> Dictionary:
	return {"type": 0, "win": 0, "val1": 0, "val2": 0}


## exit (0x0001, glk_exit's noreturn parity): the terminal stop — the
## composition root stops the run; like the C's exit, nothing after this
## call executes (no Store operand is ever applied).
func exit() -> void:
	exit_requested.emit()


## The buffer's drain-to-transcript accessor: the drained bytes, and the
## buffer clears (the harness/gate re-drain between emission steps).
func drain() -> PackedByteArray:
	var out := _out.duplicate()
	_out.clear()
	return out
