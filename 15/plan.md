# Plan — inform7-godot#15: M0 known-good baseline (vendored glulxercise + reference "All tests passed." gate)

Spec source: `.issues/15/spec.md` (validated PASS, round 1, 2026-12-30). Every item below traces to that spec's R-1..R-7/SC-1..SC-6; no item introduces work the spec does not call for.

## 1. Goal

Deliver the roadmap M0 "Known-good baseline" item: vendor the public-domain glulxercise unit-test suite byte-verbatim into `test/games/glulxercise/` with a provenance README (the only two committed files), build it with the parent's provisioned bundled inform6, run the `all` class on the parent's scripted reference VM to a green `"All tests passed."` result, and capture the baseline transcript with the compiler version under the parent's gitignored `dev/builds/` — all as gitignored fixtures, never committed. The issue answered is inform7-godot#15; artifact surfaces are the new `test/games/glulxercise/` directory (committed) and the parent fixture dir `dev/builds/` (uncommitted).

## 2. Execution surface

- **Repository:** `dev/addons/glulxe_gd` (repo inform7-godot) — the branch lands here and the PR files against `michael-conrad/inform7-godot`.
- **Branch:** `feature/15-glulxercise-baseline`, created off the verified trunk tip (trunk-freshness pass executed at branch time; tip recorded in the pass's live output, currently `7d2f214`).
- **Parent repo (workspace root, inform7-godot-dev):** execution surface only — the items run `.tools/inform/bin/inform6` (Inform 6.41, provisioned), `.tools/ref-terp/bin/glulxe` (built reference VM), and write build fixtures into the gitignored `dev/builds/`. No parent-repo tracked file changes (spec Not-Included; SC-3/SC-6 guard this).
- **Environment facts the items rely on:** the upstream source URL is reachable for a fresh byte-compare fetch; `dev/builds/` exists and is covered by the parent's `.gitignore`; the reference VM reads stdin line commands (cheapglk) and the `all`/`quit` input form is the scaffold-§3 mechanism; the parent's `git status` state inside this cycle necessarily shows the submodule line ` M dev/addons/glulxe_gd` — the recorded gitlink (`2993395`) sits behind the submodule's checkout at its remote trunk tip (`7d2f214`), a sanctioned pointer-drift state that per branch rule 2(c) rides with the next real parent change and that this work never remediates or commits parent-side.

**Boundary exclusions** (each with its ground):
- No change to `docs/spec/glulxercise.md`, `docs/spec/file-spec.md`, or the roadmap files — R-7/SC-6 keep them byte-unchanged.
- No committed build output: no `.ulx`, no transcript, anywhere in the submodule — R-3/SC-3.
- No parent-repo committed file change — spec Not-Included ("the parent is the execution surface only").
- No port-side (GDScript VM) execution of the suite — M1+ scope; reference-VM-only deliverable.
- No memory-map-dump work (M0 item 3, inform7-godot#8 scope) and no RNG `detrandom` gate runs (M2, inform7-godot#11 scope).

## 3. Items

### Item 1 — Vendor the suite byte-verbatim (SC-1)

- **Deliverable:** `test/games/glulxercise/glulxercise.inf`, a byte-verbatim copy of the upstream public-domain source.
- **RED:** the path does not exist in the tree (`test/games/` holds only `media_smoke/` at the base tip), so the sha256 assertion over the vendored file fails.
- **GREEN:** fetch `https://eblong.com/zarf/glulx/glulxercise.inf` verbatim into the path — no edits, no reformatting — and leave the file uncommitted on disk (commit happens in item 5).
- **Tier marks:** no authored test; instrument class: fact check (hash + byte-compare).
- **Instrument:** `sha256sum test/games/glulxercise/glulxercise.inf` equals `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9`; `cmp` between the vendored file and a fresh `curl` fetch of the URL is byte-identical (exit 0). If the live fetch diverges from the recorded hash, spec edge case 1 rules: stop, re-fetch, and record — never ship the divergent bytes.
- **Guard:** no existing behavior at risk — the file is new; the guard is the R-7 boundary (all pre-existing tracked files byte-unchanged), preserved by item 6's instrument over the final branch state.

### Item 2 — Provenance README (SC-2)

- **Deliverable:** `test/games/glulxercise/README.md` stating source URL, fetch date, sha256, license, and applicability.
- **RED:** the directory created in item 1 carries no README, so the five-field provenance assertion fails.
- **GREEN:** author the README following the established provenance pattern (`test/games/media_smoke/README.md`, `reference/upstream/README.md`): source URL, fetch date 2026-12-30, the measured sha256 from item 1, license (public domain — upstream header confirmed at spec time), and applicability (the Glulx-Spec-cited unit suite, definitive where the spec is unclear on opcode math). Uncommitted on disk (item 5 commits).
- **Tier marks:** no authored test; instrument class: fact check (field-presence read).
- **Instrument:** read the README; assert each of the five fields is present, and the sha256 string equals the hash measured in item 1.
- **Guard:** no existing behavior at risk — new file; guarded by item 6's R-7 instrument.

### Item 3 — Build with provisioned inform6 and run the `all` class on the reference VM (SC-4)

- **Deliverable:** `dev/builds/glulxercise.ulx` (parent, gitignored) produced by the provisioned bundled inform6, plus an executed `all`-class reference-VM run reporting `"All tests passed."` with exit 0.
- **RED:** with the vendored suite only a source file, no `.ulx` exists, so the reference-VM invocation has no game to run and the `"All tests passed."` assertion fails.
- **GREEN:** from the parent repo root: `.tools/inform/bin/inform6 -G dev/addons/glulxe_gd/test/games/glulxercise/glulxercise.inf dev/builds/glulxercise.ulx`, then `printf 'all\nquit\n' | .tools/ref-terp/bin/glulxe dev/builds/glulxercise.ulx`. Primary route only — the apt `inform6-compiler` fallback exists solely if the provisioned tool is unavailable (spec edge case 2; the baseline note then records the compiler actually used).
- **Tier marks:** no authored test; instrument class: executed behavioral run, run at cycle time (not PR-check time — the fixtures it produces are gitignored and uncommitted).
- **Instrument:** the run's stdout contains the line `"All tests passed."` and the process exits 0. Suite-embedded retry semantics (recorded in place, 2026-12-30, on a first-encounter `random`-class bad-luck failure per the suite's own NOTE — "Tests may, very occasionally, fail through sheer bad luck. If so, try this test again."): a failure isolated to the plain `random` class's stochastic range assertions is retried per that note — the suite's operative semantics the scaffold §4's nondeterminism rule anticipates — and the green run is the captured baseline; any non-`random` failure is a real red needing the re-evaluation pass.
- **Guard:** R-3 — the `.ulx` is a gitignored fixture and never staged; item 5's staged-manifest instrument observes the absence. The run uses the reference VM, never the port (exclusion).

### Item 4 — Baseline transcript capture (SC-5)

- **Deliverable:** `dev/builds/glulxercise-baseline.txt` carrying the item-3 run's captured stdout plus a note recording the compiler version.
- **RED:** the transcript file does not exist, so the file-existence-and-version assertion fails.
- **GREEN:** capture the item-3 run's stdout via redirect (`> dev/builds/glulxercise-baseline.txt` — cheapglk has no transcript flag, scaffold §3 mechanism) and record the compiler version in the baseline note from `inform6 -v` output.
- **Tier marks:** no authored test; instrument class: fact check (existence + content).
- **Instrument:** the file exists at `dev/builds/glulxercise-baseline.txt`; its header/note carries the compiler version string measured live in the baseline note flow (`inform6 -v` output — recorded verbatim, whichever value the routing in item 3 produced: `Inform 6.41 …` under the provisioned primary toolchain, the fallback's `6.42` under the sanctioned contingency).
- **Guard:** R-3 — the transcript is a gitignored fixture, never committed; item 5's staged-manifest instrument observes the absence.

### Item 5 — Scope-clean per-issue commit (SC-3)

- **Deliverable:** one per-issue squashed commit on the feature branch whose staged/committed set is exactly the two new files under `test/games/glulxercise/`.
- **RED:** after items 1–4, nothing is committed and the working tree carries the two new files alongside live editor `.uid` residue (the workspace's known untracked noise) — the assertion "the staged set equals exactly the two deliverable files with no `.ulx`, no transcript, no parent-side file" fails against that state.
- **GREEN:** stage exactly `test/games/glulxercise/glulxercise.inf` and `test/games/glulxercise/README.md` — selective add, never `git add .` — producing the branch's single per-issue commit (squash shape enforced at PR preparation per the stacked-PR contract).
- **Tier marks:** no authored test; instrument class: fact check (git state).
- **Instrument:** `git status --porcelain` shows the staged set as exactly the two files; `git diff --cached --name-only` matches; no `.ulx`, no transcript path, no parent-side path appears. After the commit, `git status --porcelain` is clean of the deliverable paths.
- **Guard:** the gitignored fixtures (`dev/builds/glulxercise.ulx`, `dev/builds/glulxercise-baseline.txt`) remain present on disk and uncommitted — the never-commit boundary without fixture destruction.

### Item 6 — Preservation assertion (SC-6)

- **Deliverable:** executed instrument output establishing that every pre-existing tracked path is byte-unchanged against the verified base tip, so the branch's committed diff is the two new files and nothing else.
- **RED:** at item start, no executed instrument this cycle has compared the pre-existing tree against the base tip: items 1–4 ran a compiler and editor tooling over the workspace, and the byte-identity assertion would fail if any of that execution modified a tracked file — the unverified state is the RED state.
- **GREEN:** run the scope instruments over the committed branch state and act on the result — a contamination finding repairs the commit scope before any further step. The expected parent-side submodule divergence (execution surface environment fact) is not a finding; it is the branch rule 2(c) deferred pointer state.
- **Tier marks:** no authored test; instrument class: fact check (git diff).
- **Instrument:** `git diff --exit-code main..HEAD -- docs/spec/glulxercise.md docs/spec/file-spec.md docs/roadmap/` (empty) plus `git diff --numstat main..HEAD` naming exactly the two new files; additionally `git -C <parent> status --porcelain -- ':(exclude)dev/addons/glulxe_gd'` is empty — the excluded submodule path is the sole permitted parent-side entry, carrying exactly the expected gitlink divergence ` M dev/addons/glulxe_gd` (checkout at the submodule's remote trunk tip vs the parent's recorded `2993395`, deferred per branch rule 2(c)); a parent-side porcelain entry on any other path is a contamination signal and repairs the commit scope.
- **Guard:** the guard is the assertion itself — preservation of R-7's byte-unchanged boundary; the branch tip's base (the trunk-freshness-verified tip) anchors the comparison.

## 4. Dependency order

1 → 2 → 3 → 4 → 5 → 6.

- Item 2 needs item 1's measured hash (provenance records what was measured, never the spec's cached value when a live re-measure disagrees).
- Item 3 needs item 1's vendored source (the build's input) and item 2's README in place so the committed directory is complete before fixtures exist (fixture state never precedes the committed source it derives from).
- Item 4 needs item 3's run (the transcript is that run's captured stdout, one capture, no re-run).
- Item 5 needs items 1–4's disk state (it stages exactly the two deliverable files and relies on the fixtures existing *uncommitted* for its absence instrument to be meaningful).
- Item 6 needs item 5's commit (the preservation assertion runs over committed branch state against the base tip).
- No cycles: no item's RED or GREEN reads a later item's output.

