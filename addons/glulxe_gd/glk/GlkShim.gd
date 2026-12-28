class_name GlkShim
extends RefCounted
## The Glk API surface of the port: the ONLY door between Glulx bytecode and Godot.
## Port of glulxe.c glkop.c's dispatch side; the VM (GlulxeVM) calls perform_glk()-equivalent
## methods here, and this class routes them to Godot nodes / awaits player input.
##
## Selector IDs below are verified against cheapglk gi_dispa.c + glk.h (see
## docs/spec/glk-shim-api.md for the full table and Godot node mapping).

# --- verified Glk selector IDs (subset the port supports; expand per spec) ---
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

signal ev_line_input(win_id: int, text: String)
signal ev_char_input(win_id: int, char_code: int)
signal ev_timer()
signal ev_notify(sound_channel: int, notify_type: int)
signal ev_hyperlink(win_id: int, linkval: int)
signal ev_mouse(win_id: int, x: int, y: int)

## Called by GlulxeVM instead of C's blocking glk_select():
##   while running: var ev = await glk.select()
## Selectors implemented per roadmap phase; unimplemented ones raise via gestalt-honesty
## (the story is told the module is absent) or assert in dev builds.
func select() -> Dictionary:
	push_error("GlkShim.select(): implement in M2 (event await loop)")
	return {}
