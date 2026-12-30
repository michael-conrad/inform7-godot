# Plan — roadmap toolchain documentation fix (inform7-godot#13)

## Goal

Implements the approved spec for `inform7-godot#13`: correct four documentation
surfaces in this repository — `docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml`,
`docs/spec/glulxercise.md`, `docs/spec/changes-to-date.md` — so every M0
glulxercise-build toolchain statement is executable (routes named, install command
present) and truthful (packaged vs installed; no completion claims for unbuilt work;
D7's false packaging claim corrected via a new dated entry, D7 itself byte-unchanged).
Seven items, one per spec success criterion SC-1–SC-7; docs-only, no code change.

## Execution surface

- **Repo:** the `inform7-godot` submodule working tree (`dev/addons/glulxe_gd`,
  `github.com/michael-conrad/inform7-godot`); the parent repo receives only the
  post-merge pointer bump (out of scope here).
- **Branch:** the feature branch `git-workflow-branch` creates off the submodule's
  trunk tip at implementation start; one atomic commit per item (item N's commit is
  item N+1's RED precondition).
- **Environment facts the items rely on** (verified 2026-12-30, re-gated below):
  parent `scripts/provision-inform.sh` is committed on the parent trunk (merged PR
  #18, sibling issue `inform7-godot-dev#17` closed as completed) and pins latest
  Inform 7 stable v10.1.2 into the gitignored `.tools/inform/bin/`; apt landscape:
  `inform6-compiler` 6.42-1build1 packaged, not installed; `inform6-library` 6.12.6;
  no inform7 package; `cheapglk` unpackaged (empty policy and search); `glulxe`
  0.6.1-1build1 packaged, not installed.
- **Pre-implementation gate (spec §9 edge cases):** before item 1, re-verify against
  live facts: (a) the apt pins, (b) the I7 release pin, (c) that
  `test/games/glulxercise/` is still absent from the tree. A drift revises the
  affected SC elements in place per the spec §9 §Edge-Cases resolution route
  (revision recorded in the issue's validation record, then re-validated) before the
  affected item proceeds — the plan never re-derives the criteria itself.
- **Boundary exclusions:** no GDScript or test content (the spec's Not-Included bars
  toolchain installation, glulxercise vendoring/build/baseline, and any M1–M7
  roadmap content beyond M0's toolchain wording); no parent-repo file changes (the
  parent's `repo-setup.md` and scripts belong to the sibling, already landed); no
  rewrite of D7's own text (preservation is SC-5's diff instrument and item 6's
  guard); no change to any file other than the four named docs files.

## Items

**Item 1 (SC-1 — README M0 toolchain prerequisite).**
- **Deliverable:** the M0 baseline item in `docs/roadmap/README.md` (the section's
  one unchecked bullet — the baseline item, line 11 — after three checked bullets)
  states the glulxercise-build toolchain with every route's
  install command: target-source route = latest Inform 7 stable (v10.1.2,
  `ganelson/inform`), provisioned by the parent's `scripts/provision-inform.sh` into
  the gitignored `.tools/inform/bin/`; fallback = apt `inform6-compiler` with
  `sudo apt install inform6-compiler`; plus the statement that apt carries no
  inform7 package.
- **RED:** reading the M0 item shows it prescribes "build with apt
  `inform6-compiler`" with no install command, no target-source route, and no
  no-inform7 statement — the assertion "every named route carries an install command
  and the provender route is stated" fails against the current text.
- **GREEN:** rewrite that bullet's toolchain clause to carry the named elements;
  minimal change, no other line of the file touched.
- **Tier marks:** no authored tests (docs-only change); instrument class = fact
  check.
- **Instrument:** read `docs/roadmap/README.md`; verify each named element — v10.1.2,
  `ganelson/inform`, parent `scripts/provision-inform.sh`, `.tools/inform/bin/`,
  `sudo apt install inform6-compiler` as a command-shaped string, the
  no-inform7-in-apt statement — appears in the M0 item.
- **Guard:** R-7 preservation — the edit is confined to the M0 baseline bullet;
  M1–M7 text and the exit line untouched; verified here by a post-edit read re-run
  before committing, re-checked globally by item 7's hunk sweep.

**Item 2 (SC-2 — README builder roles).**
- **Deliverable:** the same M0 baseline bullet additionally names the provisioned
  bundled inform6 as the glulxercise builder with the `.tools/inform/bin/inform6 -G`
  invocation, and states apt `inform6-compiler` 6.42 as the fallback only.
- **RED:** reading the M0 item shows apt as the build route with no
  primary/fallback roles, no bundled-inform6 invocation, and no 6.42 figure — the
  assertion "the builder is named with its invocation and apt appears as fallback
  only with its version" fails against the current text.
- **GREEN:** extend the toolchain clause item 1 produced (same bullet, same
  confinement).
- **Tier marks:** no authored tests; instrument class = fact check.
- **Instrument:** read the M0 item; verify the primary/fallback roles (apt stated as
  fallback only), the 6.42 figure, and the `.tools/inform/bin/inform6 -G`
  invocation.
- **Guard:** same confinement as item 1 — the edit touches only the M0 baseline
  bullet; re-checked globally by item 7.

**Item 3 (SC-3 — roadmap.yaml m0 description).**
- **Deliverable:** the `m0-bootstrap-oracle` item's `description` in
  `docs/roadmap/roadmap.yaml` drops every completion claim and states the remaining
  M0 work as pending (glulxercise vendoring, build, baseline run), naming the same
  toolchain routes as the README twin.
- **RED:** reading the yaml shows the description claims "glulxercise vendored +
  built (apt inform6-compiler) + baseline 'all' run green" while
  `test/games/glulxercise/` is absent from the tree — the assertion "no completion
  claim for unbuilt work" fails against the current text. (The file as it stands
  also does not load as YAML: `yaml.safe_load` exits 1 at line 7, column 61 — the
  unquoted `inform7-godot-dev:` colon-inside-space inside the m0 description plain
  scalar, the exact field this item edits.)
- **GREEN:** rewrite the description's glulxercise clause to the pending-remaining
  work with the twin routes, and emit the rewritten description as a YAML-safe
  scalar — blockquote-folded or double-quoted so its colons parse — repairing the
  existing line-7 parse blocker inside the same field; no other yaml item touched.
- **Tier marks:** no authored tests; instrument class = fact check.
- **Instrument:** read `docs/roadmap/roadmap.yaml`; verify the completion claims
  ("vendored", "built", "baseline ... green") are absent, the pending statement is
  present, the twin routes are present — and that the file parses as YAML after the
  item's edit: a Python `yaml.safe_load` of the file exits 0 (before the edit it
  exits 1 at line 7, fixing the pre-existing parse failure the edit rewrites away).
- **Guard:** confinement to the m0 item's description field — the other
  `items:` entries and `acceptance:`/`files:` fields are untouched; re-checked by
  item 7.

**Item 4 (SC-6 — twin consistency).**
- **Deliverable:** whatever minimal reconciliation `docs/roadmap/README.md` and
  `docs/roadmap/roadmap.yaml` need so M0's toolchain routes, versions, and
  completion-state wording agree between the two.
- **RED:** running the twin comparison over items 1–3's edits — comparing the M0
  route/versions/completion-state wording in both files — fails if any of the three
  twin facets diverge; asserted against the item 1–3 state.
- **GREEN:** reconcile the disagreeing wording inside the two M0 passages only
  (a facet already consistent receives no edit).
- **Tier marks:** no authored tests; instrument class = fact check.
- **Instrument:** read both files; compare the three twin facets element by element;
  re-run item 3's YAML-parse check after any yaml edit.
- **Guard:** reconciliation edits confined to `docs/roadmap/README.md`'s M0 bullet
  and `roadmap.yaml`'s m0 description; re-checked by item 7.

**Item 5 (SC-4 — glulxercise.md machine truth).**
- **Deliverable:** `docs/spec/glulxercise.md` states the machine truth in the four
  named passages: (a) the §2 toolchain table's I6 row distinguishes packaged
  (available in apt) from installed (the package is not installed on this box) and
  stops presenting apt as the primary path; (b) §2.1 names the latest Inform 7
  stable (v10.1.2, `ganelson/inform`) provisioned via the parent's
  `scripts/provision-inform.sh` into `.tools/inform/bin/` as the target-source
  toolchain and its primary route — the provisioned bundled inform6 with the
  `.tools/inform/bin/inform6 -G` invocation — plus the fallback install command (apt
  `inform6-compiler`, 6.42) and the no-inform7-in-apt statement; (c) §2.2's
  Reference-VM heading and passage no longer claim no apt package for glulxe — they
  state apt packages glulxe (not cheapglk) and that the scripted source build is
  preferred so the oracle matches the port target; (d) §5's M0 bullet follows the
  same primary/fallback build wording (provisioned bundled inform6 primary, apt
  fallback) instead of "build it via apt".
- **RED:** reading the four passages shows: the table row reads "✅ packaged (6.42
  on this box). Primary path." presenting packaged-as-installed; §2.1's heading is
  "Suite build (apt compiler)" with an apt-only command block; §2.2's heading says
  "no package exists" and its body says "No apt package for glulxe/cheapglk
  exists"; §5's M0 bullet prescribes "build it via apt" — the truth assertions over
  all four passages fail against the current text.
- **GREEN:** the four passage edits, minimal, each bounded to its named passage
  (table row text, §2.1 heading + command block + fallback sentence, §2.2 heading +
  body, §5 M0 bullet).
- **Tier marks:** no authored tests; instrument class = fact check.
- **Instrument:** read §2 in full and §5's M0 bullet; verify each named element per
  passage; verify §1, §3, §4, the other table rows, and §5's non-M0 bullets are
  unchanged against the item 7 sweep.
- **Guard:** confinement to the four named passages — every other section of the
  file is out of the item's reach; re-checked by item 7.

**Item 6 (SC-5 — changes-to-date.md D11).**
- **Deliverable:** `docs/spec/changes-to-date.md` gains a new dated entry **D11**
  in the decision log that corrects D7's claim (apt packages glulxe — 0.6.1 on this
  apt — but not cheapglk) and records the toolchain-pin supersession (the apt-6.42
  suite-build pin superseded by the latest-I7 target source provisioned via the
  parent's `scripts/provision-inform.sh`, per `inform7-godot-dev#17`'s landed
  script); the header's date claim (line 3) is updated to cover D11's date; D7's
  own row stays byte-unchanged. Before the edit, D7's row text is captured
  byte-exactly to the session temp directory (`/tmp/opencode/`) as the diff basis —
  the capture is instrument input, never a committed artifact.
