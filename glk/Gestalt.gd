class_name GlulxGestalt
extends RefCounted
## Glk capability constants (verified against cheapglk glk.h / gi_dispa.c 2026-12-27).
## The shim must report capabilities honestly or stories will silently skip media.

# wintypes
const WINTYPE_ALL_TYPES := 0
const WINTYPE_TEXT_BUFFER := 3
const WINTYPE_TEXT_GRID := 4
const WINTYPE_GRAPHICS := 5

# gestalt selectors the shim supports reporting on
const GESTALT_TIMER := 5
const GESTALT_GRAPHICS := 6
const GESTALT_SOUND := 8
const GESTALT_SOUND_VOLUME := 9
const GESTALT_SOUND_NOTIFY := 10
const GESTALT_SOUND_MUSIC := 13
const GESTALT_GRAPHICS_TRANSPARENCY := 14
const GESTALT_SOUND2 := 21
const GESTALT_GRAPHICS_CHAR_INPUT := 23
