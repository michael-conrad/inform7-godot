# Spec — GlulxRNG: exact xoshiro128** RNG port + golden-vector harness (roadmap M1 item)

## 1. Intent and Executive Summary

**Problem Statement.** The plugin has no RNG implementation: `vm/GlulxRNG.gd` does not exist in the tree (verified 2026-12-30: `vm/` holds only `GlulxMemory.gd` and `GlulxeVM.gd`), and `test/harness/rng_test.gd` does not exist. Roadmap M1 carries the RNG item (exact port of glulxe `osdepend.c`'s seeded xoshiro128** + SplitMix32, golden-vector harness, dispatch wiring), and roadmap M2's first deterministic acceptance gate (glulxercise `detrandom` transcript diff) cannot run without the RNG. The implementation work is specified in the scaffold `docs/spec/glulx-rng.md` but is not anchored to any issue-store spec, so no plan → implement → PR cycle can start for it.

**Root Cause / Motivation.** The scaffold and its companion docs (roadmap amend, file-spec rows, port-notes landmine 5) were filed through inform7-godot#10, but the work was never registered in the issue store — no record carries the RNG implementation's spec, plan, or validation history. The developer's statement that the RNG parity ("the gamebooks work the same") is a behavior-parity duty at M1 (quoted in the sibling record `.issues/3/spec.md`) makes this the blocking prerequisite for M1's transcript gates and M2's `detrandom` gate.

**Approach Chosen.** Implement the two scaffold deliverables and nothing else: `vm/GlulxRNG.gd` (verbatim port of the reference RNG section and POSIX macro path) and `test/harness/rng_test.gd` (the 23-assertion golden-vector harness), verified headlessly through the parent rig. The scaffold document remains the operative normative source: algorithm step order, constants, vectors, assertion inventory, run flow — the deliverable implements it; this spec adds the acceptance and preservation surface the implementation cycle gates on.

**Alternatives Considered & Why Discarded.**
- *Adopt the GodotXoshiro256++ asset (store.godotengine.org) as the reference* — discarded: xoshiro256++ with SplitMix64 seeding, a different family member whose sequences diverge from glulxe; breaks sequence parity and the transcript gates. (Rejected in record D2 of `docs/spec/changes-to-date.md`; landmine 5 carries the record.)
- *Use glulxercise `DRandomTest` as the value-level authority* — discarded: it is self-referential (interpreter vs itself), so a wrong-but-deterministic algorithm passes; the compiled-reference golden vectors remain the authority, with DRandomTest's reseed/distinctness pattern mirrored. (Scaffold §6.1.)
- *Bundle the `op_random`/`op_setrandom` dispatch wiring into this change* — discarded: different file (`GlulxeVM.gd`), different concern, and the M1 opcode-dispatch work is its own roadmap bullet; bundling makes the change multi-concern and widens the diff the preservation gates must hold. Wiring follows in its own cycle.
- *Native Godot RNG for the seeded path* — discarded by the settled roadmap decision (record `.issues/3`, R-2): cannot produce sequence-identical transcripts against the reference interpreter.

**Key Design Decisions.**
1. Port-verbatim policy: no algorithmic changes, no "improvements" — every divergence from the C is a bug (scaffold §2). Tradeoff: none for the stated problem; the acceptance gates are sequence-identity gates.
2. RNG in a self-contained `RefCounted` class with zero VM dependencies, vector-testable headlessly without a full VM (follows the `GlulxMemory` split precedent; file-spec row carries the shape). Tradeoff: one small shared-nothing class instead of RNG-in-VM, which keeps the oracle cheap.
3. Vector authority = compiled upstream C extraction, embedded in the scaffold §6; the harness asserts those tables and is run via the parent rig. Tradeoff: the vectors pin the build platform's semantics (mod-2³² wrapped arithmetic), which is exactly the semantics the port must reproduce.
4. This change writes only the two new files; every existing plugin file stays untouched (preservation criteria gate it). Tradeoff: the M1 opcode bullet gains no RNG benefit until the wiring cycle — accepted, matching milestone granularity.

**User Intent / Original Prompt.** Developer statements, quoted verbatim and dated:
- (Session 2026-12-29, carried in record `.issues/3/spec.md`): "we want the new VM in Godot to closely match the reference VM in behavior so that the gamebooks work the same."
- (Session 2026-12-29, record `.issues/3/spec.md`): "revise roadmap as needed, be sure to keep things broken down into multiple steps to prevent agent overload" — milestone granularity instruction.
- (Session 2026-12-30, this record's filing session): "the RNG spec is missing, did you not create it?" ... "Where is the spec you were to file for the RNG class file?" ... "I do not have a spec for the RNG" ... "read the fucking skill cards that need to be fucking loaded to fucking file the proper fucking spec" — the developer identified the missing spec-anchoring of the RNG implementation work and directed the spec filing this record carries.

Observed failure (2026-12-30): no `vm/GlulxRNG.gd` and no `test/harness/rng_test.gd` in the tree at submodule trunk `0409b7f`; `docs/spec/glulx-rng.md` present but no `.issues/` record anchored the implementation work.

## 2. Not Included

- `op_random`/`op_setrandom` dispatch wiring in `GlulxeVM.gd` — separate M1 opcode work, own cycle (design decision 4).
- glulxercise vendoring/baselining and the `detrandom` gate run — M0 pending task and M2 acceptance work, own records.
- RNG detstate save/restore integration — M3 work.
- Changes to `docs/spec/glulx-rng.md`, `docs/spec/glulxercise.md`, roadmap files, file-spec rows, or port-notes — the scaffold and its companions stay authoritative and byte-unchanged by this work (preservation, R-8).
- Any parent-repo file change — the deliverables are submodule files; the parent project is only the execution surface (`scripts/godot.sh`), untouched.

## 3. Requirements

- R-1 (SHALL): the deliverables SHALL exist at the scaffold's declared paths: `vm/GlulxRNG.gd` and `test/harness/rng_test.gd`, the class declared `class_name GlulxRNG`, `extends RefCounted`, with no Node/scene/engine dependency, and the harness `extends SceneTree` with `_initialize()` running the checks per the scaffold §1/§4/§7. [developer statement: RNG parity duty; scaffold §1]
- R-2 (SHALL): `GlulxRNG.gd` SHALL port the reference RNG section verbatim — glulxe `osdepend.c` lines 230–326 with the POSIX native-RNG macro path (fallback block, lines 221–224), Windows `rand_s` path not ported — same state layout, operation order, and constants, with the public surface exactly `set_seed(seed: int)`, `next_u32() -> int`, `get_detstate() -> Dictionary`, `set_detstate(flag: bool, table: Array)` and the private helpers SplitMix32 seeding, raw 4-word load, and the xoshiro128** step per scaffold §2's table — and, within `set_seed`, the seed-0 branch SHALL seed that same engine from the low 32 bits of unix seconds (`int(Time.get_unix_time_from_system()) & 0xFFFFFFFF`, matching C's `time(NULL)` glui32 truncation) rather than any other entropy source. [developer statement: parity; scaffold §2, §4]
- R-3 (SHALL): the class SHALL hold the scaffold §4 behavioral contract: initial statics (state table all zeros, `use_native == true`); `set_seed(0)` sets `use_native = true` and seeds the same engine from the low 32 bits of unix seconds; nonzero seed seeds via SplitMix32; `get_detstate()` returns a copy (`flag + exactly 4-word table`); `set_detstate` sets the flag unconditionally, loads the table only at size 4, otherwise leaves the state unchanged, silently; reseeding restarts the sequence and `set_detstate` restores a mid-stream position exactly. [scaffold §4]
- R-4 (SHALL): every arithmetic result at the scaffold §5 sites SHALL be masked `& 0xFFFFFFFF` (seed + 0x9E3779B9, both SplitMix32 multiplies, `s1 * 5`, the rotate, `* 9`, `s1 << 9`, the `rotl(..., 11)`), so every state word stays in `0..0xFFFFFFFF` as a non-negative int. [developer statement: parity; scaffold §5 — the divergence class D4 identifies]
- R-5 (SHALL): the harness SHALL assert the scaffold §6 golden vectors exactly — the 7 seeds' 16-draw sequences and the additional reference values — as the 23 mandatory assertions of scaffold §7, with the §7 output contract (`FAIL: <label> (got <g>, want <w>)` lines; final line `RngTest: <N> checks passed` / `RngTest: <f>/<N> checks FAILED`; `quit(0)` all green, `quit(1)` on any failure). [scaffold §6, §7]
- R-6 (SHALL): the harness SHALL run through the parent rig headlessly — `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd` from the parent repo root — with the run's expected outcome `RngTest: 23 checks passed`, exit 0. [scaffold §8]
- R-7 (SHALL NOT): the deliverables SHALL NOT use Godot's RNG (`RandomNumberGenerator`, `randi()`, `randf()`) anywhere; SHALL NOT add public API beyond the R-2 four methods (no `jump()`/`long_jump()`, no floats, no range helpers); SHALL NOT reject an all-zero state table; SHALL NOT emit `push_error`/`push_warning` from the contract surface. [scaffold §4; scaffold §2 Windows-path exclusion; landmine 5 record]
- R-8 (preservation, SHALL NOT): the existing docs SHALL NOT change: the file-spec rows for both deliverables (`docs/spec/file-spec.md`), the `glulx-rng.md` content including its §6 vector tables, and port-notes landmine 5's pointer to the RNG deliverable; no existing plugin file's tracked content SHALL change (`GlulxeVM.gd`, `GlulxMemory.gd`, and the rest) — the diff touches only the two new files. [design decision 4; scaffold §9 bullets 2–4]
- R-9 (SHALL NOT / scope): no VM dispatch or Glk-shim code SHALL gain RNG behavior in this change; nothing outside the two deliverable files may import, preload, or call `GlulxRNG`. [design decision 4; alternative 3 discarded]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | The delivered harness passes all 23 assertions via the parent rig: run exits 0 with final output line `RngTest: 23 checks passed` | behavioral | run `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd` from the parent repo root; observe exit code 0 and the final line |
| SC-2 | Both deliverable files exist at the R-1 paths with the declared class shape (`GlulxRNG` = RefCounted, no Node dependency; harness `extends SceneTree` with `_initialize()`) | structural | open both files: read the `class_name`/`extends` declarations and the harness entrypoint |
| SC-3 | The class's public surface is exactly the R-2 four methods (names and signatures per the scaffold §2 table) with no additional public method; the seed-0 branch of `set_seed` seeds the same engine from the low 32 bits of unix seconds rather than any other entropy source; and no code path treats an all-zero state table as invalid (the R-7 no-rejection clause) | structural | read `GlulxRNG.gd`: enumerate `func` declarations minus the three private helpers; compare against the §2 table; read the `set_seed(0)` branch and verify the seeding expression matches the scaffold §4 time-seeding form (`Time.get_unix_time_from_system()` masked to the low 32 bits, feeding the xoshiro engine); read the whole file and verify no conditional rejects or special-cases an all-zero `xo_table` (no `[0,0,0,0]` validity gate — the `set_detstate` load path and any validity checks are read in full) |
| SC-4 | Every arithmetic result at the scaffold §5 sites is masked `& 0xFFFFFFFF`, and a masked negative value cannot appear in state or output | structural | read the class: locate each §5 site (seed sum, both SplitMix32 multiplies, `s1 * 5`, rotate, `* 9`, `s1 << 9`, `rotl(…, 11)`) and verify each is masked; SC-1's passing golden streams corroborate non-negativity |
| SC-5 | No Godot RNG usage, no extra public API beyond R-2, no zero-state rejection, no `push_error`/`push_warning` anywhere in the two deliverables | structural | grep both deliverables for `RandomNumberGenerator`, `randi()`, `randf()`, `push_error`, `push_warning`, `long_jump` — zero hits |
| SC-6 | The harness carries the scaffold §6 vectors exactly: the full 7-seed table (16 draws each), the five additional reference value sets, and the 23-assertion inventory of scaffold §7 | structural | diff the harness's vector literals and assertion inventory against `docs/spec/glulx-rng.md` §6/§7 content — value equality, zero divergence |
| SC-7 | The scoped diff of the work touches only the two new deliverable files; file-spec rows, `glulx-rng.md`, port-notes landmine 5, `GlulxeVM.gd`, and `GlulxMemory.gd` are unchanged | structural | `git diff --stat` scope inspection and `git diff --exit-code` on the preserved files at the implementation branch |

## 5. Dependencies

| Reference | Relationship | Status |
|---|---|---|
| `docs/spec/glulx-rng.md` | the operative normative source the deliverables implement (algorithm, vectors, harness inventory, run flow) | satisfied (present at submodule trunk `0409b7f`, verified 2026-12-30) |
| `docs/roadmap/README.md` M1 | the roadmap item this work implements and checks off | satisfied |
| parent repo `scripts/godot.sh` | the execution surface for SC-1's instrument | satisfied (provisioned; exercised 2026-12-29/#15 record) |
| parent repo `.tools/ref-terp/src/glulxe/osdepend.c` | the upstream source the vectors were extracted from (scaffold provenance, 2026-12-29) | satisfied |
| `docs/spec/file-spec.md` | deliverable rows 21/31; preserved content | satisfied (verified present 2026-12-30) |
| `docs/spec/glulxe-port-notes.md` landmine 5 | preserved pointer to the RNG deliverable | satisfied (verified present 2026-12-30) |
| `docs/spec/glulxercise.md` | suite rule (`random` structural-only, `detrandom` byte-diff) constraining later gates, not this change | satisfied |
| `test/harness/turn_diff.gd` | the SceneTree harness convention the new harness follows | satisfied (verified present 2026-12-30) |
| GitHub repo `michael-conrad/inform7-godot` | tracker + issue store hosting this record | satisfied |

## 6. Traceability

| Requirement | Success criteria |
|---|---|
| R-1 | SC-2 |
| R-2 | SC-3 |
| R-3 | SC-1, SC-3, SC-6 |
| R-4 | SC-4 |
| R-5 | SC-6 |
| R-6 | SC-1 |
| R-7 | SC-5, SC-3 |
| R-8 | SC-7 |
| R-9 | SC-7, SC-5 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| RNG scaffold | document | `dev/addons/glulxe_gd/docs/spec/glulx-rng.md` | bounded read, 2026-12-30 at trunk `0409b7f` — deliverable table §2, algorithm §3, contract §4, masking §5, vectors §6, harness §7, run flow §8 |
| Port notes | document | `dev/addons/glulxe_gd/docs/spec/glulxe-port-notes.md` | bounded read, 2026-12-30 — landmine 5 pointer to `vm/GlulxRNG.gd` and test path |
| File spec | document | `dev/addons/glulxe_gd/docs/spec/file-spec.md` | bounded read, 2026-12-30 — rows 21/31 naming both deliverables |
| Roadmap (human) | document | `dev/addons/glulxe_gd/docs/roadmap/README.md` | bounded read, 2026-12-30 — M1 RNG bullet (line 17) naming the exact port, the 23-check harness, the dispatch wiring follow-up |
| Roadmap (machine) | document | `dev/addons/glulxe_gd/docs/roadmap/roadmap.yaml` | **unverified** — the file does not parse under standard `yaml.safe_load` (scanner error at line 7, observed 2026-12-30); the load-bearing claims above rest on the README and the scaffold, not this file |
| Upstream RNG source | code | parent repo (inform7-godot-dev) `.tools/ref-terp/src/glulxe/osdepend.c` | verified by the scaffold's own extraction provenance (compiled 2026-12-29, `gcc -O2`, x86-64); this spec cites the scaffold's §6 vector provenance for the values |
| glulxercise suite spec | document | `dev/addons/glulxe_gd/docs/spec/glulxercise.md` | bounded read, 2026-12-30 — §4 suite rule cited for the gate-class constraint |
| Engine-generated `.uid` artifacts | metadata | untracked `*.uid` entries in `vm/`, `test/harness/` | observed 2026-12-30 in this checkout; the parent spec `.issues/5` (inform7-godot-dev) records their provenance |

## 8. Cost Frame

- Per-SC: SC-1 is one headless engine run through the rig (seconds); SC-2..SC-6 are bounded file reads/greps (seconds each); SC-7 is two git commands. Skipping SC-1's cost: the 23 assertions could hide a golden-stream divergence — the exact failure the compiled-C vectors exist to catch, and the one that breaks M2's `detrandom` gate. Skipping SC-4's cost: the unmasked SplitMix32 multiply wraps to a negative int in GDScript — the scaffold §5 records it as the #1 divergence bug, invisible until a seeded transcript gate fires. Skipping SC-7's cost: undocumented scope bleed into `GlulxeVM.gd` would couple the RNG landing to VM behavior changes its own cycle never validated.

## 9. Edge Cases

- **Masking overflow** — `(2³²−1) * 0x85EBCA6B` exceeds 2⁶³: unmasked GDScript arithmetic wraps to a negative; every §5 site masked (SC-4) keeps state words in range, and SC-1's golden streams show non-negative outputs.
- **Seed 0** — nondeterministic by spec mandate: the harness asserts `use_native == true` and a value in range only (assertion group 7), never a value; SC-6 verifies the harness carries exactly that range-only assertion.
- **Wrong-size `set_detstate` table** — flag flips unconditionally, table ignored at any size ≠ 4 (assertion group 6's two checks); SC-6 verifies both assertions are present.
- **Copy semantics** — `get_detstate()`'s table must be a `duplicate()`; callers mutating the returned table cannot corrupt the stream (assertion 10).
- **Reseed restart / mid-stream restore** — reseeding and `set_detstate` restore exact positions (assertions 2/3/5); restored streams must equal their reference sequences.
- **All-zero state table** — glulxe accepts it as a valid restore; the deliverable must not add a rejection (R-7). SC-1's runtime assertions do not exercise this absence (the restore assertion's table is non-zero; the fresh-instance assertion reads initial zeros without a rejection path) — the check is SC-3's whole-file read: no conditional rejects or special-cases an all-zero `xo_table`.
- **Native-branch engine identity** — the seed-0 branch seeds the *same* xoshiro engine with system time (low 32 bits), not Godot's RNG: SC-5's zero-hit grep on Godot RNG names is the engine check, SC-3's branch read verifies the time-seeding source; the time value itself is never asserted.

## 10. Completion gate

All of SC-1 through SC-7 pass before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)

