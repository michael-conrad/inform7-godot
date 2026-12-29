# Plan — inform7-godot#1: remove the stale 2007 cloak.ni sample from the submodule's test games

## Goal

Remove `test/games/cloak_of_darkness/` (the March-2007 canonical I7 text current Inform cannot compile) from the interpreter submodule, correcting every submodule-side reference to it, per [the spec](spec.md) (validated PASS 2026-12-29). The adopted sample's adoption itself is governed by the parent record michael-conrad/inform7-godot-dev#10 and is out of this plan's scope.

## Execution surface

Repository: inform7-godot (submodule checkout `dev/addons/glulxe_gd/`). Language/tools: none (content deletion + Markdown edits). Branch: a new feature branch off the submodule's trunk `main`; the trunk tip is verified live at branch time per the branch card. Parent-side pointer bump: none — that rides parent #10's route commit.

## Items (one per SC, dependency order)

### Item 1 — SC-1: the tree is deleted, diff contained
- **Deliverable:** `test/games/cloak_of_darkness/` no longer exists at HEAD (spec R-1/R-2 deletion clause).
- **RED:** `git -C dev/addons/glulxe_gd ls-files test/games/cloak_of_darkness` is non-empty (the failing current-state assertion).
- **GREEN:** `git -C dev/addons/glulxe_gd rm -r test/games/cloak_of_darkness`; stage the deletion in the item's commit.
- **Verification instrument (structural, no authored tests):** at the commit: `git -C dev/addons/glulxe_gd diff --stat <commit>^ <commit>` names only files under `test/games/cloak_of_darkness/` plus Item 2's enumerated surfaces, and `test -e test/games/cloak_of_darkness` fails at HEAD.

### Item 2 — SC-2: zero submodule-side test-story references remain (corrections only where a parent-side pointer belongs)
- **Deliverable:** the five reference surfaces carry corrections (spec R-2), covering every form of the reference: `NOTICE.md` (the "Cloak of Darkness test game" credit line — the submodule no longer ships the game; the credit rides the parent-side adoption), `README.md` (the example game bullet — corrected to point at the parent's test tree), `docs/roadmap/README.md` (the M2 sample references, including the "Cloak of Darkness build" exit-criterion prose — corrected to the parent-side adopted sample), `docs/roadmap/roadmap.yaml` (the M2 file list naming `test/games/cloak_of_darkness/cloak.ni` — corrected to the parent-side sample's file reference), `docs/spec/file-spec.md` (the game-folder row — corrected or removed).
- **RED:** `git -C dev/addons/glulxe_gd grep -in "cloak\.ni\|cloak_of_darkness\|cloak of darkness" -- . ":(exclude).issues"` returns hits (the failing current-state assertion; hit set includes the tree's own README, covered by Item 1's deletion).
- **GREEN:** targeted edits on exactly those five files, covering every pattern form (token forms and the spaced prose name); corrections that name the parent-side sample home are worded as pointers (no new verbatim-2007 provenance claim).
- **Verification instrument (structural):** the same `git grep` with the `.issues` exclusion returns zero hits at HEAD.

## Dependency order

Item 1 → Item 2 (the sweep only reaches zero after the tree's text leaves; the corrections are computed against the post-deletion state). Both land in one commit only if the branch-arrival sequencing allows; otherwise two commits, deletion first.

## Traceability

| Spec criterion | Plan item |
|---|---|
| SC-1 | Item 1 |
| SC-2 | Item 2 |

## Verification summary

Both SCs are structural instruments stated in the items; both execute at the commit, before the PR body claims readiness. No authored test files: the assertions are git-surface checks, not code tests — nothing enters a test tier, and the RED assertions are ephemeral observations, not committed artifacts.
