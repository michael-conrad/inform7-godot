# Plan — glulxe_gd#31 evergreen consumer wiki (opcode reference + AGENTS.md duty)

## 1. Goal

Implements `michael-conrad/inform7-godot#31`'s spec: an evergreen, agent-managed,
direct-commit, derived-view GitHub wiki for the `inform7-godot` plugin, whose first
concrete page is the opcode reference (all 150 Glulx opcodes — name, hex,
description, implementation status), plus the submodule-root `AGENTS.md` change
encoding the evergreen-wiki duty. Two artifact surfaces: the wiki checkout
(direct-publish, no PR) and the submodule repo tree (one AGENTS.md edit, landed
through the PR path for human merge).

## 2. Execution surface

- **Repository:** the submodule repo (`inform7-godot`), checked out at
  `dev/addons/glulxe_gd/` inside the parent workspace. The wiki is a foreign clone
  of `inform7-godot.wiki.git` provisioned as a **gitignored sub-repo under the
  parent workspace tree at `.tools/wikis/inform7-godot.wiki/`** (never a submodule;
  the ignore coverage is verified before the clone lands, per the wiki-operations
  provisioning reference — the checkout must never be committable by either repo).
  It is chosen deliberately outside the submodule tree so the spec's SC-8
  preservation ("only tracked change in the submodule is the AGENTS.md edit") holds
  without touching the submodule's `.gitignore`.
