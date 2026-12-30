# Changes to date — RNG path, test baseline, dev-environment alignment

Consolidated record of all changes made 2026-12-29 and 2026-12-30. Companion specs this file summarizes:
`glulx-rng.md` (scaffold + golden vectors) and `glulxercise.md` (known-good suite + baseline).
Evidence tiers per repo convention: corpus / metadata / log / online.

## 1. Decision log

| # | Decision | Rationale (evidence) |
|---|---|---|
| D1 | VM RNG algorithm locked to glulxe's spec-pinned **xoshiro128\*\*** + SplitMix32 (`osdepend.c` 230–326, POSIX macro path). | Glulx spec pins the generator for cross-interpreter determinism (online: Glulx-Spec.md); port-verbatim policy (corpus: `glulxe-port-notes.md` landmine 5). |
| D2 | Rejected the **GodotXoshiro256++** asset (store.godotengine.org; reviewed 2026-12-29) as reference. | Different family member (256++ vs 128\*\*), SplitMix64 seeding — sequences diverge from glulxe, breaking save/restore parity and the M4 divergence-bisect plan. Only its GDScript `logical_shr`/`rotl` shapes and Rust-vector test methodology were adopted as ideas. (online: asset listing + source) |
| D3 | RNG lives in a dedicated self-contained class `vm/GlulxRNG.gd` (RefCounted, zero VM deps). | Vector-testable without a full VM; two consumers (exec.c opcodes, serial.c detstate); matches the `GlulxMemory` split precedent. (corpus: file-spec layout) |
| D4 | Unit correctness = **golden vectors from a verbatim compiled C extraction** (`gcc -O2`, Linux x86-64, 2026-12-29), embedded in `glulx-rng.md` §6. | glulxercise's `DRandomTest` is self-referential (interpreter vs itself) and cannot catch a wrong-but-deterministic algorithm; the compiled reference C is authoritative. (log: generated vectors) |
| D5 | Unit harness `test/harness/rng_test.gd`: 23 mandatory assertions (golden streams ×7, reseed reproducibility, detstate at 0/10 draws, raw 4-word restore, wrong-size detstate, seed-0 native branch, range discipline, fresh-instance statics, copy semantics, distinct streams). | Mirrors glulxercise `DRandomTest`'s reseed/distinctness pattern while keeping value-level authority in the C vectors. (corpus: `glulx-rng.md` §7) |
| D6 | **Glulxercise adopted as the known-good suite / starting point for the full VM** (public domain, cited as definitive by Glulx-Spec). `detrandom` = first byte-diff gate; `random` = structural-only, never transcript-diffed (time-seeded by design; `--rngseed` does not stabilize it). | glulxe ships no tests (corpus: repo contents); glulxercise exercises every opcode family; public domain ⇒ vendorable and committable. (online: eblong.com/zarf/glulx/) |
| D7 | Toolchain pinned: suite build via apt **`inform6-compiler` 6.42**; reference VM via root-repo **`scripts/build_reference.sh`** (no apt package for glulxe/cheapglk exists); Godot = root rig's vendored 4.8 (**apt `godot3-server` is Godot 3 — unusable** for GDScript 4). | Verified against this machine's apt (log). |
| D8 | Development environment = root dev-repo **`inform7-godot-dev`** (vendored Godot 4.8 via `provision-godot.sh`, headless wrapper `godot.sh`, editor rig `launch.sh` + gdmcp :9080, `run_tests.sh`). No scratch projects, no bare godot invocations. | Root-repo AGENTS.md rules (corpus: parent repo). |
| D9 | Repo hygiene: all work migrated from a stale detached clone (old pre-#6 layout at `c0883ff`, no remote) into the live submodule checkout (`dev/addons/glulxe_gd`); the stale clone was deleted after verifying `c0883ff` is an ancestor of live HEAD (nothing lost). | (corpus: git history) |
| D10 | Roadmap updated: M0 → **active** (rig, reference build, `load_story` done; glulxercise baseline pending), M1 RNG bullet → `GlulxRNG` + 23-check harness, M2 + `detrandom` gate, M6 fuzz stories = adopted sample story + media smoke + glulxercise. | (corpus: `docs/roadmap/*`) |
| D11 | Toolchain corrections (correct D7): apt **packages glulxe** (0.6.1 — `apt-cache search glulx`) but **not cheapglk** (empty policy and search), so D7's "no apt package for glulxe/cheapglk exists" was wrong on glulxe; toolchain pin superseded: the apt `inform6-compiler` 6.42 suite-build pin is now the **fallback only** — the target source is the latest **Inform 7 stable (v10.1.2, `ganelson/inform`)** provisioned by the parent's **`scripts/provision-inform.sh`** into the gitignored `.tools/inform/bin/`, whose bundled inform6 (6.41) builds the library-free suite. | Corrects D7's claim (corpus: D7 above); apt probes, latest-I7 release + Flathub/.deb inspection 2026-12-30 (log); provisioning route landed with `inform7-godot-dev#17` (corpus: parent `scripts/provision-inform.sh`). |

## 2. File change inventory

| File | Change |
|---|---|
| `docs/spec/glulx-rng.md` | NEW — implementor-ready scaffold spec: algorithm, behavioral contract, masking rules, golden vectors (7 seeds × 16 draws + 5 aux cases), 23-assertion harness requirements, rig-based run flow. |
| `docs/spec/glulxercise.md` | NEW — suite + baseline spec: provenance + sha256, toolchain (apt/source/rig), reference-run mechanics (`--rngseed`, stdin transcripts), RNG class gate rules, milestone integration. |
| `docs/spec/changes-to-date.md` | NEW — this record. |
| `docs/roadmap/README.md` | M0 active with 3 checked items + baseline task; M1 RNG bullet → GlulxRNG + harness + spec links; M2 exit + `detrandom`; M6 exit → glulxercise fuzz. |
| `docs/roadmap/roadmap.yaml` | m0 status active + description/files; m1 description/files/acceptance (+ rng_test 23 checks); m2 acceptance + detrandom; m6 acceptance + glulxercise. |
| `docs/spec/file-spec.md` | Rows for `vm/GlulxRNG.gd`, `test/harness/rng_test.gd`, `test/games/glulxercise/`; docs row lists the new specs; parent-setup and test-run sections now name the root rig. |
| `docs/spec/glulxe-port-notes.md` | Landmine 5 enriched (class file, golden vectors, native branch = same engine time-seeded, detstate/Quetzal nuance, rejected asset record); port table annotates osdepend.c RNG part → `vm/GlulxRNG.gd`; Oracle section names `build_reference.sh` + glulxercise baseline. |
| `vm/GlulxeVM.gd` | Header port-map only: serial.c detstate via GlulxRNG; osdepend.c RNG part → `vm/GlulxRNG.gd`. No behavioral change. |

## 3. Provenance records (for audits)

- glulxercise artifacts (fetched 2026-12-29, eblong.com/zarf/glulx/): `.inf`
  sha256 `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9`; `.ulx`
  sha256 `b732127fee4cb266a5330981c1111fdfaba237134525754e063e6dc5f449b348`. Public domain.
- Golden RNG vectors: verbatim extraction of glulxe `osdepend.c` lines 230–326,
  `gcc -O2 -Wall -Wextra`, Linux x86-64, 2026-12-29; engine cross-checked against the
  canonical xoshiro128\*\* form from prng.di.unimi.it.
- Upstream refs: erkyrath/glulxe master (MIT); Glulx-Spec.md (iftechfoundation/
  ifarchive-if-specs) — `@random`/`@setrandom` semantics and "RNG not part of saved-game
  state"; glulxe `unixstrt.c` argument table (`--rngseed`).

## 4. Branches / PRs

- Submodule repo (`michael-conrad/inform7-godot`): branch `feature/rng-setup-specs`.
- Root dev-repo (`michael-conrad/inform7-godot-dev`): branch `feature/rng-setup-specs-pointer`
  (submodule pointer bump; depends on the submodule PR merging first).

## 5. Not done (explicitly out of scope of these changes)

- No implementation scaffolded: `GlulxRNG.gd` and `rng_test.gd` are implementor-owned
  deliverables, specified but not written (per `glulx-rng.md`).
- glulxercise not yet vendored/baselined (M0 pending task).
- Save/restore detstate wiring is M3; `op_random`/`op_setrandom` dispatch wiring is M1.
