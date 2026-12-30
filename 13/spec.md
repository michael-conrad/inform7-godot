# Spec — roadmap toolchain documentation fix: latest Inform 7 target source, apt fallback, truthful state claims (M0 docs)

## 1. Intent and Executive Summary

**Problem Statement.** The plugin's roadmap and its supporting toolchain docs are unfollowable and misstate facts. `docs/roadmap/README.md`'s M0 baseline item prescribes "build with apt `inform6-compiler`" without stating the installation prerequisite; `docs/roadmap/roadmap.yaml`'s M0 description claims "glulxercise vendored + built (apt inform6-compiler) + baseline 'all' run green" while `test/games/glulxercise/` does not exist in the tree (verified 2026-12-30); `docs/spec/glulxercise.md`'s toolchain table marks the I6 compiler "✅ packaged (6.42 on this box)" when the package is not installed (`apt-cache policy`: Installed: (none)); `docs/spec/changes-to-date.md` D7 asserts "no apt package for glulxe/cheapglk exists" when glulxe is packaged (`apt-cache search glulx` lists it; cheapglk is genuinely unpackaged), and the same false claim stands uncorrected in `docs/spec/glulxercise.md` §2.2 (heading "no package exists"; line 65 "No apt package for glulxe/cheapglk exists"). A developer following the roadmap from a fresh checkout reaches the M0 baseline step and hits a missing-toolchain wall with no documented remedy, and the docs state toolchain facts that match neither the machine nor the project's toolchain policy — glulxercise.md §5's M0 bullet still prescribing "build it via apt" (line 106) included.

**Root Cause / Motivation.** The M0 toolchain references were recorded as availability notes ("packaged", "build with apt …") without the installation prerequisite and without distinguishing packaged from installed, and the roadmap.yaml completion claims were written ahead of the work. The developer's toolchain policy — latest Inform 7 is the target source where possible — was stated in the filing session (2026-12-30) and is not reflected in any of the four surfaces. The roadmap is the project's work plan; its toolchain statements must be executable and true.

**Approach Chosen.** Edit the four documentation surfaces in this repository so every toolchain statement is executable and matches the verified facts: (1) the roadmap README's M0 baseline item names both toolchain routes with install commands — target source = latest Inform 7 stable (v10.1.2, `ganelson/inform`), provisioned by the parent's `scripts/provision-inform.sh` into the gitignored `.tools/inform/bin/`, whose distribution ships the bundled inform6 compiler, which compiles the library-free glulxercise suite via `.tools/inform/bin/inform6 -G`; fallback = apt `inform6-compiler` with `sudo apt install inform6-compiler`, and the docs state apt carries no inform7 package; (2) roadmap.yaml's M0 description corrected to the actual remaining work; (3) glulxercise.md's toolchain table and build section corrected (packaged vs installed; primary/fallback routes; install command), including its §2.2 Reference-VM passage's false "no package exists" claim; (4) changes-to-date.md gains a new dated entry (D11 — the log currently runs D1–D10) correcting D7's glulxe-packaging claim and recording the toolchain-pin supersession, with D7 left byte-unchanged and the file's header date claim updated to cover the new entry.

**Alternatives Considered & Why Discarded.**
- *Keep apt inform6-compiler 6.42 as the sole documented route* — discarded: apt carries no inform7 package at all, so the target-source route cannot come from apt; its I6 compiler (6.42) remains the fallback. (The provisioned distribution's bundled inform6 is 6.41 — one toolchain serves both needs; apt's 6.42 is newer than the bundled 6.41 but offers no inform7.)
- *Document the community docker image (alanbchristie/inform-compiler) as the toolchain* — discarded: it carries legacy 6M62 (its Dockerfile; last pushed 2023-01-14), not latest.
- *Build standalone Inform 6 6.44 from source as the primary route* — discarded: the 10.1.2 distribution already bundles the I6 compiler, so one build supplies both the inform7 CLI (story builds) and inform6 (suite builds); 6.44 ships no Linux asset (Windows-only zip).
- *Rewrite changes-to-date.md D7 in place* — discarded: the file is a dated decision log; the correction lands in a new entry and the historical record stands.

