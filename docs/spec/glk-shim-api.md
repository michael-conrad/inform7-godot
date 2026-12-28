# Glk shim API — verified selector surface

Source of truth for IDs: `cheapglk/gi_dispa.c` prototype table + `cheapglk/glk.h` (verified against upstream 2026-12-27; re-check `glk.h` when upgrading). The shim implements the subset the port supports and reports capabilities honestly via Gestalt — a story silently skips a feature if the shim lies.

## Godot node mapping

| Glk concept | GDScript surface |
|---|---|
| TextBuffer window (3) | `RichTextLabel` stream stack (styles → BBCode) |
| TextGrid window (4) | fixed-width label array (monospace), char addressing |
| Graphics window (5) | `TextureRect` / `SubViewport`-backed drawing surface; `fill_rect`/`erase_rect` → `draw_rect` |
| Sound channels | pool of `AudioStreamPlayer` (+ `AudioStreamPlayer2D` optional); completion → `ev_notify` |
| Events | `GlkShim` signals: `ev_line_input`, `ev_char_input`, `ev_timer`, `ev_notify`, `ev_hyperlink`, `ev_mouse`; VM `await`s `select()` |
| File I/O (saves) | `FileAccess` (user:// paths) |

## Selector IDs (verified)

**Text windows / events**
| Selector | ID | Notes |
|---|---|---|
| cancel_line_event | 0x00D1 | |
| request_char_event / cancel_char_event | 0x00D2 / 0x00D3 | await keypress |
| request_mouse_event / cancel_mouse_event | 0x00D4 / 0x00D5 | optional (M6) |
| request_timer_events | 0x00D6 | Godot `Timer` |

**Graphics module** (`wintype_Graphics = 5`)
| Selector | ID |
|---|---|
| image_get_info | 0x00E0 |
| image_draw / image_draw_scaled / image_draw_scaled_ext | 0x00E1 / 0x00E2 / 0x00EC |
| window_flow_break | 0x00E8 |
| window_erase_rect / window_fill_rect / window_set_background_color | 0x00E9 / 0x00EA / 0x00EB |

**Sound module** (`Sound2` extends the base set)
| Selector | ID |
|---|---|
| schannel_iterate / get_rock | 0x00F0 / 0x00F1 |
| schannel_create / destroy / create_ext | 0x00F2 / 0x00F3 / 0x00F4 |
| schannel_play / play_ext / play_multi | 0x00F8 / 0x00F9 / 0x00F7 |
| schannel_stop / set_volume / set_volume_ext | 0x00FA / 0x00FB / 0x00FD |
| schannel_pause / unpause | 0x00FE / 0x00FF |
| sound_load_hint | 0x00FC |

**Hyperlinks** (glk.h lines 421–424): `set_hyperlink`, `set_hyperlink_stream`, `request_hyperlink_event`, `cancel_hyperlink_event` — IDs per glk.h at implementation time (M6; not pre-verified).

**Remaining core window/stream/fileref/window-arrange selectors** (0x00xx range < 0xE0): taken from glk.h during M2 implementation; the IDs above are the multimedia additions that drive M4/M5.

## Gestalt constants (from cheapglk glk.h)

`gestalt_Timer (5)`, `gestalt_Graphics (6)`, `gestalt_Sound (8)`, `gestalt_SoundVolume (9)`,
`gestalt_SoundNotify (10)`, `gestalt_SoundMusic (13)`, `gestalt_GraphicsTransparency (14)`,
`gestalt_Sound2 (21)`, `gestalt_GraphicsCharInput (23)`.

## Event model decision (architecture)

C glulxe blocks inside `glk_select()`. The port replaces the blocking call with signal	await:
`while running: var ev = await glk.select()` — one `await` point per turn; deterministic
replay comes from feeding scripted events instead of UI input (see test harness).