- **Branch (PR surface only):** a feature branch in the submodule repo created per
  the git-workflow-branch card at implement time (the wiki surface takes no
  branches — direct-commit to the checkout's single default branch per R-6/SC-5).
- **Environment facts:** `gh` authenticated (logged in, CLI auth status at session
  start); `opcodes.h` and `vm/GlulxeVM.gd` read as the derivation sources; no CI
  exists — verification is local, per the parent AGENTS.md.
- **Contingency:** if the `.wiki.git` clone or first push fails because the wiki has
  never been initialized, the failure is surfaced honestly as the instrument's own
  output and the cycle halts for that item with evidence (cannot-continue,
  report-with-evidence-and-halt) — never silently worked around.

**Boundary exclusions** (with grounds):
- The parent repository's own wiki — sibling spec `michael-conrad/inform7-godot-dev#19`; not this item's scope.
- The in-tree source-of-truth files (`reference/upstream/opcodes.h`, `docs/roadmap/*`, `vm/GlulxeVM.gd`) — preservation (SC-8/R-9); the wiki derives from them.
- Any runtime/VM code, `.gitignore` edits in either repo, CI, or wiki→submodule conversion — out of spec §2's exclusions.
- The spec's `michael-conrad/inform7-godot-dev#19` mirror-side work — parent scope, not here.

## 3. Items — one item per success criterion

Coverage note (stated once, here): the spec's eight SCs are covered by five items —
SC-2, SC-3, and the page-content half of SC-6 are three assertions over one
published artifact (the Opcode page), so its item carries all three instruments;
SC-5 is realized by the procedure items 1–4 commit under (no branch ever created)
and verified explicitly at items 1 and 4; no item bundles two *editable* concerns.

- **Item 1 — Provision and publish the wiki skeleton.** *(implements SC-1, SC-5)*
  - **Deliverable:** a wiki checkout at `.tools/wikis/inform7-godot.wiki/` (provisioned by the ladder: probe → ignore-coverage check → clone → keep), with `Home.md` and `_Sidebar.md` published by direct push to the checkout's single default branch. `_Sidebar.md` is a stub at this stage (links land at item 4).
  - **RED:** no checkout exists at the path (verified: no `*.wiki.git`/`.wiki` checkout anywhere in the workspace, 2026-12-31) and the remote wiki carries no pages.
  - **GREEN:** ignore coverage verified first; clone; author `Home.md` + `_Sidebar.md` stub; single commit; push (never force).
  - **Tier marks:** no authored tests; instruments are fact checks.
  - **Instrument:** `gh api repos/michael-conrad/inform7-godot --jq .has_wiki` → `true`; checkout contains `Home.md` and `_Sidebar.md`; `git -C .tools/wikis/inform7-godot.wiki branch -a` lists exactly one branch.
  - **Guard:** the parent workspace tree stays clean of the checkout as tracked content — `git -C <parent> status --porcelain` and `git -C dev/addons/glulxe_gd status --porcelain` show no new entries carrying the wiki (the ignore entry precedes the clone; the checkout lives under the parent's already-ignored `.tools/`).

- **Item 2 — Publish the Opcode page.** *(implements SC-2, SC-3, and the page-content half of SC-6)*
  - **Deliverable:** wiki page `Opcodes.md` — 150 rows, each with non-empty name, hex, description, and status; status derived mechanically from `vm/GlulxeVM.gd`'s `register(0x…)` calls ("implemented" ×15 — 0x110, 0x111, 0x10–0x1E; "not implemented" ×135); descriptions authored with citations added at item 3 (plain one-line prose here); the fixed column schema stated at the top of the page.
  - **RED:** `Opcodes.md` absent from the synced remote tip.
  - **GREEN:** author + single commit + push.
  - **Tier marks:** no authored tests; instruments are fact checks.
  - **Instrument:** read the page — row count equals 150; every row's four fields non-empty; the parsed (name, hex) multiset equals the parsed `opcodes.h` `#define op_…` set; the "implemented" set equals the `register(0x…)` set extracted from `vm/GlulxeVM.gd` and the other 135 read "not implemented"; the fixed column schema is stated on the page (a fixed column order and a documented heading line).
  - **Guard:** the in-tree derivation sources are untouched during authoring (run the SC-8 diff check at cycle time; per spec R-9).

- **Item 3 — Cite every opcode description.** *(implements SC-4)*
  - **Deliverable:** `Opcodes.md`'s 150 description cells each carry a cited basis (Glulx 4.0.0 spec section, glulxe source comment, or a recorded derivation note) — a citation pass over the item-2 table, delta-limited to the description cells' citation tokens.
  - **RED:** descriptions lack citations (true against item 2's published state).
  - **GREEN:** citation pass; single commit; push.
  - **Tier marks:** no authored tests; instrument is a fact check.
  - **Instrument:** read the page — zero uncited description cells.
  - **Guard:** re-run item 2's instrument — the row count, name/hex multiset, and status column are byte-stable outside the citation deltas.

- **Item 4 — Curate navigation and verify the stable-structure contract.** *(implements SC-5, SC-6)*
  - **Deliverable:** `_Sidebar.md` curates stable page links (Home, Opcodes) in fixed order; page names and headings recorded as the stable set; direct-commit state re-affirmed.
  - **RED:** `_Sidebar.md` (item-1 stub) lacks the page links, so navigation does not resolve — true against item 3's state.
  - **GREEN:** curate `_Sidebar.md`; single commit; push.
  - **Tier marks:** no authored tests; instruments are fact checks.
  - **Instrument:** read `_Sidebar.md` and the pages — links resolve to the stable page names; `git -C <checkout> branch -a` lists exactly one branch.
  - **Guard:** re-run items 2–3's instruments — page content unchanged by the sidebar edit.

- **Item 5 — Encode the evergreen duty in AGENTS.md; final preservation check.** *(implements SC-7, SC-8)*
  - **Deliverable:** the submodule-root `AGENTS.md` gains an evergreen-wiki duty section stating the four elements — agent ownership of freshness, the derivation rule (derived from in-tree source + agent-determined consumer additions, never a second source of truth), the refresh-on-source-change obligation (direct commit, after the tree change, no branch), and the direct-commit / agent-managed rule; then the cycle's final `git diff` assertion.
  - **RED:** the current `AGENTS.md` (read in full, 2026-12-31) carries no evergreen-wiki duty.
  - **GREEN:** add the duty section as the item's only in-tree edit on the feature branch; single commit; the submodule's PR carries it.
  - **Tier marks:** no authored tests; instruments are fact checks.
  - **Instrument:** read `AGENTS.md` — the duty section present, all four elements named; then `git -C dev/addons/glulxe_gd diff <base>` — `AGENTS.md` changed, nothing else.
  - **Guard:** the wiki checkout and both repos' working trees stay otherwise clean — the item never touches the wiki (its content is already published) nor any in-tree file beyond `AGENTS.md`.

## 4. Dependency order

Item 1 → 2 → 3 → 4 → 5. Item 2 needs the checkout (item 1's checkout is its publish
surface and its commit is item 2's RED precondition: `Opcodes.md` absent from the
synced tip). Item 3 needs item 2's published table to run its RED against. Item 4
needs item 2–3's pages to exist so the sidebar's links resolve to real pages. Item 5
last, so the AGENTS.md edit's final preservation check (`git diff` = AGENTS.md only)
asserts a fully-landed cycle — the AGENTS.md edit does not depend on the wiki items,
but it must be verified against their completed state: the preservation check is the
cycle's closing assertion. No item's RED or GREEN depends on a later item.

## 5. Deferrals

- The wiki pages' exact prose (headings' wording beyond the fixed schema, description
  phrasing beyond citation discipline) — owned by the spec's agent-determination
  requirement (R-5); resolved during items 2–3 under the spec's constraints, not here.
- The feature branch's name and the PR's title/body — owned by the git-workflow-branch
  and git-workflow-pr cards at the stages that own them, not pre-decided here.
- Parent workspace tooling for the wiki checkout's location is decided here (`.tools/wikis/inform7-godot.wiki/`); no re-decision later.

## 6. Traceability

| Item | Implements |
|---|---|
| Item 1 | SC-1, SC-5 |
| Item 2 | SC-2, SC-3, SC-6 (page content) |
| Item 3 | SC-4 |
| Item 4 | SC-5, SC-6 |
| Item 5 | SC-7, SC-8 |

Every SC is covered (SC-1 I1; SC-2 I2; SC-3 I2; SC-4 I3; SC-5 I1+I4; SC-6 I2+I4; SC-7 I5; SC-8 I5); every item traces (no orphans).

## 7. Verification summary

- **Fact checks at cycle time (per item):** the per-item instruments above, run as each item's own check with real output captured.
- **Recorded dispatches:** two fresh-context reviews — this plan's validation dispatch (against the plan validation standards) and the implementation's verify dispatch (against the spec's SC set, fresh-context, after all items land). Neither is a default-run test; both are dispatch evidence.
- **Authored tests:** none — the deliverable is documentation + agent-instruction content; no test files are created by any item.
- **PR-check-time runs:** the sanctioned test-framework run for the submodule's suite is executed at implement time through the parent repo's documented framework (build-tooling exclusivity — the parent's wrappers, never a submodule-local toolchain), with captured output for the PR gate.
- **Unobserved failure modes, closed over:** (a) stale wiki status after a later tree change — unobserved at cycle time by design; the AGENTS.md duty (SC-7) is the mechanism, and the spec's edge case routes post-delivery drift to it; (b) wiki-hosting/rendering differences (GitHub's Gollum rendering) — not executable locally without Docker; the wiki-operations card's diff-review-before-push discipline is the reviewer-judgment route at item commit time; (c) semantic drift between description prose and the spec's citation discipline — covered by the item-3 instrument and the verify dispatch's reviewer judgment.

## 8. Status boundary

No STATUS fields, completion markers, or progress indicators appear in this body.
Implementation state lives in the pipeline; the issue's validation record owns the
loop history.