**Key Design Decisions.**
1. Target source = latest Inform 7 stable (v10.1.2), provisioned by the parent's `scripts/provision-inform.sh` into the gitignored `.tools/inform/bin/`: "everything inform7 latest where possible" — the distribution's bundled inform6 (6.41) is the glulxercise builder, so one provisioned toolchain serves both story and suite builds. Tradeoff: the provisioned route takes the newest official build (the Flathub flatpak, toolchain-version-pinned; the GitHub .deb as deterministic fallback) — marginally more setup than an apt install, but it carries the target source apt lacks.
2. Primary/fallback wording in every surface (README twin, YAML twin, glulxercise.md) so the docs agree. Tradeoff: duplicated wording across files — accepted, the surfaces are read independently.
3. Truthfulness over convenience: "packaged" (available in apt) is stated separately from "installed", and completion claims match working-tree evidence. Tradeoff: none for the stated problem.
4. Historical records stand: D7 is preserved byte-unchanged; the correction and the pin supersession ride a new dated entry (D11) that names D7, and the file's header date claim is updated in the same change. Tradeoff: readers cross-reference two entries — the new entry carries the pointer.

**User Intent / Original Prompt.** Developer statements, quoted verbatim and dated (filing session, 2026-12-30):
- "so your roadmap is defective as I can't follow it then nor can you as the needed infrastructure install is not a part of the roadmap or listed as a project requirement"
- "this is non-sensical to me. fix the roadmap. provide the info on what is needed from apt."
- "it is preferred that everything be inform7 latest"
- "where possible"
- "as that is our target source"
- "can the needed tooling be provisioned in the repo ignored .tools/ setup?"
- "per your recommendation"
- "is it not possible to retrieve the needed deb packages or other official builds and use the precompiled binaries?"
- "would not the flatpak version be more recent?"
- "the versioning clearly indicates the flatpak version is NEWER and more RECENT"
- "no fucking bitrot excuses"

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
- R-2 (SHALL): the roadmap README and its named spec SHALL name the latest Inform 7 stable (v10.1.2, `ganelson/inform`), provisioned by the parent's `scripts/provision-inform.sh` into the gitignored `.tools/inform/bin/`, as the target-source toolchain and SHALL state that the glulxercise build runs through the provisioned distribution's bundled inform6 compiler (`.tools/inform/bin/inform6 -G <file>.inf`). [developer: "it is preferred that everything be inform7 latest", "where possible", "as that is our target source", "per your recommendation"]
- R-3 (SHALL): the roadmap README and glulxercise.md SHALL name apt `inform6-compiler` (6.42 in apt on this box) as the fallback route, and each SHALL state that apt carries no inform7 package. [developer: "provide the info on what is needed from apt"; verified apt landscape 2026-12-30]
- R-4 (SHALL NOT): roadmap.yaml's m0 description SHALL NOT claim glulxercise is vendored, built, or baseline-green while `test/games/glulxercise/` is absent from the tree; it SHALL state the remaining M0 work instead (the glulxercise vendoring, build, and baseline run stated as pending tasks). [observed failure: false completion claim]
- R-5 (SHALL): glulxercise.md SHALL state the machine truth throughout: its toolchain table SHALL distinguish packaged (available in apt) from installed; its build section SHALL carry the apt install command and the primary route (bundled inform6 from the 10.1.2 distribution); its §2.2 Reference-VM passage SHALL NOT claim no apt package for glulxe exists — it SHALL state that apt packages glulxe but not cheapglk and that the scripted source build is preferred so the oracle matches the port target; and its §5 M0 milestone bullet SHALL NOT prescribe "build it via apt" as the route — it SHALL follow the same primary/fallback wording (the provisioned bundled inform6 — `.tools/inform/bin/inform6` — primary, apt fallback). [observed failure: "✅ packaged (6.42 on this box)" with the package not installed; §2.2's false no-package claim; §5 line 106's apt-only build instruction]
- R-6 (SHALL): changes-to-date.md SHALL gain a new dated entry (D11 — the log currently runs D1–D10) that corrects D7's "no apt package for glulxe/cheapglk exists" claim (glulxe is packaged; cheapglk is not) and records the toolchain-pin supersession (apt-6.42 pin → latest-I7 target source provisioned via the parent's `scripts/provision-inform.sh`), and the file's header date claim (line 3, "all changes made 2026-12-29") SHALL be updated to cover the new entry's date, with D7's own text preserved byte-unchanged. [observed failure: false claim in D7; header falsified by the new entry]
- R-7 (preservation, SHALL NOT): no M1–M7 roadmap content, no exit gate, and no non-toolchain content of the four touched files SHALL change beyond the edits R-1–R-6 require. [twin/scope preservation]
- R-8 (SHALL): the roadmap README and roadmap.yaml SHALL remain consistent twins after the change — M0's toolchain routes, versions, and completion-state wording agree between the two. [the README's own twin contract]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | `docs/roadmap/README.md`'s M0 baseline item carries the toolchain prerequisite: the provisioned latest-I7 route named as the target-source toolchain (v10.1.2, `ganelson/inform`, provisioned by the parent's `scripts/provision-inform.sh` into `.tools/inform/bin/`), the apt fallback with its install command (`sudo apt install inform6-compiler`), and the statement that apt has no inform7 package | structural | read `docs/roadmap/README.md`; verify each named element appears in the M0 item and the install command is command-shaped |
| SC-2 | `docs/roadmap/README.md` names the provisioned bundled inform6 (`.tools/inform/bin/`) as the glulxercise builder (`.tools/inform/bin/inform6 -G`), with apt 6.42 stated as fallback only | structural | read the M0 item; verify the primary/fallback roles (apt stated as fallback only), the 6.42 figure, and the `.tools/inform/bin/inform6 -G` invocation |
| SC-3 | roadmap.yaml's m0 description contains none of the completion claims ("vendored", "built", "baseline 'all' run green"); it states the remaining M0 work as pending (the glulxercise vendoring, build, and baseline run); and it carries the same toolchain routes as the README | structural | read `docs/roadmap/roadmap.yaml`; verify the completion claims are absent, the pending-remaining-work statement present, and the routes present |
| SC-4 | glulxercise.md states the machine truth: the toolchain table no longer reads as if the compiler is installed (distinguishes available-in-apt from installed); §2.1 names the latest Inform 7 stable (v10.1.2, `ganelson/inform`), provisioned via the parent's `scripts/provision-inform.sh` into `.tools/inform/bin/`, as the target-source toolchain and its primary route — the provisioned bundled inform6 with the `.tools/inform/bin/inform6 -G` invocation — and carries the fallback install command (apt `inform6-compiler`, 6.42) and the no-inform7-in-apt statement; §2.2 no longer claims no apt package for glulxe (states glulxe packaged, cheapglk not, scripted source build preferred); §5's M0 bullet follows the same primary/fallback build wording (the provisioned bundled inform6 primary, apt fallback) | structural | read `docs/spec/glulxercise.md` §2 in full and §5's M0 bullet; verify each named element per passage |
| SC-5 | changes-to-date.md carries a new dated entry (D11) correcting D7's glulxe-packaging claim and recording the pin supersession; D7's original text is byte-unchanged against the pre-change copy; the header's date claim is updated to cover the new entry | structural | read the file; verify the new entry's presence and content; diff D7's passage against the pre-change captured text; verify the header |
| SC-6 | roadmap README and roadmap.yaml agree on M0's toolchain routes, versions, and completion-state wording | structural | read both files; compare the twin statements |
| SC-7 | The scoped diff touches only the four named files, and within them only the passages R-1–R-6 require: the roadmap README M0 item, the roadmap.yaml m0 description, glulxercise.md §2's toolchain table (lines 36–43), §2.1's build section, §2.2's Reference-VM passage, and §5's M0 milestone bullet, and changes-to-date.md's D11 entry plus header date claim; M1–M7 text, exit gates, and D7's own text are unchanged | structural | read the diff hunks; verify each hunk lies in the named passages |

