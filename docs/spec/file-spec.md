# File spec — repo layout & submodule contract

This repo is a **Godot addon designed to be consumed as a git submodule or copied into a
parent Godot project**. It contains **no Godot project files** — the parent owns
`project.godot`, scenes, and export presets. Mount point convention:

```
git submodule add <this-repo-url> addons/glulxe_gd     # in the parent repo
```

All `res://` paths inside the addon assume placement at `addons/glulxe_gd/` (e.g.
`res://addons/glulxe_gd/vm/GlulxeVM.gd`).

## Layout

| Path | Contents |
|---|---|
| `plugin.cfg`, `plugin.gd` (repo root) | standard Godot addon registration (runtime-only addon) |
| `vm/GlulxeVM.gd` | the port: story-file load, `execute_loop` port, call frames, heap, serial |
| `vm/GlulxMemory.gd` | big-endian memory accessors over `PackedByteArray` (implemented) |
| `vm/GlulxRNG.gd` | spec-pinned RNG: xoshiro128\*\* + SplitMix32, `set_seed`/`next_u32`/`get_detstate`/`set_detstate` (osdepend.c RNG part) |
| `glk/GlkShim.gd` | Glk API surface: verified selector IDs, event signals, `select()` await model (implemented constants) |
| `glk/Gestalt.gd` | capability constants (verified; shim reports honestly) |
| `resources/BlorbReader.gd` | IFF/Blorb (.gblorb) parser → story chunk + Pict/Snd resources |
| `docs/spec/*.md` | this file, Glk shim API (selector surface + Godot mapping), port notes, GlulxRNG scaffold+vector spec (`glulx-rng.md`), glulxercise suite+baseline spec (`glulxercise.md`) |
| `docs/roadmap/` | porting roadmap (README + machine-readable YAML) |
| `test/games/` (submodule) | in-repo test stories (media smoke); the harness's sample story lives in the parent repo's test tree (`dev/test/games/`, inform7-godot-dev#10) |
| `test/games/media_smoke/` | graphics/sound calibration story (needs 2 assets added at build time) |
| `test/games/glulxercise/` | public-domain Glulx unit suite (`.inf` + provenance README committed; `.ulx` gitignored build output) |
| `test/harness/turn_diff.gd` | reference-vs-port transcript differ (MainLoop script) |
| `test/harness/rng_test.gd` | GlulxRNG golden-vector test (SceneTree script; vectors in `docs/spec/glulx-rng.md`) |
| `test/builds/` | **gitignored** compile artifacts (.ulx/.gblorb, reference transcripts) |

## Artifact specs

- **Story source** `.ni` — authored; lives under `test/games/<name>/`; built with the
  `inform7` CLI or a Docker image (e.g. `alanbchristie/inform-compiler`). The Inform
  compiler itself is never part of the runtime.
- **Story file** `.ulx` / `.gblorb` — Glulx bytecode (+ media when blorbed). Input to
  `GlulxeVM.load_story()`; never committed (build output).
- **Saves** — M3 decision: byte-compatible glulx save format vs native Godot format
  (documented there). Either way stored under `user://`.
- **Parent-project dev setup** — the root dev-repo `inform7-godot-dev` is the development
  environment (not committed here; see its AGENTS.md): vendored Godot 4.8 via
  `scripts/provision-godot.sh`, editor rig `launch.sh` + gdmcp on :9080, this submodule
  mounted at `dev/addons/glulxe_gd/`, story builds via `scripts/build_story.sh`, reference
  interpreter via `scripts/build_reference.sh`.
- **Tests**: run from the root dev-repo through `scripts/godot.sh` (never a bare godot
  invocation, never scratch projects, never apt `godot3-server`):
  - unit: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd`
  - acceptance: `scripts/run_tests.sh` (turn-diff entry)
