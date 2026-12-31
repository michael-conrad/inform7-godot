# Plan — inform7-godot#18: M1 Seams/foundation (MachineState, StoreTarget, operand table, router skeleton, RNG wiring)

## 1. Goal

This plan implements the approved spec `inform7-godot#18` (`.issues/18/spec.md`): the M1
composition foundation — re-home the VM state scalars into a thin mutable `MachineState`,
establish `StoreTarget` as the single `store_operand` implementation (four dest modes,
verbatim port), port `lookup_operandlist` as the operand table, make `_execute_loop` the
thin router (decode → fetch → dispatch → store), and wire `op_random`/`op_setrandom` to the
delivered `GlulxRNG` — while `load_story` (M0, inform7-godot#8) and `GlulxMemory` behavior
stay unchanged. Work lands in the inform7-godot submodule; each item is one commit cycle;
the deliverable's proof surface is headless GDScript harnesses run via the parent rig.

## 2. Execution surface

- **Repository / branch.** The inform7-godot submodule (`dev/addons/glulxe_gd`), feature
  branch `feature/18-m1-seams` created from trunk `main` @ `5858bd3` (branch mechanics per
  the git-workflow-branch card; one commit per item, commit-message shape per
  git-workflow-commit; the parent-repo pointer rides later per the deferred-drift clause —
  no parent PR is part of this authorization).
- **File-edit surface (gdmcp-primary rule).** All plugin `.gd` file edits route through the
  editor session (`./launch.sh --editor-only`) + the gdmcp CLI (`.tools/gdmcp/bin/gdmcp`,
  loopback `:9080`), never hand-edits. If gdmcp has no write surface for a given edit class,
  the gap is recorded per the implement card's adapt-and-report clause — never silently
  hand-edited. The editor session is a session resource: closed when the unit's work hands
  off.
- **Test execution surface (sanctioned build/test tooling).** Headless runs via the parent
  `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/...` (the parent
  repository's documented rig — the sanctioned toolchain for this submodule change; the
  submodule carries no own wrapper). Vendored reference build tree `.tools/ref-terp/`
  (gitignored) is the pinned operand-table/extraction ground; it is analysis tooling, not a
  build surface for the port code.
- **Boundary exclusions** (each with its ground):
  - `vm/GlulxRNG.gd` untouched — RNG engine delivered by inform7-godot#11; spec §2
    Not-Included; SC-6 wires dispatch only.
  - `glk/*` untouched — the Glk integration slice is the integration sub-spec.
  - `GlulxMemory` accessors' behavior unchanged (R-6) — the only surface in that file is
    the existing `mask32` helper being designated the single `mask32` (item I-5).
  - M0 harness asserted **outputs** unchanged — the M0 harness accession re-homes
    accessor paths only (moved fields read `vm.state.*`); the acceptance output diff
    (SC-7) must be zero.
  - No opcode-family handlers beyond the RNG wiring — the family sub-specs own the
    opcodes (umbrella chart items 2–10); the unit ships the registry + router machinery
    only.
  - No roadmap or port-notes doc edits — the roadmap/deferral wording adjustment is the
    umbrella's (inform7-godot#17 R-8), not this unit's.

## 3. Items — one per success criterion

Item N's commit is item N+1's RED precondition. Each item is atomic, committable,
revertable, and independently verified.

### I-1 — `MachineState` (SC-1)

- **Deliverable:** `vm/MachineState.gd` — a `RefCounted` data record holding exactly the
  R-1 register set (`pc, prevpc, stackptr, frameptr, valstackbase, localsbase, endmem,
  ramstart, endgamefile, stacksize, stringtable, protectstart, protectend, origendmem`),
  the stack bytes (`PackedByteArray`), the call-stub stack (a data array of stub records
  whose field shape this unit does not pin — see Deferrals), and the `GlulxMemory`
  reference — with no methods and no `GlulxeVM` reference. The
  registers move home: `GlulxeVM` holds `state: MachineState` as their single home
  (`load_story`'s register commits land on `state.*`, including `extstart` →
  `state.endgamefile`); the file-format commit fields that R-1 does not name (`magic`,
  `version`, `startfunc`, `decodingtbl`, `checksum`) stay on `GlulxeVM` as load_story's
  commit surface; the M0 harness accessor re-home (`test/m0/dump_header.gd`,
  `test/m0/load_reject.gd`) touches only the moved fields' read paths.
- **RED:** `vm/MachineState.gd` does not exist — the SC-1 fact check (class declaration,
  field set, zero `func` definitions, zero `GlulxeVM` tokens) fails; the registers'
  single-home check fails against the trunk shape where they live on `GlulxeVM`.
- **GREEN:** the file + re-home as deliverable above, minimal — no speculative additions.
- **Tier marks:** no authored test — instrument class: fact check (file facts), recorded.
- **Instrument:** fact check: read/grep `vm/MachineState.gd` for `extends RefCounted`, the
  14 named fields, absence of `func `, absence of `GlulxeVM`; grep `vm/GlulxeVM.gd` to
  assert no duplicated register declarations; run both M0 harnesses (parent `godot.sh`),
  assert green.
- **Guard:** load_story/GlulxMemory behavior (SC-7) — the two M0 harnesses re-run
  immediately after this item and at chain end (I-10), asserted outputs identical.

### I-2 — `StoreTarget.store_operand` (SC-2)

- **Deliverable:** `vm/StoreTarget.gd` — `RefCounted` collaborator holding the
  `MachineState`; `store_operand(desttype, destaddr, storeval)` ported verbatim from
  `operand.c` 601–629: desttype 0 discards; 1 = `MemW4(destaddr)`; 2 = `destaddr +=
  localsbase` then `StkW4(destaddr)`; 3 = stack-overflow guard (`stackptr+4 >
  stacksize` → fatal "Stack overflow in store operand."), `StkW4(stackptr)`,
  `stackptr += 4`; unknown desttype → fatal "Unknown destination type in store operand."
  Fatales are modeled as a `signal fatal(message)` on the collaborator that the composition
  root (and the harness) connects — deterministic observation, no silent truncation.
  Stack writes execute against `state.stack` bytes (big-endian), memory writes through
  `GlulxMemory.write4`.
- **RED:** `vm/StoreTarget.gd` does not exist and no `store_operand` implementation exists
  on trunk — the dest-mode harness cannot load the class and fails.
- **GREEN:** the file + the four dest modes verbatim; the harness
  `test/m1/store_target_test.gd` drives each desttype 0–3 against a fabricated
  `MachineState`, asserting memory/stack bytes and `stackptr`, plus both fatal paths
  observable (signal).
- **Tier marks:** `pr-validation` + spec tag `pr-validation-ig18` (code-specific change
  test for inform7-godot#18; on-demand run via the parent rig, never a default run).
- **Instrument:** run `test/m1/store_target_test.gd` headless via `scripts/godot.sh`; all
  dest-mode + fatal assertions green.
- **Guard:** no existing behavior threatened by a new file; `GlulxMemory` accessor parity
  rides the M0 harnesses' green (re-run at I-10).

### I-3 — `store_operand_s`/`store_operand_b` masking (SC-3)

- **Deliverable:** `vm/StoreTarget.gd` gains `store_operand_s(desttype, destaddr,
  storeval)` and `store_operand_b(desttype, destaddr, storeval)` — the verbatim
  `operand.c` 631–693 masking variants — and the SC-3 assertions join
  `test/m1/store_target_test.gd`.
- **RED:** the `_s`/`_b` methods do not exist — the harness's masking assertions
  (`store_operand_s(3, 0, 0x1FFFF)` pushes `0xFFFF`; `store_operand_b(1, addr, 0x1FF)`
  writes `0xFF`) fail.
- **GREEN:** add both methods verbatim from `operand.c` 631–693: `_s` masks `& 0xFFFF`
  (mode 1 = `MemW2`, mode 2 = `StkW2`, mode 3 still pushes 4 bytes), `_b` masks `& 0xFF`
  (mode 1 = `MemW1`, mode 2 = `StkW1`, mode 3 pushes 4 bytes); discard and unknown
  desttype fatal paths identical to `store_operand`.
- **Tier marks:** the harness grows (same `pr-validation-ig18` marks; no new file).
- **Instrument:** the masking assertions in `test/m1/store_target_test.gd` green
  headlessly; prior I-2 assertions unaffected (in-harness regression guard).
- **Guard:** mode-3 `_s`/`_b` push 4 bytes (asserted, reference behavior); I-2's dest-mode
  assertions unchanged and still green.

### I-4 — operand table + golden extraction (SC-4)

- **Deliverable:** (a) verbatim vendored upstream `operand.c`, `glk.h`, `glulxe.h`,
  `opcodes.h` under `reference/upstream/`, with a README section (URLs, sha256, fetch
  date, applicability — the refresh procedure mirrors the RNG section); (b)
  `vm/OperandTable.gd` — the ported `lookup_operandlist`: a const Dictionary opcode →
  `{count, storage, modeforms}`, one row per `opcodes.h` opcode (150 rows, including the
  float/double rows as operand.c carries them under their support guards); (c) golden
  table constants committed in `test/m1/operand_table_test.gd`, derived by a one-shot
  compiled extraction of the pinned `.tools/ref-terp` build (method documented in the
  harness header and the reference README; constants pinned, never hand-edited to pass).
  The vendoring is not a code change: it is the repo's live-reference convention
  (AGENTS.md) applied because the golden extraction needs a refreshable provenance
  ground — the RNG-vector precedent (`reference/upstream/README.md`) names the same
  mechanism; no vendored file is compiled or shipped.
- **RED:** `vm/OperandTable.gd` does not exist and no golden comparison has a target — the
  operand-table harness fails to load/compare (no table on trunk).
- **GREEN:** the port + extraction as deliverable; the harness asserts (1) the derived
  golden set has exactly 150 opcodes (matching `opcodes.h`'s count, the spec's number) and
  (2) zero divergence between the ported table and the golden table across every row
  (count + per-operand Load/Store modeform).
- **Tier marks:** `pr-validation-ig18` (`test/m1/operand_table_test.gd`); the one-shot
  C extraction itself is scratch observation (ephemeral), its method documented, nothing
  committed beyond the pinned constants.
- **Instrument:** run `test/m1/operand_table_test.gd` headless; assert 150/150 and zero
  divergence; `sha256sum` of the vendored files recorded in the README.
- **Guard:** no existing behavior threatened; the vendored file hashes pin the extraction
  ground; the float/double rows carry the same guard semantics as `operand.c` (edge-case
  table), asserted inside the golden comparison.

### I-5 — `mask32` single-sourcing (SC-8)

- **Deliverable:** `vm/GlulxeVM.gd`'s `load_story` checksum loops re-homed to route
  through `GlulxMemory.mask32` (the single `0xFFFFFFFF` sites removed, behavior
  identical), with the executed single-source grep recorded.
- **RED:** the fact-check grep finds inline `& 0xFFFFFFFF` in `vm/GlulxeVM.gd`
  (`load_story`'s checksum loops, two sites) — the single-source condition fails on trunk.
- **GREEN:** re-home both sites through `GlulxMemory.mask32` (behavior-identical; the
  helper's canonical single home is `GlulxMemory.mask32`, designated here per R-7); assert
  the instrument's end state: over `vm/`, `0xFFFFFFFF` appears only inside the `mask32`
  helper definition — with `vm/GlulxRNG.gd` excluded per the spec's own §2 Not-Included
  (the delivered RNG engine's internal `MASK` const is that verbatim engine's material,
  and the criterion's own prohibition scopes to router-or-family files; this reading is
  the plan's, stated here so validation can judge it).
- **Tier marks:** no authored test — fact check (grep), recorded.
- **Instrument:** grep `vm/` for `0xFFFFFFFF` (excluding `vm/GlulxRNG.gd` per the ground
  above); assert hits only inside the `mask32` helper definition; run both M0 harnesses,
  assert green (checksum behavior byte-identical after the re-home).
- **Guard:** load_story checksum parity (m0 harness, green immediately and at I-10);
  `GlulxMemory` accessors untouched.

### I-6 — router skeleton (SC-5)

- **Deliverable:** `GlulxeVM._execute_loop` becomes the thin router: decode (read the
  opcode + operand-type bytes through `vm/OperandTable.gd`'s row) → fetch the Load
  modeform operands (small-const/large-const/local/stack-pop per the operand bytes) →
  dispatch through a family registry (opcode → handler the composition root holds; the
  unit registers no families — an unregistered opcode, or a table `NULL` row, takes the
  fatal path, C switch-default parity: fatal naming the illegal opcode) → apply
  `store_operand` for Store-modeform opcodes (the handler returns the value; value/side-
  effect split driven by the fetched operand table row, never hand-coded). The registry
  accepts an injected handler so the harness can drive a stub family. The composition
  root constructs and holds `MachineState`, `GlulxMemory`, `StoreTarget`, the table, and
  the registry. The C loop's glk-blocking (`await glk.select()`) event surface is NOT
  this unit's (integration sub-spec); the unit's tested contract is the synchronous
  decode → fetch → dispatch → store path.
- **RED:** `_execute_loop` is the trunk `push_error` stub — no router machinery exists; the
  fabricated-instruction harness cannot decode or dispatch an `op_add` (L,L,S) to a stub
  family.
- **GREEN:** the router as deliverable; `test/m1/router_test.gd` feeds the fabricated
  instruction stream and a stub family; asserts the family received both fetched Load
  values and the returned value was `store_operand`-ed per the Store operand.
- **Tier marks:** `pr-validation-ig18` (`test/m1/router_test.gd`).
- **Instrument:** run `test/m1/router_test.gd` headless; decode/fetch/dispatch/store
  assertions green.
- **Guard:** no inline `& 0xFFFFFFFF` is introduced by the router (SC-8's instrument
  re-run green at this commit; the delivered-final-state re-run is I-8's instrument,
  which follows every later `GlulxeVM.gd` edit — I-7's handlers included); I-2/I-3/I-4
  harnesses still green (the router composes them without modification).

### I-7 — RNG wiring (SC-6)

- **Deliverable:** the `op_random`/`op_setrandom` registry handlers in
  `vm/GlulxeVM.gd` — dispatch to `GlulxRNG.next_u32()`/`set_seed()` with the reference's
  range reduction, no RNG algorithm inline — and the RNG test section in
  `test/m1/router_test.gd` (golden-stream replication + mod/reduction assertions).
- **RED:** `op_random`/`op_setrandom` have no registry handlers — the RNG harness section
  fails (unregistered opcode fatal on dispatch).
- **GREEN:** register `op_random`/`op_setrandom` handlers: `op_random` dispatches to
  `GlulxRNG.next_u32()` and applies the reference's range reduction (range 0 → raw draw;
  ≥ 1 → `draw % range`; negative → `-(draw % -range)`, `exec.c` 663–672); `op_setrandom`
  dispatches to `GlulxRNG.set_seed()`. No RNG algorithm inline.
- **Tier marks:** the router harness grows (same `pr-validation-ig18` marks).
- **Instrument:** `test/m1/router_test.gd`'s RNG section: `op_setrandom(1)` then
  `op_random(0)` reproduces the `inform7-godot#11` golden stream for seed 1
  (`443636e7 …`, 16 draws, the stream's constants committed — reused, not re-derived);
  `op_random(5)` returns `draw % 5` and `op_random(-5)` returns `-(draw % 5)`, computed
  from the same committed golden stream; a further assertion that `op_setrandom(0)`
  passes through untouched (`use_native` true — the wiring never "fixes" seed 0 toward
  determinism).
- **Guard:** `git diff --exit-code vm/GlulxRNG.gd` — the delivered engine file stays
  byte-identical; `inform7-godot#11`'s `rng_test.gd` harness still green.

### I-8 — router structural record (SC-9)

- **Deliverable:** the executed SC-9 structural record: read `vm/GlulxeVM.gd`'s
  `_execute_loop`; assert the loop holds no inline opcode arithmetic/logic — decode,
  fetch, dispatch, and store all delegate (registry, table, `StoreTarget`); the
  assertion's evidence recorded in the issue's validation entry.
- **RED:** no executed structural record for the delivered router exists (the instrument
  has not been run against the unit's final router state — its evidence absent is the
  failing state).
- **GREEN:** run the instrument, record the pass.
- **Tier marks:** no authored test — fact check (read/grep), recorded.
- **Instrument:** read `_execute_loop` in the delivered state; document that every step
  delegates (the check the spec's SC-1-instrument-style read asserts); grep the loop body
  for opcode computation patterns (no numeric opcode constants wired to inline math);
  re-run SC-8's instrument against the delivered final state — grep `vm/` for
  `0xFFFFFFFF` (excluding `vm/GlulxRNG.gd` per I-5's recorded ground) and assert the only
  hit is inside the `mask32` helper definition — so the single-source condition carries a
  capture after every later edit to the unit's files.
- **Guard:** pure verification — no behavior at risk; the guard states that an observed
  inline-math defect remediates in I-6's concern (router), not here.

### I-9 — RNG delegation structural record (SC-10)

- **Deliverable:** the executed SC-10 structural record: read the `op_random`/
  `op_setrandom` dispatch implementation; assert it calls `GlulxRNG.next_u32()`/
  `set_seed()` and contains no inline RNG algorithm (no xoshiro128\*\*/SplitMix32
  machinery).
- **RED:** no executed structural record for the RNG dispatch exists (the instrument has
  not been run against the delivered wiring — its evidence absent is the failing state).
- **GREEN:** run the instrument, record the pass.
- **Tier marks:** no authored test — fact check (read), recorded.
- **Instrument:** read the dispatch; assert the two `GlulxRNG` calls and the range
  reduction's presence as the only arithmetic; grep for SplitMix32/xoshiro constants
  (`0x9E3779B9`, `0x85EBCA6B`, `0xC2B2AE35`) in `vm/GlulxeVM.gd` — zero hits expected.
- **Guard:** pure verification; a defect remediates in I-7's concern.

### I-10 — M0 acceptance re-run + full-suite gate (SC-7)

- **Deliverable:** the executed M0 acceptance evidence on the refactored shape: the
  complete `load_story` + header-dump run against a real built `.ulx` diffed against
  `glulxdump` (`inform7-godot#8`'s recorded instrument, via the parent rig:
  `scripts/build_story.sh` + `.tools/ref-terp`'s `glulxdump`), plus the M0 rejection
  harness; zero divergence, and the session's full harness suite green for the PR-creation
  gate.
- **RED:** no executed M0 acceptance record exists for the unit's refactored shape (its
  evidence absent is the failing state).
- **GREEN:** execute the acceptance + full suite; record outputs.
- **Tier marks:** re-run of the M0 harnesses (`pr-validation` of the M0 specs — riding as
  this unit's regression evidence) + the new `pr-validation-ig18` harnesses.
- **Instrument:** parent-rig runs of `test/m0/dump_header.gd` (with a real story build
  diffed against `glulxdump`), `test/m0/load_reject.gd`, `test/harness/rng_test.gd`,
  `test/m1/store_target_test.gd`, `test/m1/operand_table_test.gd`, `test/m1/router_test.gd`
  — all green with captured output.
- **Guard:** zero divergence is the guard; any divergence is a defect against R-6,
  remediated in the re-home concern (I-1), never accepted here.

## 4. Dependency order

I-1 → I-2 → I-3 → I-4 → I-5 → I-6 → I-7 → I-8 → I-9 → I-10.

- I-1 precedes all: the collaborators and the router inject `MachineState`.
- I-2 precedes I-3: `_s`/`_b` extend the same class contract; the harness file is created
  in I-2.
- I-3 precedes I-4 only in commit ordering (no technical dependency) — the operand-table
  harness is independent; the chain keeps one commit per item.
- I-4 precedes I-5: the final-state `mask32` grep instrument must run over the unit's
  full future file set shape; with the table in place no later item except the router
  adds code, and I-6's guard re-runs the grep.
- I-5 precedes I-6: the router's fetch arithmetic routes through the single `mask32`
  (R-7 — the helper is established before its first router use).
- I-6 precedes I-7: RNG wiring registers handlers in the router's registry.
- I-7 precedes I-8/I-9: both structural records assert the delivered router/RNG state.
- I-8/I-9 precede I-10: the acceptance re-run closes the unit on the fully asserted shape.
No cycles: every item's RED holds at its position in the chain.

## 5. Deferrals

- **VM-level fatal surface** (what a fatal does after the signal — error surfacing, exit
  contract): owned by the integration sub-spec (umbrella dependency item 11). This unit
  defines only the `signal fatal(message)` contract and stop semantics.
- **Glk event-loop await path** (`await glk.select()` scheduling of the router): owned by
  the integration sub-spec; this unit tests the synchronous router path.
- **Family registrations** (every opcode beyond `op_random`/`op_setrandom`): owned by the
  family sub-specs in the umbrella's dependency order; this unit ships the registry
  machinery only.
- **Call-stub record shape** (the stub records' fields — desttype/destaddr/pc/stackptr
  and their exact contract): owned by the call/frame/stub family sub-spec (umbrella
  dependency item 4) and the M3 save-format surface; this unit ships the stack container
  as a data array only.
- **`*.gid`/`.uid` tracking policy** (editor-generated `.uid` files the editor session
  creates): repo file-spec policy, owned by the maintainer; this unit leaves them
  untracked (present trunk convention) and never `gitignore`s or stages them.
- **Golden-table extraction generator** (the one-shot C extraction): not committed
  (scratch), per the RNG-vector precedent; the committed provenance is the vendored source
  hashes + documented method in `reference/upstream/README.md`. Route: the README's
  refresh procedure pins regeneration.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| I-1 | SC-1 |
| I-2 | SC-2 |
| I-3 | SC-3 |
| I-4 | SC-4 |
| I-5 | SC-8 |
| I-6 | SC-5 |
| I-7 | SC-6 |
| I-8 | SC-9 |
| I-9 | SC-10 |
| I-10 | SC-7 |

Every spec SC (SC-1…SC-10) is covered by exactly one item; no item lacks its SC.

## 7. Verification summary

- **Authored tests (all `pr-validation-ig18`, on-demand via the parent rig, never a
  default run):** `test/m1/store_target_test.gd` (SC-2, SC-3), `test/m1/operand_table_test.gd`
  (SC-4), `test/m1/router_test.gd` (SC-5, SC-6).
- **Re-runs as regression evidence:** the M0 harnesses (`test/m0/dump_header.gd`,
  `test/m0/load_reject.gd`, inform7-godot#8's own tier) and `test/harness/rng_test.gd`
  (inform7-godot#11) at I-1/I-5 commit-time and at chain end (I-10).
- **Fact checks (recorded, no authored test):** SC-1/I-1, SC-8/I-5, SC-9/I-8, SC-10/I-9 —
  grep/read instruments, evidence recorded in the issue's validation entry.
- **Cycle-time vs PR-check-time:** items I-1…I-9 run their instruments at commit time in
  this session; I-10 runs the full suite (which is this repo's complete harness set) at
  chain end — the same captured output serves the PR-creation gate (b). No heavy tier
  exists in this unit; nothing is deferred to a scheduled run.
- **Failure modes the instruments do not observe, with the route that catches them:** (1)
  an op_random range-reduction corner beyond the tested cases (0, 5, −5) — route: the
  single handler path has no per-range branching beyond the three tested arms (verified by
  the I-9 read); (2) seeds other than the committed golden streams — route: the wiring is
  seed-agnostic (the I-9 structural read); (3) harness-only bugs (a harness asserting less
  than stated) — route: the fresh-context validation dispatch on this plan and the
  post-implementation verify PASS against the spec's SCs; (4) GDScript-int subtleties at
  the fetch level (e.g. large-const 64-bit sign interpretation) are exercised only against
  the synthetic add stream — route: the family sub-specs' own dispatch tests carry the
  real-opcode coverage.
