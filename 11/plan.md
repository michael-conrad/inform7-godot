# Plan — inform7-godot#11: GlulxRNG exact port + golden-vector harness

## 1. Goal

Deliver the two scaffold deliverables of record #11 — `vm/GlulxRNG.gd` (verbatim GDScript port of glulxe `osdepend.c` lines 221–326: seeded xoshiro128\*\* + SplitMix32, POSIX macro path only) and `test/harness/rng_test.gd` (the 23-assertion golden-vector harness) — satisfying spec record #11's SC-1..SC-7, verified headlessly through the parent repo's Godot rig. Spec source: `11/spec.md` on `issues-data`; operative algorithm/vector authority: submodule `docs/spec/glulx-rng.md` (§2–§7), unchanged by this work (preservation SC-7).

## 2. Execution surface

- Repository: the `inform7-godot` submodule (repo root = plugin directory, `dev/addons/glulxe_gd/`), branch `feature/11-glulx-rng` off its trunk, created before any file edit per the branch card.
- Verification rig: the parent dev-repo's `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd` from the parent repo root (build-tooling exclusivity: the parent rig is the sanctioned toolchain; no scratch Godot projects, no bare engine invocations).
- Boundary exclusions:
  - `GlulxeVM.gd`, `GlulxMemory.gd`, and every pre-existing plugin file — spec R-8/R-9 preservation; no wiring cycle in this work (spec design decision 4, own M1 cycle).
  - All docs (`docs/spec/glulx-rng.md` §6 vectors must remain byte-identical, file-spec rows, port-notes landmine 5) — spec R-8.
  - No `op_random`/`op_setrandom` dispatch, no glulxercise vendor, no detstate save/restore spec — spec §2 Not Included.

## 3. Items — one item per success criterion

- **Item 1 (SC-2, SC-3, SC-4, SC-5, SC-7 partial) — `vm/GlulxRNG.gd`.**
  **Deliverable** — the class per scaffold §1–§5: `class_name GlulxRNG`, `extends RefCounted`; public surface exactly `set_seed(seed: int) -> void`, `next_u32() -> int`, `get_detstate() -> Dictionary`, `set_detstate(flag: bool, table: Array) -> void`; private helpers `xo_seed_random_4` (raw 4-word load), `xo_seed_random` (SplitMix32), `xo_random` (xoshiro128\*\* step) with the §3 step order; state `xo_table` (4 ints) + `use_native: bool` (initials: zeros / true); seed-0 branch seeds the same engine from `int(Time.get_unix_time_from_system()) & 0xFFFFFFFF`; `set_detstate` sets the flag unconditionally and loads the table only at size 4, silently.
  **RED** — the file does not exist in the tree at trunk `0409b7f`; loading/instantiating `GlulxRNG` fails, and the harness of Item 2 cannot preload it.
  **GREEN** — write the single class file, verbatim port, every §5 arithmetic site masked `& 0xFFFFFFFF`, all four `func` API methods, three private helpers, no Godot RNG, no push_error/push_warning, no zero-state validity gate.
  **Tier marks** — no authored test in this item; the harness run of Item 2 is this item's behavioral verification (tier: harness-tier 23-assertion script, authored in Item 2).
  **Instrument** — structural reads + greps of `GlulxRNG.gd`: enumerate `func` declarations (4 public + 3 private, no extras); verify the `set_seed(0)` branch expression; verify each §5 site is masked; grep `RandomNumberGenerator|randi\(|randf\(|push_error|push_warning|long_jump` for zero hits; verify the full-file read for no `[0,0,0,0]` validity gate.
  **Guard** — the diff is limited to the new file (nothing existing edited); the golden-vector run of Item 2 guards algorithmic parity (any divergence at the §5 sites breaks a §6 stream).

