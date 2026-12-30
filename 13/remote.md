## 1. Intent and Executive Summary

**Problem Statement.** The plugin's roadmap and its supporting toolchain docs are unfollowable and misstate facts. `docs/roadmap/README.md`'s M0 baseline item prescribes "build with apt `inform6-compiler`" without stating the installation prerequisite; `docs/roadmap/roadmap.yaml`'s M0 description claims "glulxercise vendored + built (apt inform6-compiler) + baseline 'all' run green" while `test/games/glulxercise/` does not exist in the tree (verified 2026-12-30); `docs/spec/glulxercise.md`'s toolchain table marks the I6 compiler "✅ packaged (6.42 on this box)" when the package is not installed (`apt-cache policy`: Installed: (none)); `docs/spec/changes-to-date.md` D7 asserts "no apt package for glulxe/cheapglk exists" when glulxe is packaged (`apt-cache search glulx` lists it; cheapglk is genuinely unpackaged), and the same false claim stands uncorrected in `docs/spec/glulxercise.md` §2.2 (heading "no package exists"; line 65 "No apt package for glulxe/cheapglk exists"). A developer following the roadmap from a fresh checkout reaches the M0 baseline step and hits a missing-toolchain wall with no documented remedy, and the docs state toolchain facts that match neither the machine nor the project's toolchain policy.

**Root Cause / Motivation.** The M0 toolchain references were recorded as availability notes ("packaged", "build with apt …") without the installation prerequisite and without distinguishing packaged from installed, and the roadmap.yaml completion claims were written ahead of the work. The developer's toolchain policy — latest Inform 7 is the target source where possible — was stated in the filing session (2026-12-30) and is not reflected in any of the four surfaces. The roadmap is the project's work plan; its toolchain statements must be executable and true.

**Approach Chosen.** Edit the four documentation surfaces in this repository so every toolchain statement is executable and matches the verified facts: (1) the roadmap README's M0 baseline item names both toolchain routes with install commands — target source = latest Inform 7 stable (v10.1.2, `ganelson/inform`) source build (`scripts/first.sh`; build deps git, make, clang-or-gcc), whose distribution ships the bundled inform6 compiler, which compiles the library-free glulxercise suite via `inform6 -G`; fallback = apt `inform6-compiler` with `sudo apt install inform6-compiler`, and the docs state apt carries no inform7 package; (2) roadmap.yaml's M0 description corrected to the actual remaining work; (3) glulxercise.md's toolchain table and build section corrected (packaged vs installed; primary/fallback routes; install command), including its §2.2 Reference-VM passage's false "no package exists" claim; (4) changes-to-date.md gains a new dated entry (D11 — the log currently runs D1–D10) correcting D7's glulxe-packaging claim and recording the toolchain-pin supersession, with D7 left byte-unchanged and the file's header date claim updated to cover the new entry.

**Alternatives Considered & Why Discarded.**
- *Keep apt inform6-compiler 6.42 as the sole documented route* — discarded: apt carries no inform7 package at all, and its I6 compiler (6.42) trails the compiler bundled with the 10.1.2 distribution; the developer stated latest Inform 7 is the target source where possible.
- *Document the community docker image (alanbchristie/inform-compiler) as the toolchain* — discarded: it carries legacy 6M62 (its Dockerfile; last pushed 2023-01-14), not latest.
- *Build standalone Inform 6 6.44 from source as the primary route* — discarded: the 10.1.2 distribution already bundles the I6 compiler, so one build supplies both the inform7 CLI (story builds) and inform6 (suite builds); 6.44 ships no Linux asset (Windows-only zip).
- *Rewrite changes-to-date.md D7 in place* — discarded: the file is a dated decision log; the correction lands in a new entry and the historical record stands.