- **RED:** reading the file shows the log runs D1–D10 with no correction entry, D7
  carries "no apt package for glulxe/cheapglk exists", and the header claims
  "Consolidated record of all changes made 2026-12-29" — all three assertions fail
  against the current text.
- **GREEN:** append the D11 row naming D7, state the correction and supersession,
  update the header date claim; no other row altered.
- **Tier marks:** no authored tests; instrument class = fact check (byte diff).
- **Instrument:** read the file; verify D11's presence and content; diff D7's
  passage byte-for-byte against the captured pre-change text (must be identical);
  verify the header claim now covers the new entry's date.
- **Guard:** D1–D10's bytes and the rest of the file untouched; the hunk confined
  to the new row plus the header line; re-checked by item 7.

**Item 7 (SC-7 — scoped-diff hunk sweep).**
- **Deliverable:** the verification record for the accumulated diff of items 1–6 —
  this item edits nothing unless the sweep finds a violation.
- **RED:** running `git diff` (against the branch's base tip) with the two-stage
  assertion — stage 1: the changed-file set equals exactly the four named files;
  stage 2: every hunk lies inside the SC-7-named passages (README M0 item,
  yaml m0 description, glulxercise.md §2 table (lines 36–43), §2.1 build section,
  §2.2 Reference-VM passage, §5 M0 bullet, changes-to-date.md D11 row + header date
  claim) — fails wherever scope bled, within the four files or into any fifth.
- **GREEN:** a violation's hunk is reverted to its base content; a clean sweep
  records PASS in the audit validation record as the item's commit-time evidence.
- **Tier marks:** no authored tests; instrument class = fact check (diff read).
- **Instrument:** two-stage sweep: stage 1 — `git diff --name-only <base-tip>`
  over the whole tree asserts the changed-file set equals exactly the four named
  docs files (closes the cross-file-bleed failure mode a pathspec-restricted sweep
  cannot see); stage 2 — `git diff <base-tip> -- docs/roadmap/README.md
  docs/roadmap/roadmap.yaml docs/spec/glulxercise.md docs/spec/changes-to-date.md`;
  walk every hunk against the named-passage list.
- **Guard:** this item is R-7's enforcement mechanism — its two-stage sweep is the
  cross-file-bleed check (stage 1), D7 byte-preservation's second check and
  M1–M7 preservation's global check (stage 2).

## Dependency order

Items run in numeric order 1 → 2 → 3 → 4 → 5 → 6 → 7, one commit each:

- 1 → 2: both rewrite the same README bullet's toolchain clause; item 2's GREEN
  extends the clause item 1 produced (daisy-chain precondition).
- 3 after 2: independent file, sequenced after the README edits so item 4's twin
  comparison runs once over finished text.
- 4 after 1–3: needs both twins' post-edit text; its GREEN only edits what the
  comparison shows is inconsistent.
- 5 and 6 after 4: independent files, sequenced for a clean commit history; no
  RED/GREEN dependency.
- 7 last: sweeps the accumulated diff of items 1–6; nothing after it can introduce
  a bleed it would not see.

No cycles: no item's RED or GREEN depends on a later item.

## Deferrals

- **Pre-implementation pin re-verification** (apt landscape, I7 release pin, tree
  state) — decision owned by the spec §9 §Edge-Cases resolution route; the plan
  consumes the revised criteria the route produces, it does not re-derive them.
- **D11's exact prose and the header date-claim phrasing** — owned by item 6; the
  spec pins the entry's content elements (D7 correction, supersession record, date
  coverage), not the sentences.
