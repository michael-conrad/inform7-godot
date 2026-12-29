# Plan — glulxe_gd#6: restructure the repo root to the deployable plugin layout

## Goal

Execute the validated spec (`dev/addons/glulxe_gd/.issues/6/spec.md`) entirely inside the **inform7-godot** repository: move the plugin's deployable content (`addons/glulxe_gd/plugin.cfg`, `plugin.gd`, `plugin.gd.uid`, `vm/`, `glk/`, `resources/`) to the repo root in a pure-move commit (renames only, `R100`), then a content commit (`docs/.gdignore` + the self-reference updates), so the repo root *is* the plugin directory and every consumer mounts it the deployable way. Submodule content is authored **inside the submodule repo** on its own feature branch; the parent repo's pointer and records are untouched by this plan (they re-sync on their own records after merge).

## Execution surface

- Repository: `michael-conrad/inform7-godot` (the submodule repo — this plan's files land there, per the developer's scope "filing submodule spec and implementing for PR in the submodule"). Branch: `feature/6-deployable-plugin-root`, cut from the submodule's remote trunk tip `890b319` (live-verified at-tip 2026-12-29).
- Working context: the checkout mounted at `dev/addons/glulxe_gd/` in the parent workspace; git operations run with `git -C dev/addons/glulxe_gd`. The submodule's own issue store (`.issues/` in that checkout, untracked) and engine-generated `.uid` artifacts stay untracked throughout.
- Boundary exclusions: no parent-repo file is touched (the parent's `run_tests.sh`, `project.godot`, docs are #13/#5's surfaces); no plugin script content changes (pure relocation); no `project.godot` is added (the repo stays a plugin dir); the `.issues/` store is never committed or ignored.

## Items

- **I-1 — Pure-move commit (R-1, R-2, R-5, SC-1, SC-2, SC-5)**
  - Deliverable: one commit on the feature branch moving the five tracked plugin units (`plugin.cfg`, `plugin.gd`, `vm/`, `glk/`, `resources/`) to the repo root with content byte-identical to the pre-move state, plus the plain relocation of the untracked `plugin.gd.uid` (untracked before and after — the spec's move set names it; it is never committed).
  - RED: at `890b319`, `plugin.cfg` sits at `addons/glulxe_gd/plugin.cfg` (verified live); `git ls-tree -r --name-only HEAD` shows the `addons/` nesting; SC-5's registration surface is not the repo root.
  - GREEN: `git -C dev/addons/glulxe_gd mv addons/glulxe_gd/plugin.cfg addons/glulxe_gd/plugin.gd addons/glulxe_gd/vm addons/glulxe_gd/glk addons/glulxe_gd/resources .` (the five tracked units; the `.uid` files inside `vm/`, `glk/`, `resources/` travel with their directory moves as untracked), then plain `mv addons/glulxe_gd/plugin.gd.uid plugin.gd.uid` (untracked relocation — never `git add`-ed), then `rmdir addons/glulxe_gd addons` (fails loudly if anything was left behind — the non-destructive removal guard); commit as the pure-move commit.
  - Tier marks: instrument class — fact check (diff-tree read-back); no authored test.
  - Instrument: `git diff-tree -r -M --name-status 890b319 <move-commit>`: every entry status `R` with similarity `100`; `git grep "res://addons/glulxe_gd"` line set identical between `890b319` and the move commit; `find . -name plugin.cfg -not -path './.git/*' -not -path './.issues/*'` yields exactly one path — the repo root (SC-5 at the move commit).
  - Guard: `git -C dev/addons/glulxe_gd status --porcelain` shows the untracked set unchanged (`.issues/` + the `.uid` files, relocated not lost) and no tracked change beyond the five moved units; `rmdir` is the only removal form (no `rm -rf` anywhere in the sequence); no file outside the enumerated set is moved.

- **I-2 — Content commit (R-3, R-4, SC-3, SC-4)**
  - Deliverable: `docs/.gdignore` added; the stale internal-layout references in `docs/roadmap/roadmap.yaml` (:9,:18,:27,:32) updated to the root layout; `docs/spec/file-spec.md`'s internal-layout statements that describe the repo's own file locations updated where stale (its consumer-side placement statements stay per SC-4's admissible set); `NOTICE.md`/`README.md` verified untouched (their hits are admissible residual); commit as the content commit.
  - RED: at the move commit, the sweep shows `roadmap.yaml`'s four hits naming the nested layout as the repo's own locations (verified live at `890b319`); `test -f docs/.gdignore` fails.
  - GREEN: add `docs/.gdignore`; rewrite the four roadmap.yaml lines to the root layout; adjust file-spec.md's internal-layout wording; commit.
  - Tier marks: instrument class — fact check (existence + sweep); no authored test.
  - Instrument: `test -f docs/.gdignore` passes and `test -f test/.gdignore` fails at the content commit; the SC-4 sweep — `grep -rn "addons/glulxe_gd" --exclude-dir=.git --exclude-dir=.issues --exclude=.git .` (the `.git` gitdir-pointer file excluded alongside the directories) — yields hits only in the enumerated admissible set — README :20/:25/:30, NOTICE :8, file-spec :8/:11–12/:41/:44, `GlulxeVM.gd`'s preserved res:// line, `turn_diff.gd`'s comment — with `roadmap.yaml`'s stale hits gone.
  - Guard: no admissible-set file is edited (README, NOTICE untouched — diff-checked); no plugin script is edited (the content commit's diff touches only `docs/`).

## Dependency order

I-1 → I-2 (closure).

Reasons: the move must exist before the self-references can be updated truthfully (I-2's rewrite names the landed layout); I-2's `.gdignore` and rewrites belong after the move commit so the pure-rename audit (I-1's R100 instrument) reads a clean per-commit boundary; SC-5's single-registration check runs inside I-1's instrument (the registration surface is decided by the move, not by the content commit). No cycles.

## Deferrals

- The consumer-side re-sync (parent pointer bump, #13's revised instruments, #5's boot-chain resumption) → the parent repo's own records; this plan states the dependency but performs nothing parent-side.
- Whether the untracked `.uid` files should eventually be gitignored in this repo → not this work's decision; they remain untracked (the spec's established disposition).
- Git history shape at PR: the two commits (pure-move + content) stay as-is — the PR carries both, squash decision is the maintainer's at merge; no per-issue squash requirement applies (one issue, one PR).
- No deferred decisions otherwise: every spec SC's implementation route is stated by the spec's instruments.

## Traceability

| Item | SC(s) |
|---|---|
| I-1 | SC-1, SC-2, SC-5 |
| I-2 | SC-3, SC-4 |

## Verification summary

- All items verify through fact checks (diff-tree, grep sweeps, existence tests, find) — no authored test files exist; the spec's instrument set is the verification surface.
- Cycle-time runs: I-1's three checks (diff-tree `R100` name-status, the res:// line-set grep, the `find` plugin.cfg) and I-2's two checks (the `docs/.gdignore`/`test/.gdignore` existence pair, the SC-4 sweep) all execute in this session with captured output. PR-check time: the SC-4 sweep re-runs at verify time against the final tip.
- Failure modes the instrument set does not observe: a content edit disguised as a rename with `R100` reported wrongly by git (caught by the res:// line-set grep plus the diff-tree `R100` check in I-1, and by the fresh-context verify dispatch); a consumer-side doc statement drifting stale after merge (caught by the parent-side records' instruments — out of this plan's surface).
