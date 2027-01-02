# Spec — Godot deck-alignment remediation (plugin repo, inform7-godot)

## 1. Intent and Executive Summary

**Problem Statement:** The plugin repository carries five defects verified 2027-01-02: (1) 31 engine-generated `.uid` sidecars exist in the worktree beside tracked `.gd` sources but ride in no commit — a mixed state the deck's VCS doctrine declares a defect; (2) its `.gitignore` carries three project-file entries (`project.godot`, `project.godot.uid`, `export_presets.cfg`) with no verified justification; (3) it lacks the `/.opencode/` ignore entry the root repo has; (4) four surfaces — the `.gitignore` comment, `AGENTS.md`, `README.md`, `docs/spec/file-spec.md` — carry the injected "no project files by design" rationale; (5) `docs/spec/glulxercise.md` restates the blanket gdmcp rule without the operational ground.

**Root Cause / Motivation:** The repo's guidance and ignore rules predate the deck's updated Godot surfaces, and parts of them encode premises the developer has declared false. The submodule must not be kept in a state that breaks its other consumers — especially when the parent project is re-cloned elsewhere and the submodule re-imported.

**Approach Chosen:** Commit the 31 `.uid` sidecars riding with their `.gd` sources per the deck's VCS doctrine; remove the three project-file ignore entries; add `/.opencode/`; replace the injected rationale on the four surfaces with the consumer-safety requirement stated alone — the tree must remain in a state that never breaks other consumers on re-clone and re-import, with no appearance claim and no design-intent narrative; keep the blanket gdmcp restatement in `glulxercise.md` and record its operational ground (the gdmcp edit path provides immediate compile feedback; hand-edits leave the co-resident editor stale). Deck surfaces are named, never linked, never path-cited.

**Alternatives Considered & Why Discarded:** (a) Keep the three ignore entries — discarded: the developer declared their premises false and no verified justification exists; false data is removed, not adjudicated. (b) Narrow the `glulxercise.md` gdmcp restatement to a script-file carve-out — discarded: the developer's observed failure (2027-01-02) shows the blanket rule is the correct local behavior; the divergence is recorded and the deck clarification requested upstream. (c) Ignore the submodule's `.opencode/` via `.git/info/exclude` — discarded: machine-local and lost on re-clone, the exact scenario the consumer-safety requirement guards.

**Key Design Decisions:** (1) sidecars commit with their sources, never gitignored — tradeoff: every editor touch of the addon tree produces sidecar churn in history, but UID-stable references are exactly what a re-importing consumer needs, and regenerated sidecars silently break UID references; (2) the official-list entries (`.godot/`, `*.translation`) stay as deck-sanctioned exclusions, and the build-artifact entries (`test/builds/`, `*.save`) stay as repo-local judgment exclusions under clause (d) with their recorded repo-local grounds — tradeoff: the ignore file remains mixed-scope rather than minimal, but removing the entries would re-open cache and build-artifact noise; (3) consumer-safety is the only stated rationale on the remediated surfaces — tradeoff: the docs grow terser about why the tree carries no project files, but no false claim survives to mislead a later reader or consumer; (4) the deck's rule-6 scope question for project-less repos is filed upstream and referenced by qualified issue number only — tradeoff: the repo-side records carry a named unresolved-deck-question dependency, but the repo's documentation never injects a deck link.

**User Intent / Original Prompt** (verbatim developer statements, 2027-01-02, session record):
- "follow the deck mandates" / "deck takes precedence"
- "the submodule must *NOT* be kept in a state that breaks other consumers of the submodule"
- "especially when the project is recloned elsewhere and the submodule is reimported"
- "why do you fucking insist on indicating the .gitignore needs these fictional entries or that I must approved or disapprove the inclusion of false data?" — false data is removed
- "the design intent the agent injected is false" — the injected rationale is expunged
- "at no point should you link to the deck directly in any documentation - this adds a dependency on a non-tracked sub-repo"
- "all other changes to the project must not inject false dependencies on the .opencode deck"
- "instructions need to be added to the root repo to add an agent runbook for setting up the ignored .opencode/ read-only folder in the root repo and in submodules should they not already be setup" — the developer directs the ignored `.opencode/` folder for the root and for submodules
- "the agent invariable munges .gd; .bdshader, and .cs texts as they aren't properly checked via the agent after authoring, the editor also starts prompting about needing to reload files in its buffers and starts operating with stale state, but the gdmcp tooling provides immediate compile feedback"

