## Intent and Executive Summary

**Problem Statement:** This repository is consumed by parent Godot projects as the glulxe_gd plugin — its own README instructs `git submodule add <this-repo-url> addons/glulxe_gd`, and the plugin's scripts use absolute `res://addons/glulxe_gd/...` paths internally. But the repo root is **not** the plugin directory: `plugin.cfg`, `vm/`, `glk/`, `resources/`, `plugin.gd` live one level down under `addons/glulxe_gd/`, while `docs/`, `test/`, `AGENTS.md`, `NOTICE.md`, `README.md` sit at the root. No mount arrangement of this layout makes the plugin resolve at `res://addons/glulxe_gd/` with the repo's other content invisible to the consuming project.

**Root Cause / Motivation:** The layout was authored by this project's own earlier agent sessions — a self-introduced defect, now corrected at its source rather than worked around in consumers. Evidence (2026-12-29, parent-side headless import during inform7-godot-dev#5's setup): `SCRIPT ERROR: Parse Error: Preload file "res://addons/glulxe_gd/vm/GlulxeVM.gd" does not exist` on the parent's references, and identically the plugin's own internal preloads (e.g. `GlulxeVM.gd:23` preloading `res://addons/glulxe_gd/vm/GlulxMemory.gd`) fail under the nested mount. The consuming-side record is inform7-godot-dev#13; this record owns the source-side correction.

**Approach Chosen:** Move the plugin's deployable content (`addons/glulxe_gd/plugin.cfg`, `plugin.gd`, `plugin.gd.uid`, `vm/`, `glk/`, `resources/`) to the repository root as pure renames — no content edit rides the move. `docs/` and `test/` remain in the repo: `docs/` gains a `.gdignore` marker (never consumed by a project), while `test/` stays scan-visible **deliberately** — the parent's harness entry (`scripts/run_tests.sh`, inform7-godot-dev) loads the stub at `res://addons/glulxe_gd/test/harness/turn_diff.gd`, an exercised, working surface (inform7-godot-dev#5 SC-9) that a `.gdignore` would break; the harness script has no `class_name` and parses cleanly in consuming scans (observed 2026-12-29). Self-references inside the repo (AGENTS.md, roadmap docs, README) are swept and updated to the new layout. Every internal `res://` path and the README's mount instruction then hold exactly as written.

**Alternatives Considered & Why Discarded:**
- Parent-side remount + tracked symlink bridge (the earlier parent-side proposal) — discarded on the developer's explicit rejection (2026-12-29: "a symlink is a fucking script kiddie hack"): it works around the defect in the consumer instead of correcting it at the source it belongs to.
- Rewriting the plugin's internal paths to relative form — discarded: changes every script's content (violates pure-relocation), and absolute `res://addons/glulxe_gd/...` is the correct authoring form for a deployable plugin.
- Moving `docs/`/`test/` out of the repo — discarded: they are this project's own record surfaces (roadmap, harness) and belong with the repo.
- Leaving the layout and documenting the workaround — discarded: cements a self-introduced defect as the permanent convention.

**Key Design Decisions:**
1. Pure-rename restructure: the move commit's diff contains renames only; content bytes untouched.
2. `docs/.gdignore` only — `test/` stays visible for the harness consumption ground stated above.
3. Repo-root remains non-project (no `project.godot` is added); the repo is a plugin dir with docs, exactly the deployable shape.
4. Consumers re-sync their pointer to the restructure commit (inform7-godot-dev's records track that on their side).

**User Intent / Original Prompt:** Developer statements (2026-12-29, during inform7-godot-dev#5's setup):
- "why are you importing the submodule in such a fashion that does not match the deployment needed for a plugin in a godot project?"
- "you created the structure and layout" / "so it is a problem you introduced"
- "a symlink is a fucking script kiddie hack"
- "fix your errors" / "and continue work" / "in-scope: filing submodule spec and implementing for PR in the submodule"
Observed failures (2026-12-29): the parent's headless import and editor-scan captures (quoted in Root Cause) showing both the parent's and the plugin's own `res://addons/glulxe_gd/...` lookups failing under the nested layout.

## Not Included

- Consumer-side changes — the parent repo's mount rework, doc alignment, and #13's revision are their own records (inform7-godot-dev).
- Any plugin behavior or script-content change — the move is relocation only.
- New features, tests beyond the harness's existing stub, or roadmap content changes.

## Requirements

- R-1 (layout): The plugin's deployable content SHALL sit at the repo root — `plugin.cfg` at the root; no `addons/glulxe_gd/` nesting remains.
- R-2 (preservation): The restructure SHALL be pure relocation — the move commit's diff contains rename entries only; every internal `res://addons/glulxe_gd/...` path stays byte-identical; no content edit rides the move.
- R-3 (scan-exclusion): `docs/` SHALL carry a `.gdignore` marker; `test/` SHALL NOT (the harness-consumption ground, Key Design Decision 2).
- R-4 (self-references): The repo's own files referencing the old nested path SHALL be updated (or verifiably unaffected) so the repo reads standalone-true after the move; the README's mount instruction SHALL agree with the landed layout.
- R-5 (must-not-happen): No consuming project SHALL see the plugin registered twice or under a second path — exactly one `plugin.cfg` exists in the tree, and the repo root is the single registration surface.
- R-6 (unchanged-behavior): Git history SHALL record the restructure as renames, so blame/log continuity for the moved files survives.

## Cost Frame

- SC-1/SC-5: tree read-backs, seconds; skipping leaves the layout claim unverified — the whole defect persists.
- SC-2: diff + grep comparison, seconds; skipping leaves the pure-rename guarantee asserted, not demonstrated.
- SC-3/SC-4: file existence + sweep, seconds; skipping risks a broken harness path or stale self-references.
- SC-6: log --follow, seconds; skipping leaves rename continuity unproven for blame archaeology.

## Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | Plugin deployable content at the repo root | structural | `git ls-tree -r --name-only HEAD` read-back: `plugin.cfg` at root; `vm/`, `glk/`, `resources/`, `plugin.gd` at root; no `addons/` directory remains in the tree |
| SC-2 | Pure-rename move, paths byte-identical | structural | `git show --stat` / `git diff-tree --diff-filter` on the restructure commit vs its parent: zero `M` (modified-content) entries; `git grep "res://addons/glulxe_gd"` line set identical to the pre-move tip's set |
| SC-3 | Scan-exclusion markers as decided | structural | `test -f docs/.gdignore` passes at HEAD; `test -f test/.gdignore` fails (the deliberate absence) |
| SC-4 | Self-references updated; README agrees with layout | structural | grep sweep over the repo (excluding `.git`, `.issues/`): every remaining `addons/glulxe_gd` hit is the README's mount instruction (consumer-side, correct) or an updated self-reference; no stale claim that the repo's plugin content lives under `addons/` |
| SC-5 | Single registration surface | structural | `find . -name plugin.cfg -not -path './.git/*' -not -path './.issues/*'` yields exactly one path, the repo root |
| SC-6 | Rename-history continuity | structural | `git log --follow --oneline -- vm/GlulxeVM.gd` at the restructure commit lists the pre-move history entries through the rename |

> Full spec and plan artifacts: https://github.com/michael-conrad/inform7-godot/tree/issues-data/6/
> Artifacts pointer (AI-facing, branch-relative): `6/` on the `issues-data` branch.
