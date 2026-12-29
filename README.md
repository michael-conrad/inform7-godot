# inform7-godot — Inform 7 story-file runtime in Godot 4 (pure GDScript)

Runs **Inform 7 story files** inside Godot 4: the Inform compiler is *not* ported — it
compiles offline (`inform7` CLI/Docker) to Glulx bytecode (`.ulx`/`.gblorb`); **this repo
ports the runtime** (upstream `glulxe`, C, MIT) to pure GDScript, including the **Glk shim**
with **graphics windows and sound channels** — not text-only.

The dependency chain, exactly:

```
Inform 7 source (.ni)  --(inform7 CLI, offline)-->  story file (.ulx/.gblorb)
story file  --(THIS REPO: GlulxeVM port in GDScript)-->  plays in Godot 4
                              ↑
                 GlkShim = the ONLY bridge to Godot UI: text windows, images (glk_image_*),
                 sound channels (glk_schannel_*), input events
```

## Consuming this repo (submodule contract)

Parent Godot project mounts it at `addons/glulxe_gd/` — **this repo contains no Godot
project files by design**:

```sh
cd <parent-godot-project>/
git submodule add <this-repo-url> addons/glulxe_gd
```

The parent owns `project.godot`, scenes, export presets. See
[docs/spec/file-spec.md](docs/spec/file-spec.md) for layout, artifact specs, and test
invocation (`godot --headless --script res://addons/glulxe_gd/test/harness/turn_diff.gd`).

## Key docs

- [docs/roadmap/README.md](docs/roadmap/README.md) — porting roadmap M0–M7 (+ [roadmap.yaml](docs/roadmap/roadmap.yaml))
- [docs/spec/glk-shim-api.md](docs/spec/glk-shim-api.md) — verified Glk selector surface (text/graphics/sound) + Godot node mapping
- [docs/spec/glulxe-port-notes.md](docs/spec/glulxe-port-notes.md) — port mechanics/landmines
- **Sample story game** — the harness's sample story lives in the parent repository's test tree (`dev/test/games/`); see inform7-godot-dev#10 for the adopted sample's provenance and licensing
- [test/games/media_smoke/](test/games/media_smoke/) — graphics/sound calibration story gating M4/M5

## Status

M0 (proposed). Skeleton classes + verified constants + specs + roadmap + test data are in
place; the port itself starts at M1.