## 2. Not Included

- Root-repo files — separate spec `inform7-godot-dev#21` (sibling).
- The setup runbook — separate spec `inform7-godot-dev#22` (sibling); this spec delivers only the `/.opencode/` ignore line the runbook's coverage claim depends on.
- Deck revisions themselves — filed upstream as follow-up specs `michael-conrad/.opencode#2940` and `michael-conrad/.opencode#2941`.
- GDScript source style-audit against the deck's GDScript conventions — not part of this remediation.
- The submodule's roadmap specs and test content — untouched.

## 3. Requirements

- **R-1** The 31 engine-generated `.uid` sidecars SHALL be committed to the plugin repo, each riding with its `.gd` source in the same delivery cycle; none SHALL be gitignored.
- **R-2** The plugin `.gitignore` SHALL NOT contain the entries `project.godot`, `project.godot.uid`, or `export_presets.cfg`.
- **R-3** The plugin `.gitignore` SHALL contain `/.opencode/` — grounded in the developer's instruction that the ignored `.opencode/` folder applies to the root and to submodules, and in the deck-consumption boundary (the checkout is never committed) — and SHALL keep `.godot/`, `*.translation`, and the build-artifact entries unchanged.
- **R-4** The `.gitignore` comment, `AGENTS.md`, `README.md`, and `docs/spec/file-spec.md` SHALL drop the injected "no project files by design" rationale and SHALL state only the consumer-safety requirement: the repo's tree must remain in a state that never breaks its other consumers when a parent project is re-cloned and the addon re-imported. No file-appearance claim SHALL be stated.
- **R-5** `docs/spec/glulxercise.md` SHALL keep the blanket gdmcp restatement ("never hand-edit parent-owned Godot files") and SHALL record its operational ground in the same passage: the gdmcp edit path provides immediate compile feedback and hand-edits leave the co-resident editor stale.
- **R-6** (preservation) The plugin repo's remaining tracked content — sources, docs other than the named passages, roadmap, tests — SHALL remain unchanged.
- **R-7** (negation) The plugin repo's documentation SHALL NOT carry deck links or deck checkout path citations — the remediation's own edits included; deck surfaces are named, never linked, never path-cited.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | All 31 `.uid` sidecars are tracked, each beside its `.gd` source | structural | `git ls-files '*.uid'` in the plugin repo returns the same file set `git status --porcelain` reported as untracked (count 31, verified 2027-01-02), with no `.uid` missing |
| SC-2 | The three project-file entries are absent from the plugin `.gitignore` | structural | `grep 'project\.godot\|export_presets'` returns zero matches in the file |
| SC-3 | `/.opencode/` present; `.godot/`, `*.translation`, build entries intact | structural | `grep` over the file shows `/.opencode/` and the preserved entries |
| SC-4 | The four surfaces state consumer-safety only; the injected rationale and any appearance claim are absent | structural | `grep -i 'no Godot project files\|by design\|belong\|appear\|generat.*project\|creat.*project\|writes.*project'` returns zero matches across the four surfaces (the pattern family covers the current claim forms and rephrased appearance claims); `grep -i 'consumers'` finds the consumer-safety phrasing in each of the four |
| SC-5 | `glulxercise.md` keeps the blanket rule with the operational ground | structural | `grep` finds "never hand-edit parent-owned Godot files" and the ground phrases (compile feedback; stale) in `docs/spec/glulxercise.md` |
| SC-6 | No deck link or deck path citation appears in the plugin repo's documentation | structural | `grep '\.opencode'` (the bare token — it matches every citation form: checkout paths, the pull-command form, the config path, and the hosted URL) returns zero matches across the plugin repo's `README.md`, `AGENTS.md`, `NOTICE.md`, and `docs/` tree; the `.gitignore`'s `/.opencode/` entry is the sanctioned ignore line, not a citation — outside this instrument's scope |
| SC-7 | The delivery commit stages only the named files; no new untracked entries are introduced | structural | the staged set is exactly the `.uid` files plus the `.gitignore` hunk (and the doc hunks in their own commits); `git status --porcelain` shows no new untracked entries beyond the pre-existing untracked `.issues/` store mount — pre-existing workspace state, excluded from the check, not delivery work |

