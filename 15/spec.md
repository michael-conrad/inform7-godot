# Spec — M0: Known-good baseline (vendor glulxercise + reference "All tests passed." gate)

## 1. Intent and Executive Summary

**Problem Statement.** The roadmap M0 "Known-good baseline" item is open: the Glulx-Spec-cited, public-domain glulxercise unit-test suite is not yet vendored into the submodule's `test/games/glulxercise/`, and no green reference-VM baseline (`"All tests passed."`) has been recorded. Every later milestone's acceptance gate (M1 opcode transcripts, M2 `detrandom`, M6 fuzz) is a transcript/resource diff against the reference interpreter; without a recorded 100%-green reference baseline there is no known-good starting point to diff against, and the roadmap M0 exit gate ("glulxercise baseline green") cannot close.

**Root Cause / Motivation.** The scaffold `docs/spec/glulxercise.md` (authored as part of the RNG setup specs change, inform7-godot#11) already specifies this work — provenance, toolchain, reference-run mechanics, and the M0 integration — but the work itself was never registered in the issue store, so no plan → implement → PR cycle can start. This is the same missing-anchoring defect the RNG work had (inform7-godot#11's problem statement: "the scaffold exists but is not anchored to any issue-store spec"). `test/games/glulxercise/` does not exist in the tree (verified 2026-12-30: `test/games/` holds only `media_smoke/`), so the M0 baseline is genuinely unperformed, not merely untracked.

**Approach Chosen.** Vendor the public-domain glulxercise source verbatim into `test/games/glulxercise/glulxercise.inf` with a provenance `README.md` (source URL, fetch date, sha256, license, applicability — the `test/games/media_smoke/README.md` / `reference/upstream/README.md` pattern). Build the suite with the provisioned Inform toolchain's bundled inform6 (`.tools/inform/bin/inform6 -G`, primary route; apt `inform6-compiler` 6.42 fallback only), run the `all` class on the scripted reference VM (`.tools/ref-terp/bin/glulxe`) and record the `"All tests passed."` baseline transcript under the parent's gitignored `dev/builds/`, with the compiler version noted. No `.ulx` and no transcript is committed.

**Alternatives Considered & Why Discarded.**

- Use eblong's prebuilt `.ulx` as the primary oracle — discarded: built with an unknown I6 version; the scaffold's policy prefers building from source, with the prebuilt `.ulx` a secondary oracle only.
- Commit the `.ulx` build output — discarded: build artifacts are gitignored (file-spec line 32; roadmap "baseline transcript under parent `dev/builds/` (gitignored)"); the suite source is the committed deliverable, the `.ulx` a reproducible fixture.
- Skip the reference baseline and start porting — discarded: the M0 exit gate names "glulxercise baseline green"; porting without a known-good reference baseline shifts every later transcript-diff gate onto an unverified foundation.
- Vendor a snapshot without a provenance README — discarded: test-data provenance lives beside the data (repo convention `test/games/*/README.md`; AGENTS.md evidence tiers).
- apt `inform6-compiler` 6.42 as the primary builder — discarded: apt carries no inform7; the pinned target source is the provisioned latest Inform 7 stable's bundled inform6 (record D11); apt is fallback only.

**Key Design Decisions.**

1. The committed deliverable is exactly two files (`.inf` + provenance README); the `.ulx` and transcript are gitignored fixtures under the parent `dev/builds/`. Tradeoff: the suite source is the authority; the compiled output is reproducible from it.
2. The build toolchain is the provisioned bundled inform6 (primary), apt `inform6-compiler` as fallback only. Tradeoff: pins the compiler version (6.41) so compiled output is deterministic and its version recorded in the baseline note.
3. The acceptance instrument is the reference VM running the suite's `all` class — the same oracle every later gate diffs against. Tradeoff: none; this is the definition of "known-good baseline."
4. No parent-repo committed change: the parent rig (provision-inform.sh, build_reference.sh, the reference VM, the gitignored `dev/builds/`) already exists; the parent is the execution surface only. Tradeoff: matches inform7-godot#11's single-repo discipline.

**User Intent / Original Prompt** — verbatim, dated:

- 2026-12-30, developer: "What is the next item on the roadmap?" — the roadmap-state question that surfaced this item; the agent's report named the M0 Known-good baseline.
- 2026-12-30, developer: "proceed to spec."
- `docs/roadmap/README.md` (this repo), M0 item 4: "Known-good baseline: vendor glulxercise (public-domain Glulx unit suite) into `test/games/glulxercise/` (`.inf` + provenance README committed); glulxercise-build toolchain, target source (primary route): latest Inform 7 stable (v10.1.2, `ganelson/inform`), provisioned by the parent's `scripts/provision-inform.sh` into the gitignored `.tools/inform/bin/`, whose bundled inform6 builds the library-free suite (`.tools/inform/bin/inform6 -G <file>.inf`); fallback only: apt `inform6-compiler` 6.42 (`sudo apt install inform6-compiler`) — apt carries no inform7 package; reference runs `all` → "All tests passed."; baseline transcript under parent `dev/builds/` (gitignored). Spec: `docs/spec/glulxercise.md`."
- `docs/roadmap/README.md`, M0 exit: "memory-map dump of the adopted sample story build matches `glulxdump`; glulxercise baseline green."
- `docs/spec/glulxercise.md` §5 M0: "vendor the suite (`.inf` + provenance README), build it with the provisioned bundled inform6 (§2.1 primary route; apt `inform6-compiler` as fallback only), run `all` once on the scripted reference VM → "All tests passed." Baseline transcript under `dev/builds/` (gitignored)."

Observed failure (2026-12-30): `test/games/glulxercise/` absent from the submodule tree at trunk `7d2f214`; `docs/spec/glulxercise.md` present and complete but no `.issues/` record anchors the M0 baseline work.

## 2. Not Included

- Port-side execution of glulxercise (running the suite on the port VM) — M1+ scope; this deliverable is reference-VM-only.
- The M0 exit gate's first leg (memory-map dump vs `glulxdump`) — M0 item 3, already spec'd in inform7-godot#8.
- The `.ulx` build output and the baseline transcript — gitignored fixtures, never committed.
- RNG `detrandom`/`random` gate runs — M2 acceptance work, own records (inform7-godot#11 scope).
- Changes to `docs/spec/glulxercise.md`, `docs/spec/file-spec.md`, or the roadmap files — the scaffold and its companion docs stay authoritative and byte-unchanged (R-7).
- Any parent-repo committed file change — the parent is the execution surface only.
- The media smoke test — M4/M5.

## 3. Requirements

- **R-1 (SHALL):** `test/games/glulxercise/glulxercise.inf` SHALL be byte-identical to the public-domain upstream source `https://eblong.com/zarf/glulx/glulxercise.inf` — sha256 `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9` (fetched 2026-12-29; re-verified current 2026-12-30). [developer statement: roadmap M0 item 4 "vendor glulxercise … (`.inf` … committed)"; scaffold §1]
- **R-2 (SHALL):** `test/games/glulxercise/README.md` SHALL state the source URL, fetch date, sha256, license (public domain), and applicability (the Glulx-Spec-cited unit suite; definitive where the spec is unclear on opcode math), following the `test/games/media_smoke/README.md` / `reference/upstream/README.md` provenance pattern. [developer statement: roadmap M0 item 4 "provenance README committed"; repo convention "test data provenance lives beside the data"]
- **R-3 (SHALL NOT):** the `.ulx` build output and the baseline transcript SHALL NOT be committed — they land under the parent repo's gitignored `dev/builds/`. [developer statement: roadmap M0 item 4 "baseline transcript under parent `dev/builds/` (gitignored)"; file-spec line 29 ".ulx gitignored build output"]
- **R-4 (SHALL):** the suite SHALL build via the provisioned bundled inform6 — `.tools/inform/bin/inform6 -G glulxercise.inf glulxercise.ulx` (primary route); apt `inform6-compiler` 6.42 is fallback only, never the first choice. [developer statement: roadmap M0 item 4 "target source (primary route) … bundled inform6 …; fallback only: apt"]
- **R-5 (SHALL):** the reference VM (`.tools/ref-terp/bin/glulxe`) SHALL run the built suite's `all` class and report `"All tests passed."` — the known-good baseline, the roadmap M0 exit gate's second leg. [developer statement: roadmap M0 item 4 "reference runs `all` → 'All tests passed.'"; M0 exit "glulxercise baseline green"]
- **R-6 (SHALL):** the baseline transcript SHALL be captured under the parent `dev/builds/` (gitignored), with the compiler version recorded in the baseline note (it can change compiled output between versions). [developer statement: roadmap M0 item 4 "baseline transcript under parent `dev/builds/`"; scaffold §2.1 "Record the compiler version in the baseline note"]
- **R-7 (SHALL NOT):** no existing tracked file's content SHALL change — the diff touches only the two new files under `test/games/glulxercise/`; `docs/spec/glulxercise.md`, `docs/spec/file-spec.md`, the roadmap files, and every other existing file stay byte-unchanged. [developer statement: the scaffold and its companions stay authoritative; single-repo additive scope]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `test/games/glulxercise/glulxercise.inf` is byte-identical to the upstream eblong source — sha256 equals `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9`. | structural | Run `sha256sum` on the vendored file and compare to the recorded hash; `cmp` the vendored file against a live `curl` fetch of the URL. |
| SC-2 | `test/games/glulxercise/README.md` states the source URL, fetch date, sha256, license (public domain), and applicability. | structural | Read the README; assert each of the five fields is present and correct. |
| SC-3 | The `.ulx` build output and the baseline transcript are not committed: the work's diff is the two new files under `test/games/glulxercise/` only. | structural | `git status --porcelain` and `git diff --stat` at the implementation branch — no `.ulx`, no transcript, no parent-side file is staged or tracked. |
| SC-4 | The vendored suite builds with the provisioned inform6 and the reference VM's `all` run prints `"All tests passed."` (exit 0). | behavioral | From the parent repo root: `.tools/inform/bin/inform6 -G dev/addons/glulxe_gd/test/games/glulxercise/glulxercise.inf dev/builds/glulxercise.ulx`, then `printf 'all\nquit\n' | .tools/ref-terp/bin/glulxe dev/builds/glulxercise.ulx`; observe the line `"All tests passed."` in stdout and exit code 0. |
| SC-5 | The baseline transcript is captured under the parent `dev/builds/` and records the compiler version. | structural | The transcript file exists at `dev/builds/glulxercise-baseline.txt` (or the scaffold's named path) and its header/note carries the inform6 version string (e.g. `Inform 6.41`). |
| SC-6 | Existing tracked files are byte-unchanged: `docs/spec/glulxercise.md`, `docs/spec/file-spec.md`, the roadmap files, and every other pre-existing file. | structural | `git diff --exit-code` on the preserved paths at the implementation branch; the scoped diff is the two new files only. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| `docs/spec/glulxercise.md` (this repo) | the operative scaffold this spec anchors — provenance, toolchain, reference-run mechanics, M0 integration | satisfied — present at trunk `7d2f214`, read 2026-12-30 |
| Parent `scripts/provision-inform.sh` → `.tools/inform/bin/inform6` (Inform 6.41) | the primary suite builder (R-4) | satisfied — provisioned, `inform6 -v` reports "Inform 6.41 for Linux", verified 2026-12-30 |
| Parent `scripts/build_reference.sh` → `.tools/ref-terp/bin/glulxe` + `glulxdump` | the reference VM oracle (R-5) | satisfied — built, verified present 2026-12-30 |
| Parent gitignored `dev/builds/` | the `.ulx` and transcript landing path (R-3, R-6) | satisfied — exists; parent `.gitignore` line 12 covers `dev/builds/` |
| `docs/spec/file-spec.md` line 29 (this repo) | the deliverable row the change must conform to (`.inf` + provenance README committed; `.ulx` gitignored) | satisfied — present, read 2026-12-30 |
| Upstream glulxercise source `https://eblong.com/zarf/glulx/glulxercise.inf` | the byte-verbatim source (R-1) | satisfied — fetched 2026-12-30, sha256 `8443f773…` matches the scaffold's recorded hash |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3, SC-5 |
| R-4 | SC-4 |
| R-5 | SC-4 |
| R-6 | SC-5 |
| R-7 | SC-3, SC-6 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Roadmap README (M0 item 4, M0 exit gate) | repo doc | `docs/roadmap/README.md` (this repo) | read 2026-12-30 |
| glulxercise suite + baseline scaffold | repo doc | `docs/spec/glulxercise.md` (this repo) | read 2026-12-30 — §1 provenance/hashes, §2 toolchain, §2.1 build, §3 reference-run mechanics, §5 M0 integration |
| File spec (deliverable row, build-artifact gitignore) | repo doc | `docs/spec/file-spec.md` (this repo) | read 2026-12-30 — line 29 `test/games/glulxercise/`, line 32 `test/builds/` |
| Parent provision-inform.sh | script | `scripts/provision-inform.sh` (parent repo) | read 2026-12-30 — installs `inform6` into `.tools/inform/bin/` |
| Provisioned inform6 binary | tool | `.tools/inform/bin/inform6` (parent repo) | ran `-v` 2026-12-30 — "Inform 6.41 for Linux (22nd July 2022)" |
| Reference VM binaries | tool | `.tools/ref-terp/bin/glulxe` + `glulxdump` (parent repo) | verified present 2026-12-30 |
| Upstream glulxercise source | external | `https://eblong.com/zarf/glulx/glulxercise.inf` | fetched live 2026-12-30 — sha256 `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9`, public-domain header confirmed |
| Provenance README pattern | repo doc | `test/games/media_smoke/README.md`, `reference/upstream/README.md` (this repo) | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs one `sha256sum` plus one `curl` + `cmp`; skipping it accepts a suite whose bytes were never verified against upstream, and the whole baseline's authority evaporates.
- **SC-2** — acting costs one README read; skipping it leaves the vendored data provenance-unrecorded, breaking the repo's "provenance beside the data" convention.
- **SC-3** — acting costs two git commands; skipping it risks a `.ulx` or transcript leaking into a commit and violating the never-commit boundary.
- **SC-4** — acting costs one inform6 build plus one reference-VM run (seconds); skipping it leaves the "known-good baseline" asserted rather than demonstrated — the exact foundation every later transcript-diff gate stands on.
- **SC-5** — acting costs one file check; skipping it leaves the baseline untranscribed and the compiler version unrecorded, so a later compiler change silently invalidates the baseline.
- **SC-6** — acting costs one `git diff`; skipping it risks silent drift in the scaffold/file-spec that the deliverable's conformance depends on.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| Upstream updates `glulxercise.inf` (hash changes) | The recorded hash is provenance, not a lock (scaffold §1 policy). SC-1's instrument compares against the recorded hash; a live mismatch means the vendored bytes differ from the pinned source — the implementer re-fetches and re-records the hash in the README, never silently ships a divergent copy. |
| Provisioned inform6 unavailable at build time | R-4's fallback (apt `inform6-compiler` 6.42) is used instead; the baseline note records which compiler built the suite (6.41 vs 6.42 can change compiled output). |
| `all` run fails to print `"All tests passed."` | The deliverable is incomplete (SC-4 fails); the reference baseline is not green and M0's exit gate cannot close. |
| Compiler version divergence (6.41 provisioned vs 6.42 apt) | The compiled `.ulx` may differ; only the recorded baseline matters, and R-6/SC-5 record the version so the divergence is attributable. |
| cheapglk transcript capture | cheapglk has no transcript flag (scaffold §3); the transcript is captured stdout via `> dev/builds/glulxercise-baseline.txt`, exactly as the scaffold's `detrandom` example does. |
| Parent `dev/builds/` absent | It exists (verified 2026-12-30) and is gitignored; if absent the implementer creates it as a gitignored directory — it is a fixture path, not a committed deliverable. |

## 10. Completion gate

Every success criterion SC-1 through SC-6 passes before this deliverable is complete; partial completion is not permitted. For this M0 item the milestone's acceptance gate — "glulxercise baseline green" — takes the form of SC-4's `"All tests passed."` reference run combined with SC-1/SC-2's correctly-vendored suite and SC-3/SC-5's never-committed, correctly-recorded baseline fixtures.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