## 5. Deferrals

No deferred decisions. Two runtime routings the spec already owns and the items execute as written: upstream-hash divergence at fetch (spec §9 edge case 1) and provisioned-toolchain unavailability (spec §9 edge case 2).

## 6. Traceability

| Item | SC(s) |
|------|-------|
| Item 1 | SC-1 |
| Item 2 | SC-2 |
| Item 3 | SC-4 |
| Item 4 | SC-5 |
| Item 5 | SC-3 |
| Item 6 | SC-6 |

Every SC is covered by exactly one item; every item traces to exactly one SC — no orphans in either direction.

## 7. Verification summary

- **Fact-check instruments** (run at cycle time, output captured in the session record): items 1, 2, 4, 5, 6.
- **Executed behavioral run** (cycle time): item 3 — build + reference-VM `all` run with captured stdout and exit code. It is run once; the transcript is its record; it never runs at PR-check time (fixtures are gitignored).
- **Authored tests:** none. The deliverable adds test *data* and a provenance README, no executable code; the repo's test harness surfaces are untouched by this change.
- **Unobserved failure modes and their routes:**
  - README provenance wording misses a required nuance → fresh-context reviewer judgment (plan validation dispatch at plan time; verify dispatch at PR time).
  - Upstream bytes change after the baseline fetch → the README's recorded hash + source URL enable detection (scaffold §1 refresh policy; recorded exclusion — a post-baseline upstream change is out of this cycle's reach by design).
  - The reference VM false-reports `"All tests passed."` → the suite's own `all` class is the spec-designated oracle (recorded exclusion — no second oracle exists in the spec's design).
  - Transcript content diverges from the run's stdout → the transcript is definitionally that run's captured stdout (scaffold §3; recorded exclusion — SC-5 verifies capture and version note, not an independent re-derivation).

🤖 Co-authored with AI: Build/Plan Agent (glm-5.3-flash)