## 5. Dependencies

- **Reference:** latest-I7 toolchain research findings (v10.1.2 release; bundled-inform6 `-G` mechanism; docker 6M62 staleness) — dispatch `ses_d387b6d7cffeKJlfWodJcEl9kc`, findings fetched 2026-12-30. **Relationship:** source of the toolchain facts R-2/R-3 assert. **Status:** satisfied.
- **Reference:** parent `scripts/provision-inform.sh` — delivered by the sibling spec `inform7-godot-dev#17`. **Relationship:** the provisioning route the docs name; the script's existence is the sibling's deliverable, and these docs land with it. **Status:** pending (sibling in the spec stage).
- **Reference:** apt landscape probe (local `apt-cache`, 2026-12-30). **Relationship:** source of the R-3/R-5/D11 apt facts. **Status:** satisfied.
- **Reference:** sibling spec `inform7-godot-dev#17` (parent `docs/repo-setup.md` requirement fix). **Relationship:** wording-consistency sibling; no blocking dependency. **Status:** satisfied.

## 6. Traceability

| Requirement | Verified by |
|---|---|
| R-1 | SC-1 |
| R-2 | SC-1, SC-2, SC-4 |
| R-3 | SC-1, SC-2, SC-4 |
| R-4 | SC-3 |
| R-5 | SC-4 |
| R-6 | SC-5 |
| R-7 | SC-7 |
| R-8 | SC-6 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| `docs/roadmap/README.md` (M0 item) | corpus | this repo | read in session 2026-12-30 |
| `docs/roadmap/roadmap.yaml` (m0 description) | corpus | this repo | read in session 2026-12-30 |
| `docs/spec/glulxercise.md` §2, §5 | corpus | this repo | read in session 2026-12-30 (toolchain table lines 36–43 under §2, before the §2.1 heading at line 45; §2.1 lines 45–56; §2.2 lines 58–66 — heading "no package exists", body "No apt package for glulxe/cheapglk exists"; §5 lines 104–115 — M0 bullet line 106 prescribes "build it via apt") |
| `test/games/glulxercise/` tree absence | corpus | this repo | `ls test/games/` in session 2026-12-30: directory absent, only `media_smoke` present |
| `apt-cache policy inform6-compiler inform6-library cheapglk glulxe`; `apt-cache search inform7|inform6|glulx|cheapglk` | log | local probe | bounded shell run 2026-12-30: inform6-compiler candidate 6.42-1build1 not installed; inform6-library 6.12.6; no inform7 package; cheapglk — policy and search both empty (unpackaged); glulxe candidate 0.6.1-1build1 (packaged, not installed) |
| `docs/spec/changes-to-date.md` | corpus | this repo | read in full in session 2026-12-30: decision log runs D1–D10; header line 3 claims all changes through 2026-12-29; D7 carries the no-apt-package claim |
| `https://api.github.com/repos/ganelson/inform/releases/latest` | online | GitHub API | fetched 2026-12-30: v10.1.2 (2022-08-31); no CLI tarball asset |
| official v10.1.2 Linux package `inform7-ide_2.0.0-1_amd64.deb` | online + log | GitHub release asset + local inspection | downloaded 2026-12-30 (12,022,004 bytes, sha256 `2a238e3d2da7b583334cc2cfa4fd88eda6d44b83d8ba8117c0664e0740b6ac40`); `dpkg-deb -x` extraction shows the CLIs at `usr/lib/x86_64-linux-gnu/inform7-ide/` — `inform7` reports "version 10.1.2 'Krypton' (29 August 2022)", `inform6` reports "Inform 6.41 for Linux (22nd July 2022)", `inblorb` present; all ELF x86-64, run on this box |
| Flathub `com.inform7.IDE` (stable) | online + log | Flathub API + local install inspection | appstream queried 2026-12-30: app version 2.0.3 (newest official build; release notes are app-level fixes, the 2.0.0 note states "corresponding to Inform 10.1.2"); `flatpak install --user --no-deps` 2026-12-30: compiler binaries at `files/libexec/inform7-ide/` report the same toolchain versions (`inform7` 10.1.2 'Krypton', `inform6` 6.41) with different BuildIDs (newer rebuilds); Inter kits byte-identical to the .deb's; the newest official build is the provision source the sibling spec's script uses |
| `https://raw.githubusercontent.com/ganelson/inform/master/README.md` + `scripts/first.sh` | online | GitHub | fetched 2026-12-30: source build produces inform7 CLI + bundled inform6 |
| `https://raw.githubusercontent.com/ganelson/inform/v10.1.2/inform6/README.md` | online | GitHub | fetched 2026-12-30: `-G` = Glulx; "no library is included" |
| `https://api.github.com/repos/DavidKinder/Inform6/releases/latest` | online | GitHub API | fetched 2026-12-30: 6.44, Windows-only asset |
| alanbchristie/inform-compiler Dockerfile + Docker Hub tags | online | Docker Hub | fetched 2026-12-30: 6M62, last pushed 2023-01-14 |