## 10. Scope extension (developer directive, session 2026-12-30): live upstream RNG reference sources

Added scope after PR #12 was filed (rides the same branch/PR): track upstream reference sources applicable to the RNG per the new AGENTS.md convention. Two sources apply; both fetched live in the filing session:

- `reference/upstream/xoshiro128starstar.c` — canonical xoshiro128** file, David Blackman & Sebastiano Vigna, public domain, `https://prng.di.unimi.it/xoshiro128starstar.c` (fetched 2026-12-30; the site's current copy is version 1.1 with the site's newer arbitrary-jump section appended — the jump machinery does not apply to this port, R-7/scaffold §2, and no engine file consumes it).
- `reference/upstream/osdepend.c` — glulxe master `erkyrath/glulxe`, MIT, `https://raw.githubusercontent.com/erkyrath/glulxe/master/osdepend.c`, sha256 `5c53c9219e987806c3a43626213b18edcaa63f779a229308fbd2603fff5e037b` (fetched 2026-12-30). This is also today's live home of SplitMix32 (the standalone `prng.di.unimi.it/splitmix32.c` returns 404 live-verified today), matching the scaffold's citation of the RNG section.

Not applicable: vendor nothing else (no jump `f2x.c` machinery, no other PRNG families — the port's authority surface is exactly these two files' RNG-relevant content). Deliverable: the two verbatim files + a `reference/upstream/README.md` carrying per-file provenance (URL, fetch date, sha256, license, applicability) and the refresh procedure; no build/engine consumption path.

### Success criteria (extension)

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-X1 | The two vendored files are byte-verbatim for their stated sources, at `reference/upstream/`, with sha256 recorded in the README matching `sha256sum` | structural | diff each vendored file against the live fetch (`xoshiro128starstar.c`: URL fetch diff; `osdepend.c`: URL fetch diff) and run `sha256sum` |
| SC-X2 | `reference/upstream/README.md` states per-file provenance (URL, fetch date, sha256, license), applicability (which RNG port areas each informs, noting the jump section's non-applicability and SplitMix32's live home), and the refresh procedure | structural | read the README |
| SC-X3 | No consumption path: no build/scene file, script, or docs claim the vendored sources as compiled inputs; the plugin build and harness are untouched | structural | `git diff --stat` scope check; grep for the vendored filenames outside `reference/upstream/` |
