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
| `addons/glulxe_gd/plugin.cfg`, `plugin.gd` | standard Godot addon registration (runtime-only addon) |
| `addons/glulxe_gd/vm/GlulxeVM.gd` | the port: story-file load, `execute_loop` port, call frames, heap, serial |
| `addons/glulxe_gd/vm/GlulxMemory.gd` | big-endian memory accessors over `PackedByteArray` (implemented) |
| `addons/glulxe_gd/glk/GlkShim.gd` | Glk API surface: verified selector IDs, event signals, `select()` await model (implemented constants) |
| `addons/glulxe_gd/glk/Gestalt.gd` | capability constants (verified; shim reports honestly) |
| `addons/glulxe_gd/resources/BlorbReader.gd` | IFF/Blorb (.gblorb) parser → story chunk + Pict/Snd resources |
| `docs/spec/*.md` | this file, Glk shim API (selector surface + Godot mapping), port notes |
| `docs/roadmap/` | porting roadmap (README + machine-readable YAML) |
| `test/games/` (submodule) | in-repo test stories (media smoke); the harness's sample story lives in the parent repo's test tree (`dev/test/games/`, inform7-godot-dev#10) |
| `test/games/media_smoke/` | graphics/sound calibration story (needs 2 assets added at build time) |
| `test/harness/turn_diff.gd` | reference-vs-port transcript differ (MainLoop script) |
| `test/builds/` | **gitignored** compile artifacts (.ulx/.gblorb, reference transcripts) |

## Artifact specs

- **Story source** `.ni` — authored; lives under `test/games/<name>/`; built with the
  `inform7` CLI or a Docker image (e.g. `alanbchristie/inform-compiler`). The Inform
  compiler itself is never part of the runtime.
- **Story file** `.ulx` / `.gblorb` — Glulx bytecode (+ media when blorbed). Input to
  `GlulxeVM.load_story()`; never committed (build output).
- **Saves** — M3 decision: byte-compatible glulx save format vs native Godot format
  (documented there). Either way stored under `user://`.
- **Parent-project dev setup** (documented in parent's README, not committed here):
  parent holds `project.godot`, mounts this repo at `addons/glulxe_gd/`, adds an autoload or
  instantiation of `GlulxeVM` + a scene wiring `GlkShim` to UI nodes, and runs story builds.
- **Tests**: run inside any parent project:
  `godot --headless --script res://addons/glulxe_gd/test/harness/turn_diff.gd`