- **Item 2 (SC-1, SC-6, SC-7) — `test/harness/rng_test.gd`.**
  **Deliverable** — the SceneTree harness per scaffold §7: `extends SceneTree`, `_initialize()` runs the exactly-23 mandatory assertions (7 golden streams, reseed reproducibility, state-after-10, detstate-at-0, raw restore, wrong-size flag flip, seed-0 range, 1000-draw range, fresh statics, copy semantics, distinct streams), vector literals byte-equal to §6, failure/summary/exit contract (`FAIL: <label> (got <g>, want <w>)`; final `RngTest: 23 checks passed` or `RngTest: <f>/<23> checks FAILED`; `quit(0)`/`quit(1)`).
  **RED** — the file does not exist; the rig run of Item 1's class has no harness to execute.
  **GREEN** — write the harness; run through the parent rig until `RngTest: 23 checks passed`, exit 0.
  **Tier marks** — harness-tier test authored here (test-discipline mark-on-creation: tier `harness`; runs on demand via the named rig command, never bound to a default run).
  **Instrument** — SC-1's executed run: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd` from the parent repo root; observe exit 0 and the final line. Structural: diff the harness's vector literals against scaffold §6 (value equality). SC-5 across both deliverables: grep `RandomNumberGenerator|randi\(|randf\(|push_error|push_warning|long_jump` over `vm/GlulxRNG.gd` and `test/harness/rng_test.gd` — zero hits in both (completing Item 1's same-token grep, which scopes to `GlulxRNG.gd` only). SC-7 closure: after both files exist, `git diff --stat` against the branch base shows only the two new files and `git diff --exit-code` on the R-8-preserved files (`GlulxeVM.gd`, `GlulxMemory.gd`, `docs/spec/glulx-rng.md`, `docs/spec/file-spec.md`, `docs/spec/glulxe-port-notes.md`) passes at the implementation branch; a touched preserved file is remediated by restoring trunk content before commit.
  **Guard** — vectors are extracted constants; editing a vector to make a failing assertion pass is prohibited (scaffold §9) — a mismatch means the class is wrong; re-verify against `docs/spec/glulx-rng.md`.

## 4. Dependency order

Item 1 → Item 2. Item 2's harness preloads the Item-1 class (its RED precondition is Item 1's commit); its SC-7 scope closing runs after both items' content exists. No cycles.

## 5. Deferrals

- `op_random`/`op_setrandom` dispatch wiring — routed to the M1 opcode cycle's own spec/plan (spec design decision 4).
- glulxercise vendoring/baselining and the `detrandom` gate — routed to M0/M2 records (spec §2).
- RNG detstate save/restore integration — routed to M3 (spec §2).
- Harness labels' exact wording beyond the §7 contract (`FAIL:`/summary lines) — implementation detail, owned by Item 2's §7 conformance.

## 6. Traceability

| Item | SC(s) |
|---|---|
| Item 1 | SC-2, SC-3, SC-4, SC-5, SC-7 |
| Item 2 | SC-1, SC-6, SC-7 |

All seven SCs covered; no orphans.

## 7. Verification summary

- Behavioral: SC-1 via the executed parent-rig run at cycle time (Item 2 instrument; rerun at PR-check time if the branch moves).
- Structural (fact checks by direct read/grep): SC-2..SC-6 at Items 1–2.
- Structural (git scope inspection): SC-7 at Item 2's instrument.
- Authored tests: `rng_test.gd`, tier `harness` (on-demand run; not in any default run).
- Unobserved failure modes the instruments do not catch, with routes: a §5 masking site accidentally passing only because golden vectors don't exercise its wrap (theoretical — all sites feed visible streams; caught by SC-4's structural read and SC-1's corroboration); an extra public method not present in any vector run (caught by SC-3's `func` enumeration); undocumented scope bleed (caught by Item 2's SC-7 instrument); reviewer-level judgment defects in the plan itself (caught by the plan validation dispatch before `implement`).

## 8. Status boundary

No status fields in this body; implementation state lives in the pipeline and the issue's validation record.
