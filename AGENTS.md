# AGENTS.md — inform7-godot

Scope: pure-GDScript port of the glulxe runtime (Inform 7 story files) + Glk shim (text,
graphics, sound) as a Godot 4 addon for submodule consumption. **No Godot project files
belong in this repo** (parent projects own them; see docs/spec/file-spec.md).

Conventions (inherited from the developer's other repos):

- Issue tracking is **tracker-first** (GitHub issues); project-local agent data lives in
  `lessons-learned/` (same lifecycle rules as the gamebooks repo: open → promoted → consumed).
- Docs carry **evidence tiers**: corpus (this repo's measured code), metadata, log, online —
  cite the source next to claims (see docs/spec/*).
- Roadmap lives in `docs/roadmap/` (README human + YAML machine-readable; statuses
  proposed | active | done | watch). Milestone acceptance = diffs against the upstream
  reference interpreter, not vibes.
- Upstream attribution is mandatory in NOTICE.md (glulxe/glulx MIT — derivative work must
  keep the notice; Inform compiler Artistic-2.0 is **not** shipped, only invoked offline).
- Test data provenance lives beside the data (test/games/*/README.md).
- **Live upstream reference sources are in scope here**: source code from the
  glulxe and Inform 7 codebases may be added and tracked in the appropriate
  repo when needed to maintain a live reference for this project (attribution
  and NOT-shipping rules above still apply; the mechanism — submodule vs
  vendored snapshot — is chosen when the reference is actually added).
