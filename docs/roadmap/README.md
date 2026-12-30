# Porting roadmap — glulxe → GDScript (Inform 7 story runtime for Godot 4, text + graphics + sound)

Machine-readable twin: [roadmap.yaml](roadmap.yaml). Statuses: proposed | active | done | watch.
Acceptance gates are **transcript/resource diffs against the upstream reference interpreter**
(glulxe + cheapglk built once per platform) unless stated.

## M0 — Bootstrap & oracle (active)
- [x] Root dev-repo rig (`inform7-godot-dev`): vendored Godot 4.8 (`scripts/provision-godot.sh`), editor co-process `launch.sh` + gdmcp on :9080, headless wrapper `scripts/godot.sh`, dev project `dev/` with the submodule mounted at `dev/addons/glulxe_gd/`. All plugin dev and harness runs go through this rig — no scratch projects.
- [x] Reference interpreter scripted: `scripts/build_reference.sh` → `.tools/ref-terp/bin/glulxe` + `glulxdump` oracle.
- [x] `GlulxeVM.load_story()`: Glulx header parse, image placement, checksum (merged #8/#9).
- [ ] Known-good baseline: vendor glulxercise (public-domain Glulx unit suite) into `test/games/glulxercise/` (`.inf` + provenance README committed); glulxercise-build toolchain, target source (primary route): latest Inform 7 stable (v10.1.2, `ganelson/inform`), provisioned by the parent's `scripts/provision-inform.sh` into the gitignored `.tools/inform/bin/`, whose bundled inform6 builds the library-free suite (`.tools/inform/bin/inform6 -G <file>.inf`); fallback only: apt `inform6-compiler` 6.42 (`sudo apt install inform6-compiler`) — apt carries no inform7 package; reference runs `all` → "All tests passed."; baseline transcript under parent `dev/builds/` (gitignored). Spec: `docs/spec/glulxercise.md`.
- **Exit:** memory-map dump of the adopted sample story build matches `glulxdump`; glulxercise baseline green.

## M1 — Core VM, headless (proposed)
- [ ] Opcodes: arithmetic/logic (32-bit masking), control flow, calls/frames/stubs (funcs.c), heap (heap.c), string decoding (string.c), searches, gestalt.
- [ ] `store_operand` dest modes exact; `perform_verify` parity.
- [ ] `vm/GlulxRNG.gd`: exact port of `osdepend.c`'s seeded xoshiro128** + SplitMix32 (spec-pinned); golden-vector harness `test/harness/rng_test.gd` (23 checks, vectors from compiled reference C, run via parent `scripts/godot.sh`); `op_random`/`op_setrandom` wired in dispatch. Specs: `docs/spec/glulx-rng.md`, `docs/spec/glulxercise.md`.
- **Exit:** a no-input story (banner → `op_quit`) runs headless; transcript == reference.
- **Test story:** micro "banner+quit" story under `test/games/` (to be authored when M1 starts).

## M2 — Text I/O + event loop (proposed)
- [ ] Glk text windows/streams → `RichTextLabel`; `request_line_event`/`request_char_event` → `await` signals.
- [ ] Window/stream selector set from glk.h (core < 0xE0); `select()` event dispatch.
- [ ] First compile of the parent-side adopted sample story (see inform7-godot-dev#10) via the inform7 pipeline.
- **Exit:** scripted playthrough of the adopted sample story transcript-identical, both endings (win path & lose path), per the parent-side landing record; glulxercise `detrandom` class transcript-identical (first deterministic RNG gate — `random` class structural-only, never byte-diffed; `docs/spec/glulxercise.md` §4).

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
- **Exit:** zero divergence over a 10k-command fuzz across the adopted sample story + media smoke + glulxercise (public-domain Glulx unit suite — licensing solved).

## M7 — Hardening & perf (proposed, optional)
- [ ] `accel.c` (692) and `float.c` (300) ports; memory/CPU profile; save-format interop tests vs Gargoyle.

## Milestone example (per project requirement)
- **Example game: the parent-side adopted sample story** (parent repo `dev/test/games/`, inform7-godot-dev#10) — gates M2.
- **Media target:** Media Smoke Test (authored in-repo) — gates M4/M5, since a text demo game exercises zero graphics/audio.