- No other deferred decisions: SC-1–SC-4, SC-6, SC-7 pin their elements directly.

## Traceability

| Item | SC(s) |
|---|---|
| 1 | SC-1 |
| 2 | SC-2 |
| 3 | SC-3 |
| 4 | SC-6 |
| 5 | SC-4 |
| 6 | SC-5 |
| 7 | SC-7 |

Every SC is covered by exactly one item; no item lacks a trace.

## Verification summary

- **All seven items verify through fact checks** — reads and byte diffs, no runtime
  surface exists to test (docs-only change; the spec's SC table instruments are
  structural reads and the plan reuses them per item).
- **No authored tests exist** at any tier; nothing enters test files.
- **Dispatched checks:** the plan itself is validated by one fresh-context dispatch
  before implementation (this document's plan-discipline loop); the implemented
  change passes the fresh-context verify dispatch before PR read; both are recorded
  in the issue's validation record.
- **Cycle-time vs PR-check time:** items 1–7 run at cycle time; no PR-only check
  exists (no CI in these repos); PR review reads the twin docs and the diff.
- **Failure modes the above instruments do not observe, and their routes:**
  - *Factual drift between the docs and the live toolchain at merge time* (apt
    versions, I7 pin) — caught per spec §9 at implementation by the re-verification
    gate; a post-implementation drift is M0's own remaining work, not this change.
  - *Prose accuracy beyond the pinned elements within a passage* — reviewer
    judgment at the fresh-context verify dispatch.
  - *A malformed-YAML m0 description after the edit* (the file parses neither
    before nor after) — closed by item 3's `yaml.safe_load` instrument, which exits
    0 after the edit after exiting 1 at today's line-7 colon blocker.
  - *D7 byte damage, M1–M7 scope bleed, or cross-file bleed beyond the four named
    docs files* — closed by item 7's two-stage sweep (whole-tree changed-file set +
    within-file hunk walk) and item 6's byte diff.
