# Media Smoke Test — graphics + sound calibration target (M4/M5)

A deliberately tiny story that forces the multimedia Glk surface:

- `Figure of cover` → `glk_image_get_info` (0x00E0) + `glk_image_draw` (0x00E1) into a
  **graphics window** (`wintype_Graphics = 5`), i.e. the shim must report
  `gestalt_Graphics` (6) honestly and route draws to a Godot display node.
- `Sound of creak` → `glk_sound_load` (blorb sound resource) + `glk_schannel_create` (0x00F2) /
  `glk_schannel_play` (0x00F8); shim must implement the channel model with completion
  notifications (`gestalt_SoundNotify` = 10) because story logic can branch on them.

## Required assets (add at build time; binaries are not committed)

- `assets/cover.png` — any 400×300 PNG (commit-ready once licensing is trivial, e.g. self-made).
- `assets/creak.ogg` — any short OGG cue.
- Blorb the compiled story via `cBlorb`/`inform7` release build so images/sounds are embedded
  (media lives in the `.gblorb` IFF container — see `resources/BlorbReader.gd`).

## Acceptance hooks

- Image appears exactly where the story's current graphics window says (position/size from the
  window's bounding box), before any text turn completes.
- Cue plays on the `jump` command; a second `x screen` replays it; `gestalt_SoundNotify`
  callbacks reach story logic (test by a rule that reacts on channel completion, to be added
  once the notify API shape is validated — phrasing above is DRAFT until first compile).