**Key Design Decisions.**
1. Target source = latest Inform 7 stable (v10.1.2): "everything inform7 latest where possible" — the distribution's bundled inform6 is the glulxercise builder, so one toolchain serves both story and suite builds. Tradeoff: a source build is heavier than an apt install; the fallback row keeps the apt route available.
2. Primary/fallback wording in every surface (README twin, YAML twin, glulxercise.md) so the docs agree. Tradeoff: duplicated wording across files — accepted, the surfaces are read independently.
3. Truthfulness over convenience: "packaged" (available in apt) is stated separately from "installed", and completion claims match working-tree evidence. Tradeoff: none for the stated problem.
4. Historical records stand: D7 is preserved byte-unchanged; the correction and the pin supersession ride a new dated entry (D11) that names D7, and the file's header date claim is updated in the same change. Tradeoff: readers cross-reference two entries — the new entry carries the pointer.

**User Intent / Original Prompt.** Developer statements, quoted verbatim and dated (filing session, 2026-12-30):
- "so your roadmap is defective as I can't follow it then nor can you as the needed infrastructure install is not a part of the roadmap or listed as a project requirement"
- "this is non-sensical to me. fix the roadmap. provide the info on what is needed from apt."
- "it is preferred that everything be inform7 latest"
- "where possible"
- "as that is our target source"

Observed failures (2026-12-30): roadmap.yaml M0 description claims vendored/built/baseline-green while `test/games/glulxercise/` is absent from the tree; apt `inform6-compiler` not installed on the machine while glulxercise.md states "✅ packaged (6.42 on this box)"; D7's "no apt package for glulxe/cheapglk exists" contradicted by `apt-cache search glulx` (glulxe packaged, cheapglk not).

## 2. Not Included

- Toolchain installation on any machine — this change documents requirements, it does not perform installations.
- Vendoring, building, or baselining glulxercise — M0's own remaining work item; this fix only corrects the docs that describe it.
- Any M1–M7 roadmap content beyond M0's toolchain wording — milestone text, exit gates, and the rest stay as they are.
- The parent repo's `docs/repo-setup.md` requirement fix — sibling spec `inform7-godot-dev#17` (filed second).
- The parent's `scripts/build_story.sh` docker fallback (stale 6M62) — recorded as an out-of-scope observation; re-pinning is its own change.
- The parent's `scripts/build_reference.sh` — unchanged; the apt-glulxe observation is recorded in the D11 entry and the glulxercise.md §2.2 correction (the scripted reference build remains the project's reference path by choice, not by package absence).

## 3. Requirements

- R-1 (SHALL): `docs/roadmap/README.md`'s M0 baseline item SHALL state the glulxercise-build toolchain prerequisite with an install command for every route it names. [developer: "fix the roadmap. provide the info on what is needed from apt."]
- R-2 (SHALL): the roadmap README and its named spec SHALL name the latest Inform 7 stable (v10.1.2, `ganelson/inform`) as the target-source toolchain and SHALL state that the glulxercise build runs through the distribution's bundled inform6 compiler (`inform6 -G <file>.inf`). [developer: "it is preferred that everything be inform7 latest", "where possible", "as that is our target source"]
- R-3 (SHALL): the roadmap README and glulxercise.md SHALL name apt `inform6-compiler` (6.42 in apt on this box) as the fallback route, and each SHALL state that apt carries no inform7 package. [developer: "provide the info on what is needed from apt"; verified apt landscape 2026-12-30]
- R-4 (SHALL NOT): roadmap.yaml's m0 description SHALL NOT claim glulxercise is vendored, built, or baseline-green while `test/games/glulxercise/` is absent from the tree; it SHALL state the remaining M0 work instead. [observed failure: false completion claim]
- R-5 (SHALL): glulxercise.md SHALL state the machine truth throughout: its toolchain table SHALL distinguish packaged (available in apt) from installed; its build section SHALL carry the apt install command and the primary route (bundled inform6 from the 10.1.2 distribution); and its §2.2 Reference-VM passage SHALL NOT claim no apt package for glulxe exists — it SHALL state that apt packages glulxe but not cheapglk and that the scripted source build is preferred so the oracle matches the port target. [observed failure: "✅ packaged (6.42 on this box)" with the package not installed; §2.2's false no-package claim]
- R-6 (SHALL): changes-to-date.md SHALL gain a new dated entry (D11 — the log currently runs D1–D10) that corrects D7's "no apt package for glulxe/cheapglk exists" claim (glulxe is packaged; cheapglk is not) and records the toolchain-pin supersession (apt-6.42 pin → latest-I7 target source), and the file's header date claim (line 3, "all changes made 2026-12-29") SHALL be updated to cover the new entry's date, with D7's own text preserved byte-unchanged. [observed failure: false claim in D7; header falsified by the new entry]
- R-7 (preservation, SHALL NOT): no M1–M7 roadmap content, no exit gate, and no non-toolchain content of the four touched files SHALL change beyond the edits R-1–R-6 require. [twin/scope preservation]
- R-8 (SHALL): the roadmap README and roadmap.yaml SHALL remain consistent twins after the change — M0's toolchain routes, versions, and completion-state wording agree between the two. [the README's own twin contract]

