# Spec — Repo layout: restructure the root to the deployable plugin layout

## Intent and Executive Summary

**Problem Statement:** This repository is consumed by parent Godot projects as the glulxe_gd plugin — its own README instructs `git submodule add <this-repo-url> addons/glulxe_gd`, and the plugin's scripts use absolute `res://addons/glulxe_gd/...` paths internally. But the repo root is **not** the plugin directory: `plugin.cfg`, `vm/`, `glk/`, `resources/`, `plugin.gd` live one level down under `addons/glulxe_gd/`, while `docs/`, `test/`, `AGENTS.md`, `NOTICE.md`, `README.md` sit at the root. No mount arrangement of this layout makes the plugin resolve at `res://addons/glulxe_gd/` with the repo's other content invisible to the consuming project.

**Root Cause / Motivation:** The layout was authored by this project's own earlier agent sessions — a self-introduced defect, now corrected at its source rather than worked around in consumers. Evidence (2026-12-29, parent-side headless import during inform7-godot-dev#5's setup): `SCRIPT ERROR: Parse Error: Preload file "res://addons/glulxe_gd/vm/GlulxeVM.gd" does not exist` on the parent's references, and identically the plugin's own internal preloads (e.g. `GlulxeVM.gd:23` preloading `res://addons/glulxe_gd/vm/GlulxMemory.gd`) fail under the nested mount. The consuming-side record is inform7-godot-dev#13; this record owns the source-side correction.

**Approach Chosen:** Move the plugin's deployable content (`addons/glulxe_gd/plugin.cfg`, `plugin.gd`, `plugin.gd.uid`, `vm/`, `glk/`, `resources/`) to the repository root in **two commits**: (1) the **pure-move commit** — renames only, every file's content byte-identical to its pre-move state (`R100` similarity, no added/modified lines); (2) the **content commit** — the additive and update content (`docs/.gdignore`, the self-reference updates R-4 names, and nothing else). `docs/` and `test/` remain in the repo: `docs/` gains a `.gdignore` marker (never consumed by a project), while `test/` stays scan-visible **deliberately** — the parent's harness entry (`scripts/run_tests.sh`, inform7-godot-dev) loads the stub at `res://addons/glulxe_gd/test/harness/turn_diff.gd`, a surface executed this session (2026-12-29: `scripts/run_tests.sh` → exit 2 with the deliberate stub message; capture `/tmp/opencode/runtests.log`, parent workspace) that a `.gdignore` would break. Self-references inside the repo are swept and updated in the content commit. Every internal `res://` path and the README's mount instruction then hold exactly as written.

**Alternatives Considered & Why Discarded:**
- Parent-side remount + tracked symlink bridge (the earlier parent-side proposal) — discarded on the developer's explicit rejection (2026-12-29: "a symlink is a fucking script kiddie hack"): it works around the defect in the consumer instead of correcting it at the source it belongs to.
- Rewriting the plugin's internal paths to relative form — discarded: changes every script's content (violates pure-relocation), and absolute `res://addons/glulxe_gd/...` is the correct authoring form for a deployable plugin.
- Moving `docs/`/`test/` out of the repo — discarded: they are this project's own record surfaces (roadmap, harness) and belong with the repo.
- Leaving the layout and documenting the workaround — discarded: cements a self-introduced defect as the permanent convention.

