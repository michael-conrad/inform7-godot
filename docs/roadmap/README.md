# Porting roadmap — glulxe → GDScript (Inform 7 story runtime for Godot 4, text + graphics + sound)

Machine-readable twin: [roadmap.yaml](roadmap.yaml). Statuses: proposed | active | done | watch.
Acceptance gates are **transcript/resource diffs against the upstream reference interpreter**
(glulxe + cheapglk built once per platform) unless stated.

## M0 — Bootstrap & oracle (proposed)
- [ ] Parent dev project (in parent repo): minimal scene wiring `GlkShim` → UI nodes; addon enabled.
- [ ] Build reference: upstream glulxe + cheapglk binary; script `inform7` CLI/Docker builds.
- [ ] `GlulxeVM.load_story()`: parse Glulx header (magic/version/sizes/start/decoding table/checksum).
- **Exit:** memory-map dump of the compiled sample story build matches `glulxdump` output.

## M1 — Core VM, headless (proposed)
- [ ] Opcodes: arithmetic/logic (32-bit masking), control flow, calls/frames/stubs (funcs.c), heap (heap.c), string decoding (string.c), searches, gestalt.
- [ ] `store_operand` dest modes exact; `perform_verify` parity.
- [ ] `random`/`set_random` opcodes + RNG: exact port of `osdepend.c`'s seeded xoshiro128** algorithm — seeded runs sequence-identical to the reference interpreter; seed 0 = native entropy (spec-mandated carve-out).
- **Exit:** a no-input story (banner → `op_quit`) runs headless; transcript == reference.
- **Test story:** micro "banner+quit" story under `test/games/` (to be authored when M1 starts).

## M2 — Text I/O + event loop (proposed)
- [ ] Glk text windows/streams → `RichTextLabel`; `request_line_event`/`request_char_event` → `await` signals.
- [ ] Window/stream selector set from glk.h (core < 0xE0); `select()` event dispatch.
- [ ] First compile of the parent-side adopted sample story (see inform7-godot-dev#10) via the inform7 pipeline.
- **Exit:** scripted playthrough of the adopted sample story transcript-identical, both endings (win path & lose path), per the parent-side landing record.

## M3 — Persistence (proposed)
- [ ] serial.c port: save/restore/undo; RNG detstate capture; save format: **glulx-compatible** (the reference serial.c on-disk format) — decided by the reference-parity acceptance gates and the M7 interop gate.
- **Exit:** save → quit → restore → continue, transcript identical; undo chain works.

## M4 — Graphics (proposed)
- [ ] `BlorbReader`: IFF/FORM parse, Pict index (PNGd/JPEG), `Image.load_png_from_buffer`.
- [ ] Graphics windows (`wintype_Graphics = 5`), `image_draw` family (0x00E0–0x00EC), rect ops, `gestalt_Graphics*` reporting.
- **Exit:** **Media Smoke Test** cover figure renders in the right window at the right size; rect fills match a garglk reference screenshot.

## M5 — Sound (proposed)
- [ ] Sound chunks (MOD / OGG / AIFF / WAV) → `AudioStreamPlayer` channels; play_ext (loops, notify), volume, pause.
- [ ] `gestalt_Sound*` honest reporting; `ev_notify` completion timing.
- **Exit:** media smoke cues fire at scripted moments; notify callbacks observable by story logic.

## M6 — Full-surface soak (proposed)
- [ ] Hyperlink + mouse + timer events; `glulxdump`-independent debugging aids.
- [ ] Turn-diff fuzz harness: random valid command streams, N stories, reference vs port.
- **Exit:** zero divergence over a 10k-command fuzz across CoD + media smoke + one larger community story (to be licensed at that point).

## M7 — Hardening & perf (proposed, optional)
- [ ] `accel.c` (692) and `float.c` (300) ports; memory/CPU profile; save-format interop tests vs Gargoyle.

## Milestone example (per project requirement)
- **Example game: the parent-side adopted sample story** (parent repo `dev/test/games/`, inform7-godot-dev#10) — gates M2.
- **Media target:** Media Smoke Test (authored in-repo) — gates M4/M5, since a text demo game exercises zero graphics/audio.