## 8. Cost Frame

- SC-1–SC-4, SC-6: acting = bounded reads of one to four doc files (minutes, no risk). Skipping = re-shipping the unfollowable roadmap and the misstating toolchain table — the exact defects this change exists to remove.
- SC-5: acting = reading one file plus a byte diff against the captured pre-change text. Skipping = the false D7 claim survives uncorrected, and a silent D7 rewrite would destroy the dated log's integrity.
- SC-7: acting = reading the diff hunks. Skipping = scope bleed into milestone text the change does not authorize.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | `docs/roadmap/README.md`'s M0 baseline item carries the toolchain prerequisite: the latest-I7 source-build route (v10.1.2, `ganelson/inform`, `scripts/first.sh`, build deps git/make/clang-or-gcc), the apt fallback with its install command (`sudo apt install inform6-compiler`), and the statement that apt has no inform7 package | structural | read `docs/roadmap/README.md`; verify each named element appears in the M0 item and the install command is command-shaped |
| SC-2 | `docs/roadmap/README.md` names the bundled inform6 from the I7 distribution as the glulxercise builder (`inform6 -G`), with apt 6.42 stated as fallback only | structural | read the M0 item; verify the primary/fallback roles and the `-G` invocation |
| SC-3 | roadmap.yaml's m0 description contains none of the completion claims ("vendored", "built", "baseline 'all' run green"); it states the remaining M0 work and the same toolchain routes as the README | structural | read `docs/roadmap/roadmap.yaml`; verify the completion claims are absent and the routes present |
| SC-4 | glulxercise.md states the machine truth: the toolchain table no longer reads as if the compiler is installed (distinguishes available-in-apt from installed); §2.1 names the latest Inform 7 stable (v10.1.2, `ganelson/inform`) as the target-source toolchain and its primary route — the bundled inform6 from the 10.1.2 distribution with the `inform6 -G` invocation — and carries the fallback install command (apt `inform6-compiler`, 6.42) and the no-inform7-in-apt statement; §2.2 no longer claims no apt package for glulxe (states glulxe packaged, cheapglk not, scripted source build preferred) | structural | read `docs/spec/glulxercise.md` §2 in full; verify each named element per passage |
| SC-5 | changes-to-date.md carries a new dated entry (D11) correcting D7's glulxe-packaging claim and recording the pin supersession; D7's original text is byte-unchanged against the pre-change copy; the header's date claim is updated to cover the new entry | structural | read the file; verify the new entry's presence and content; diff D7's passage against the pre-change captured text; verify the header |
| SC-6 | roadmap README and roadmap.yaml agree on M0's toolchain routes, versions, and completion-state wording | structural | read both files; compare the twin statements |
| SC-7 | The scoped diff touches only the four named files, and within them only the passages R-1–R-6 require: the roadmap README M0 item, the roadmap.yaml m0 description, glulxercise.md §2's toolchain table (lines 36–43), §2.1's build section, and §2.2's Reference-VM passage, and changes-to-date.md's D11 entry plus header date claim; M1–M7 text, exit gates, and D7's own text are unchanged | structural | read the diff hunks; verify each hunk lies in the named passages |

> Full spec and plan artifacts: https://github.com/michael-conrad/inform7-godot/tree/issues-data/13/
> Artifacts pointer (AI-facing, branch-relative): `13/` on the `issues-data` branch.