**Key Design Decisions:**
1. Two-commit restructure: pure-move commit (renames only, `R100`) then a content commit (`.gdignore`, self-reference updates) — the preservation facts are auditable per commit; the tradeoff is a one-commit window in which the self-references still name the old nested layout while the files have moved (the stale-doc window between the two commits), accepted for the auditability it buys.
2. `docs/.gdignore` only — `test/` stays visible for the harness-consumption ground stated above (the parent's harness entry was executed this session, exit 2 + stub message, capture `/tmp/opencode/runtests.log`; no parse-cleanliness claim is made about the harness script — its scan-visibility is decided by consumption, not by content inspection).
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
- R-2 (preservation): The restructure SHALL be pure relocation — the pure-move commit's diff contains rename entries only, every entry `R100` (content byte-identical to its pre-move state); every internal `res://addons/glulxe_gd/...` path stays byte-identical; no content edit rides the move commit.
- R-3 (scan-exclusion): `docs/` SHALL carry a `.gdignore` marker; `test/` SHALL NOT (the harness-consumption ground, Key Design Decision 2).
- R-4 (self-references): The repo's own files referencing the old nested path SHALL be updated (or verifiably unaffected) so the repo reads standalone-true after the move; the README's mount instruction SHALL agree with the landed layout. The admissible residual set is enumerated by SC-4.
- R-5 (must-not-happen): No consuming project SHALL see the plugin registered twice or under a second path — exactly one `plugin.cfg` exists in the tree, and the repo root is the single registration surface.

## Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | Plugin deployable content at the repo root | structural | `git ls-tree -r --name-only HEAD` read-back: `plugin.cfg` at root; `vm/`, `glk/`, `resources/`, `plugin.gd` at root; no `addons/` directory remains in the tree |
| SC-2 | Pure-rename move, paths byte-identical | structural | `git diff-tree -r -M --name-status <pre-move tip> <pure-move commit>`: every entry has status `R` with similarity `100` (no `M`, no `D`/`A` outside the rename set, no `R` below 100); `git grep "res://addons/glulxe_gd"` line set at the move commit identical to the pre-move tip's set |
| SC-3 | Scan-exclusion markers as decided | structural | `test -f docs/.gdignore` passes at the restructure tip; `test -f test/.gdignore` fails (the deliberate absence) |
| SC-4 | Self-references updated; README agrees with layout | structural | grep sweep over the repo for `addons/glulxe_gd`, excluding the `.git` directory, the `.git` gitdir-pointer file, and `.issues/`: every hit belongs to the enumerated admissible set — (a) consumer-side mount/deployment statements that remain true unchanged: `README.md`'s three hits — :20 (mount statement), :25 (`git submodule add` instruction), :30 (harness invocation line) — plus `NOTICE.md`'s contract line and `docs/spec/file-spec.md`'s placement assumptions and harness invocation (:8, :11–12, :41, :44); (b) the plugin scripts' preserved internal `res://addons/glulxe_gd/...` path lines (R-2's byte-identical set); (c) the harness comment line (`test/harness/turn_diff.gd:5`). Any hit outside the set — in particular the stale internal-layout references previously at `docs/roadmap/roadmap.yaml` (:9,:18,:27,:32), which name the repo's own nested file locations — is a finding; those are the content commit's update targets and must not remain |
| SC-5 | Single registration surface | structural | `find . -name plugin.cfg -not -path './.git/*' -not -path './.issues/*'` yields exactly one path, the repo root |

## Dependencies

| Reference | Relationship | Status |
|---|---|---|
| inform7-godot-dev#13 (consuming-side mount record) | sibling record owning the consumer's re-sync; this repo's restructure is its prerequisite | open (parent repo) |
| inform7-godot-dev#5 (M0 dev-folder setup) | the evidence source for the failure shape (import/scan captures, 2026-12-29) | open (parent repo) |
| None within this repo | — | — |

## Traceability

| Requirement | Verified by |
|---|---|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3 |
| R-4 | SC-4 |
| R-5 | SC-5 |

## Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| Current nested layout (the defect) | code | `addons/glulxe_gd/` tree at `890b319` | read 2026-12-29 |
| Parent-side failure captures (both error shapes) | log | `/tmp/opencode/launch-editor-5.log` (parent workspace) | read 2026-12-29 |
| README mount instruction | doc | `README.md` | read 2026-12-29 |
| Harness stub consumption path | code | `test/harness/turn_diff.gd` + parent `scripts/run_tests.sh` | read 2026-12-29; executed once this session — `scripts/run_tests.sh` exit 2 + stub message, capture `/tmp/opencode/runtests.log` (2026-12-29) |
| Repo self-references carrying the nested path (the R-4 update set) | doc | `NOTICE.md` (:8), `docs/roadmap/roadmap.yaml` (:9,:18,:27,:32), `docs/spec/file-spec.md` (:8–44) | read 2026-12-29 (grep-verified at `890b319`; `AGENTS.md` and `docs/roadmap/README.md` carry none) |

## Cost Frame

- SC-1/SC-5: tree read-backs, seconds; skipping leaves the layout claim unverified — the whole defect persists.
- SC-2: diff + grep comparison, seconds; skipping leaves the pure-rename guarantee asserted, not demonstrated.
- SC-3/SC-4: file existence + sweep, seconds; skipping risks a broken harness path or stale self-references.

## Edge Cases

| Condition | Expected behavior | Resolution |
|---|---|---|
| Untracked `.uid` files move with their scripts | they relocate as untracked artifacts; never committed | leave untracked (the repo's established disposition) |
| `docs/` gains `.gdignore` while a consumer referenced a docs file via res:// | no consumer *known* references docs files via res:// — the named sources establish only the parent's harness reference (`test/`, not `docs/`); the claim is recorded scoped, not universal | the marker is trivially removable; the residual is accepted and recorded here |
| The parent's harness path (`res://addons/glulxe_gd/test/harness/turn_diff.gd`) must keep working post-restructure | test/ stays scan-visible; the res path resolves to the repo root's `test/harness/turn_diff.gd` after consumers re-sync | the consumer-side verification belongs to inform7-godot-dev#13's instruments |
| The submodule's issue store `.issues/` untracked at the root | travels with the checkout, never committed | unchanged disposition |

## Completion gate

Every success criterion SC-1 … SC-5 passes before this deliverable is complete; partial restructuring is not permitted.

🤖 Co-authored with AI: build/plan agent (deepseek-v4-pro)
