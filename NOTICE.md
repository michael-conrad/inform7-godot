# NOTICE — upstream licenses & provenance

- **glulxe** (C, MIT) — Copyright 1998-2025 Andrew Plotkin. This repository ports glulxe to
  GDScript (a derivative work); the MIT notice and permission text accompany the ported
  code once it lands (see LICENSES/glulxe-MIT.txt at M1). Upstream:
  https://github.com/erkyrath/glulxe
- **Glk API / cheapglk** (MIT, Andrew Plotkin) — constants and selector IDs in
  `addons/glulxe_gd/glk/` are verified against cheapglk's glk.h/gi_dispa.c.
  https://github.com/erkyrath/cheapglk
- **Inform 7 compiler** (Artistic-2.0) — **not included or shipped**; invoked offline to
  compile test stories. https://github.com/ganelson/inform
- The sample story games (test content for the harness) live in the parent
  repository's test tree — see michael-conrad/inform7-godot-dev#10 for the
  adopted sample's provenance and licensing.
- **Glulx/Glk specifications** — Glulx spec 3.x, Glk spec 0.7.x (Andrew Plotkin), used as
  the normative reference for the port.

Repo code: MIT (contributors, 2026+), preserving the above notices.