## 5. Dependencies

| Reference | Relationship | Status |
|---|---|---|
| `michael-conrad/.opencode#2940` (rule-6 scope clarification) | Non-blocking: the sidecar commits proceed under the doctrine's plain reading; the filing asks the deck to state the scope definitively | pending |
| `michael-conrad/.opencode#2941` (edit-doctrine clarification) | The recorded divergence in `glulxercise.md` cites this filing | pending |
| `inform7-godot-dev#21` (root remediation spec) | Sibling remediation; no shared files | pending |

## 6. Traceability

| Requirement | Success criteria |
|---|---|
| R-1 | SC-1, SC-7 |
| R-2 | SC-2 |
| R-3 | SC-3 |
| R-4 | SC-4 |
| R-5 | SC-5 |
| R-6 | SC-7 (staged-set scope), the diff scope at delivery |
| R-7 | SC-6 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| Plugin `.gitignore` | repo file | plugin repo root | bounded read 2027-01-02 |
| Plugin `AGENTS.md` | repo file | plugin repo root | bounded read 2027-01-02 |
| Plugin `README.md` | repo file | plugin repo root | bounded read 2027-01-02 |
| `docs/spec/file-spec.md` | repo file | plugin repo | bounded read 2027-01-02 |
| `docs/spec/glulxercise.md` | repo file | plugin repo | bounded read 2027-01-02 |
| Untracked `.uid` set (31 files) | repo state | plugin worktree | `git status --porcelain` 2027-01-02 |
| Root repo `.gitignore` | repo file | root repo | bounded read 2027-01-02 — line 20 `/.opencode/`, the root-side entry the plugin entry mirrors |
| Plugin repo store-mount state | repo state | plugin worktree | `git status --porcelain` 2027-01-02 — the `.issues/` store mount is pre-existing untracked workspace state, not delivery work |
| Deck-consumption boundary (deck, named not linked) | deck surface | the deck floor's deck-governance section (named, not linked) | bounded read 2027-01-02 — the checkout is read-only and never committed; the basis for the `/.opencode/` ignore entry |
| git-workflow-commit rule 6 (deck, `.uid`/exclusion doctrine) | deck surface, named not linked | deck checkout | bounded read 2027-01-02 |
| Godot tooling guideline (deck, edit doctrine) | deck surface, named not linked | deck checkout | bounded read 2027-01-02 |
| Developer statements (this spec's User Intent field) | session record | this session | verbatim, 2027-01-02 |

## 8. Cost Frame

- SC-1, SC-2, SC-3, SC-4, SC-5, SC-6 — acting: git-state and grep checks (seconds each); skipping: a missed `.uid`-tracking gap, a surviving false-data entry, an unadded ignore line, an unexpunged claim, an ungrounded rule, or a planted deck citation each persists unnoticed into the next clone — the failure classes this spec exists to end.
- SC-7 — acting: one staged-set review (seconds); skipping: a delivery commit sweeping unrelated untracked files into history — an irreversible-state defect; the stage-named-files check is the guard.

## 9. Edge Cases

- Condition: a `.uid` sidecar is regenerated by the editor between spec and delivery — Expected: the delivery re-checks the current untracked set against SC-1's verified count and stages what exists; a new sidecar rides with its source. Resolution: re-run the `git status --porcelain` comparison at delivery.
- Condition: the `.gitignore` edit and the sidecar commit land in one delivery — Expected: the `.uid` files are never blocked by a stale ignore rule at staging time. Resolution: the `.gitignore` hunk and the sidecars are verified staged together before commit.
- Condition: a consumer re-imports the addon after the remediation — Expected: the tree carries its `.uid` sidecars and no project-file artifacts, so the import completes without the editor treating the addon as a project. Resolution: SC-1 and SC-2 hold.

## 10. Completion gate

Every success criterion above passes before this deliverable is complete; partial implementation is not permitted.

🤖 Co-authored with AI: Build/Plan (deepseek-v4-pro)