## 8. Cost Frame

- SC-1–SC-4, SC-6: acting = bounded reads of one to four doc files (minutes, no risk). Skipping = re-shipping the unfollowable roadmap and the misstating toolchain table — the exact defects this change exists to remove.
- SC-5: acting = reading one file plus a byte diff against the captured pre-change text. Skipping = the false D7 claim survives uncorrected, and a silent D7 rewrite would destroy the dated log's integrity.
- SC-7: acting = reading the diff hunks. Skipping = scope bleed into milestone text the change does not authorize.

## 9. Edge Cases

- **apt landscape drift** — Condition: apt package versions differ from the pinned figures at implementation time. Expected: the pins are re-verified against live apt facts before implementation begins. Resolution: revise the affected criterion elements (the R-3/SC-1/SC-4 version figures) in place with the re-verified facts, recorded in the validation record and re-validated; implementation then follows the revised criteria.
- **Working-tree drift (glulxercise vendored before this lands)** — Condition: `test/games/glulxercise/` exists at implementation time. Expected: R-4's completion-claim prohibition is re-derived against the then-current tree before implementation begins. Resolution: revise R-4 and SC-3 in place (the completion claims become legitimate), recorded in the validation record and re-validated; implementation then follows the revised criteria.
- **I7 release drift** — Condition: a newer stable Inform 7 release exists at implementation time. Expected: the version pins are re-verified before implementation; a pin change is the provision script's concern (sibling spec `inform7-godot-dev#17`) — these docs follow the script's pin. Resolution: revise the affected criterion elements in place to the script's pin, recorded in the validation record and re-validated; implementation then follows the revised criteria.
- **Provision-script ordering** — Condition: the parent's `scripts/provision-inform.sh` does not exist when this spec's implementation lands. Expected: the two siblings land together under one approval. Resolution: if the sibling is deferred, the criterion elements naming the script are revised in place (re-derived to the manual source-build form) in the same workflow, recorded in the validation record and re-validated, before this spec's implementation proceeds — the gate then applies to the revised criteria.
- **Twin divergence** — Condition: one twin edited without the other. Expected: cannot pass — both twins are edited in the one change. Resolution: SC-6's instrument fails until they agree.
- **D7 byte-preservation slip** — Condition: an edit lands inside D7's own text. Expected: never — the correction rides the new entry. Resolution: SC-5's diff instrument fails.

## 10. Completion gate

Every success criterion SC-1–SC-7 passes before the deliverable is complete; partial implementation is not permitted.

🤖 Co-authored with AI: build (deepseek-v4-pro)
