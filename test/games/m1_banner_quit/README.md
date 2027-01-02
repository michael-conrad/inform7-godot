# m1_banner_quit — the M1 integration gate story (inform7-godot#28)

Library-free Inform 6 Glulx story realizing the spec's R-2 (a micro
"banner + quit" story whose run prints a banner then executes op_quit) and
driving the M1 exit gate (spec R-3, umbrella R-9): the port and the
reference interpreter run this same `.ulx` headless and the transcripts are
diffed (the SC-3 zero-divergence instrument, `test/harness/m1_gate.gd`).

## Build (provenance + route)

- Source: `m1_banner_quit.inf` (this file's directory), authored in-repo
  2027-01-02 for inform7-godot#28; the arc and its reference grounds are
  commented in the source header.
- Toolchain: the parent's provisioned Inform 6 (`inform7-godot-dev`
  `.tools/inform/bin/inform6`, the glulxercise `inform6 -G` route —
  library-free assembler story, no Inform 7 project dir):
  `inform6 -G dev/addons/glulxe_gd/test/games/m1_banner_quit/m1_banner_quit.inf
  dev/builds/m1_banner_quit.ulx`
  (run from the parent repo root; inform6's output filename is the second
  positional argument — no `-o` switch; the `.ulx` lands in the gitignored
  `dev/builds/` and is never committed). The build is warning-free.
- The oracle-side run uses cheapglk's `-q` library option (main.c 257) so
  the transcript diff compares story bytes only — the "Welcome to the Cheap
  Glk Implementation" header line is the oracle's own surface, not story
  output.
- The story's byte content is the port's and the oracle's shared ground:
  any change to the banner re-runs both interpreters' transcripts through
  the gate before the diff claim stands.

## Runtime surface it exercises

- `@setiosys 2 0` (the #24 family), `window_open` 0x0023 / `set_window`
  0x002F (the amended R-1 stream-context pair), one `@streamchar` + the
  banner bytes via `@glk` 0x0080 (the 0x130 dispatch route + the #24 seam),
  `select` 0x00C0 on a 4-word struct (the no-input wait — the spec's
  select-quit edge case, port-side), and `@quit` 0x120 (the #27 family).
