# Plan — inform7-godot#19: M1 Arithmetic/logic family (13 opcodes, 32-bit masking, signed div/mod)

## 1. Goal

This plan implements the approved spec `inform7-godot#19` (`.issues/19/spec.md`): a new
`vm/ArithmeticOps.gd` family class (`RefCounted`) with one method per arithmetic/logic
opcode — `op_add..op_ushiftr`, 13 methods for 0x10–0x15/0x18–0x1E — ported verbatim from
the reference `exec.c` cases (masking, truncating signed div/mod with the two fatal errors,
dividend-signed mod, shift edge cases), registered into the delivered router's family
registry, and proven by a golden-vector harness plus executed structural records. Work
lands in the inform7-godot submodule; each item is one commit cycle; the proof surface is
headless GDScript harnesses run via the parent rig.

## 2. Execution surface

- **Repository / branch.** The inform7-godot submodule (`dev/addons/glulxe_gd`), feature
  branch `feature/19-m1-arithmetic` created from trunk `main` (tip verified live at branch
  creation per the git-workflow-branch card; one commit per item, commit-message shape per
  git-workflow-commit). Consumed prior state: inform7-godot#18's delivered seams
  (`vm/MachineState.gd`, `vm/StoreTarget.gd`, `vm/OperandTable.gd`, the router registry,
  `GlulxMemory.mask32`) — merged on trunk via the submodule's PR #29.
- **File-edit surface (gdmcp-primary rule).** All plugin `.gd` file edits route through the
  editor session (`./launch.sh --editor-only`) + the gdmcp CLI (`gdmcp scripts create` /
  `replace`, loopback `:9080`), never hand-edits. If gdmcp has no write surface for a given
  edit class, the gap is recorded per the implement card's adapt-and-report clause — never
  silently hand-edited. The editor session is a session resource: closed when the unit's
  work hands off.
- **Test execution surface.** Parent `scripts/godot.sh --headless --script
  res://addons/glulxe_gd/test/...` — the parent repository's documented rig, the sanctioned
  toolchain for this submodule change. Vendored reference source `.tools/ref-terp/src/glulxe/exec.c`
  is the verbatim-semantics analysis ground, read-only.
- **Boundary exclusions** (each with its ground):
  - `vm/GlulxRNG.gd`, `glk/*`, `docs/*`, `test/games/*` untouched — spec §2 Not-Included;
    the delivered RNG engine, Glk slice, and reference docs are other units' surfaces.
  - `vm/GlulxMemory.gd` untouched — the canonical `mask32` helper already lives there
    (inform7-godot#18 I-5); this family delegates to it, never re-homes it.
  - `vm/OperandTable.gd`, `vm/StoreTarget.gd` untouched — the
    seams are #18's delivered state (spec §2); this unit adds files, never edits theirs
    (the only pre-existing code files edited are `vm/GlulxeVM.gd`, for registration, and
    `test/m1/router_test.gd`, for the amended I-1 fixture update below).
  - No roadmap or port-notes edits — roadmap wording is the umbrella's (inform7-godot#17
    R-8). The working tree's inherited uncommitted doc edit
    (`docs/spec/glulxe-port-notes.md`) is session-inherited state, not this unit's surface:
    it is staged nowhere by this unit's commits and reported at handoff.
  - `*.uid` sidecar files stay untracked (present trunk convention; inform7-godot#18 plan
    deferral carried forward) — never staged.
  - Parent-repo tracked files untouched in this unit — the submodule pointer bump rides
    later under the parent repo's own pipeline (see Deferrals).

## 3. Items — one per success criterion

Item N's commit is item N+1's RED precondition. Each item is atomic, committable,
revertable, and independently verified.

### I-1 — `ArithmeticOps` class + router registration (SC-1)

- **Deliverable:** `vm/ArithmeticOps.gd` — a `RefCounted` class: `signal fatal(message)`
  (the `StoreTarget` fatal-surface precedent: deterministic observation, no silent
  truncation); a `mask32` method that delegates to the canonical `GlulxMemory.mask32`
  (the class holds an injected `GlulxMemory` reference — the single `0xFFFFFFFF` helper
  stays in `GlulxMemory.gd`, no second literal); an internal signed-32 view helper (the
  `_op_random` precedent: `if v >= 0x80000000: v -= 0x100000000`); and the 13 named
  methods — `add, sub, mul, div, mod, neg, bitand, bitor, bitxor, bitnot, shiftl, sshiftr,
  ushiftr` — each taking its Load operands as named int parameters, each normalizing its
  inputs through `mask32` and returning through `mask32` (the C `glui32` truncation;
  R-2/R-3). None writes to `MachineState`; none calls `store_operand` (the router stores).
  The semantics are exec.c verbatim: `add/sub/mul` `(a±/* b)` masked; `neg` `-(glui32)a`;
  bitwise ops; `bitnot` `~a` masked; `div`: signed view, `0` divisor → `fatal("Division
  by zero.")`, `-1` divisor with unsign-32 value `0x80000000` → `fatal("Division
  overflow.")`, else magnitude conversion with sign re-application (truncating toward
  zero, dividend-signed quotient per the C sign-handling, all four sign arms); `mod`:
  `0` divisor → `fatal("Division by zero doing remainder.")`, divisor `-1` with value
  `0x80000000` → `fatal("Division overflow doing remainder.")`, divisor magnitude made
  positive, result sign follows the dividend (all four sign arms); `shiftl`/`ushiftr`:
  count as signed 32-bit view, `< 0 || >= 32` → `0`, else the 32-bit logical shift; `sshiftr`:
  edge → `0xFFFFFFFF` if the sign bit of the (masked) value is set else `0`, else the
  sign-replicating arithmetic shift of the signed-32 view (GDScript `>>` on the negative
  int sign-extends; `mask32` takes the low 32 bits — this is the plan's stated mechanism,
  validation judges it). GDScript integer division/remainder are used only on non-negative
  magnitudes (the C code's own guarantee — host-language floor semantics are never
  reachable). On a fatal raise the method returns the masked `0` — the raised fatal ends
  execution; the value is never stored (the router guard below enforces the C
  never-store-after-fatal fact).
  **Amendment (2026-12-31, cycle I-1, the implement card's rule-4 re-evaluation pass:
  agent-authored artifact, amend-and-continue):** #18's `test/m1/router_test.gd` leg 3
  ("unregistered opcode is fatal") relied on the environment fact that no handler was
  registered for `0x10` — a fact the I-1 registration invalidates in the delivered
  composition. The leg's subject (the null-handler fatal machinery, C switch-default
  parity) is unchanged and stays verified: the fixture minimally fabricates the
  unregistered state it tests (`vm.families.erase(0x10)` after `_fab_vm()`, the
  harness-controlled registry whose injected-handler capability the #18 plan names) and
  keeps its opcode-name assertion. Ground: test-contract currency (the
  implementation-workflow's post-implementation step — a behavior change updates its
  dependent tests in the same cycle); the router machinery is not re-shaped by the edit.
  Router registration: in `vm/GlulxeVM.gd` — `const` preload, an `arith: ArithmeticOps` member
  constructed in `_init`, its `fatal` signal connected to the composition root's `_fatal`
  (the `_on_store_fatal` precedent), and the 13 family handlers registered:
  `_op_add`..`_op_ushiftr` wrapper methods (the `_op_random` naming precedent) that unpack
  the Load array onto the named methods and return the result. Router guard for
  never-store-after-fatal (C parity — `fatal_error` returns, never stores): in
  `_execute_instruction`, an `if stopped: return false` check immediately after
  `handler.call(args.loads)`, before any store. Ground for the registration inside a
  class-shape item: the spec's chosen approach names the router as the family's consumer
  (spec §1 Approach: "the router applies `store_operand`"; the umbrella family row
  delivers 13 executable opcodes) — the wiring is the R-1 class's integration half, not a
  second behavior.
- **RED:** `vm/ArithmeticOps.gd` does not exist on trunk (load of the class fails) and no
  0x10–0x1E family handler is registered (dispatch of `0x10` takes the unregistered-opcode
  fatal path) — the SC-1 fact check (class declaration, the 13 method names, zero
  `MachineState`/`store_operand` writes) fails against the trunk shape.
- **GREEN:** the file + registration + router guard as the deliverable above — minimal, no
  speculative additions.
- **Tier marks:** no authored test in this item — instrument class: fact check (read/grep),
  recorded.
- **Instrument:** fact check: read `vm/ArithmeticOps.gd` — assert `RefCounted`, the 13
  method names, zero `MachineState` member/method, zero `store_operand` reference; grep
  `vm/GlulxeVM.gd` — assert the 13 registrations and the post-handler `stopped` check.
  Guard run: the prior suite — `test/m0/load_reject.gd`, `test/m1/store_target_test.gd`,
  `test/m1/operand_table_test.gd`, `test/m1/router_test.gd`, `test/harness/rng_test.gd`
  (parent rig) — all green after the `GlulxeVM.gd` edit.
- **Guard:** the delivered seams' behavior (#18's SC-2/SC-5 assertions) — the router,
  `StoreTarget`, `OperandTable`, and M0/M1 harnesses re-run green at this commit; the
  `stopped`-check insertion is the only `_execute_instruction` change (its non-fatal
  dispatch path is exercised unchanged by `router_test.gd`).

### I-2 — value golden vectors (SC-2)

- **Deliverable:** `test/m1/arithmetic_test.gd` — the golden-vector harness
  (`extends SceneTree`, the `rng_test.gd` shape); a value section asserting each of the 13
  opcodes' operand → result against the exec.c semantics, with the constant vectors
  committed — never edited to make an assertion pass. Vectors (class-level `ArithmeticOps`
  calls, inputs given as unsign-32 values): the spec's named set — `add(0x7FFFFFFF,1)==0x80000000`,
  `add(0xFFFFFFFF,1)==0`, `mul(0x10000,0x10000)==0`, `div(0xFFFFFFF9,2)==0xFFFFFFFD`
  (-7/2 → -3), `div(7,0xFFFFFFFE)==0xFFFFFFFD` (7/-2 → -3), `mod(0xFFFFFFF9,2)==0xFFFFFFFF`
  (-7%2 → -1), `mod(7,0xFFFFFFFE)==1` (7%-2 → 1), `neg(0)==0`, `sshiftr(0x80000000,1)==0xC0000000`
  — plus the remaining sign arms and identity rows: `add(1,2)==3`, `sub(5,7)==0xFFFFFFFE`
  (-2 masked), `sub(3,1)==2`, `mul(3,4)==12`, `div(7,2)==3`, `div(0xFFFFFFF9,0xFFFFFFFE)==3`
  (-7/-2 → 3), `mod(7,2)==1`, `mod(0xFFFFFFF9,0xFFFFFFFE)==0xFFFFFFFF` (-7%-2 → -1),
  `neg(1)==0xFFFFFFFF`, `neg(0x7FFFFFFF)==0x80000001`, `bitand/bitor/bitxor` on
  `0xF0F0F0F0/0x0FF00FF0`, `bitnot(0)==0xFFFFFFFF`, `bitnot(0xFFFFFFFF)==0`,
  `shiftl(1,31)==0x80000000`, `ushiftr(0x80000000,31)==1`.
- **RED:** the harness does not exist on trunk — the SC-2 instrument is absent, so the
  value-behavior claim is unverifiable (its evidence absent is the failing state, the
  #18-structure-item precedent).
- **GREEN:** the harness authored and green headlessly (all vectors pass against the
  I-1 class).
- **Tier marks:** `pr-validation` + per-spec tag `pr-validation-ig19` (code-specific
  change test for inform7-godot#19; on-demand run via the parent rig, never a default run).
- **Instrument:** run `test/m1/arithmetic_test.gd` headless via `scripts/godot.sh`; all
  value vectors green.
- **Guard:** I-1's fact-check state holds (no semantics correction is made in this item —
  a failing vector remediates in I-1's concern and re-runs this harness, it is never
  "fixed" by editing a vector).

### I-3 — fatal-path vectors (SC-3)

- **Deliverable:** the fatal section joins `test/m1/arithmetic_test.gd`: a signal-capture
  harness asserts the four fatal paths with the exact messages — `div(x,0)` →
  `"Division by zero."`, `mod(x,0)` → `"Division by zero doing remainder."`,
  `div(0x80000000,-1)` → `"Division overflow."`, `mod(0x80000000,-1)` → `"Division
  overflow doing remainder."` — raised through `fatal` and never a silently wrong result.
- **RED:** the fatal section is not asserted on trunk-equivalent state (the harness's
  fatal section absent — the fatal-path claim's evidence absent is the failing state).
- **GREEN:** the section authored and green: each call raises exactly one `fatal` with the
  exact message string, the method returns (no exception escapes), and the harness count
  of captured signals is asserted.
- **Tier marks:** the harness grows (same `pr-validation-ig19` marks; no new file).
- **Instrument:** run `test/m1/arithmetic_test.gd` headless; fatal assertions green; the
  I-2 value section unaffected (in-harness regression guard).
- **Guard:** I-2's value vectors unchanged and still green.

### I-4 — shift-edge vectors (SC-4)

- **Deliverable:** the shift-edge section joins `test/m1/arithmetic_test.gd`: counts of
  `-1` and `32` (and `0xFFFFFFFF` as the unsign-32 view of a negative count) —
  `shiftl(a,-1)==0`, `shiftl(a,32)==0`, `ushiftr(a,32)==0`,
  `sshiftr(0x80000000,32)==0xFFFFFFFF`, `sshiftr(0x7FFFFFFF,32)==0` — plus the
  `sshiftr` edge arm at a negative count (`sshiftr(0x80000000,-1)==0xFFFFFFFF`).
- **RED:** the shift-edge section is not asserted (its evidence absent is the failing
  state).
- **GREEN:** the section authored and green.
- **Tier marks:** the harness grows (same `pr-validation-ig19` marks; no new file).
- **Instrument:** run `test/m1/arithmetic_test.gd` headless; edge assertions green;
  value + fatal sections unaffected.
- **Guard:** I-2/I-3 sections unchanged and still green.

### I-5 — masking single-sourcing record + full-suite gate (SC-5)

- **Deliverable:** the executed SC-5 structural record: read `vm/ArithmeticOps.gd` (its
  delivered final state); assert each of the 13 methods' return expression routes through
  the class's `mask32`; assert the class file contains no `& 0xFFFFFFFF` literal (the
  helper delegates, so the file's zero-literal state is the stronger form of the SC's
  assertion — the class's mask32 helper IS the delegate to the canonical
  `GlulxMemory.mask32`; this reading is the plan's, stated here so validation can judge
  it). Cross-file end state (inform7-godot#18 I-5's instrument, re-run): over `vm/`,
  `0xFFFFFFFF` appears only inside `GlulxMemory.gd`'s `mask32` helper definition — with
  `vm/GlulxRNG.gd` excluded per the recorded #18 I-5 ground (the delivered engine's
  internal `MASK` const) — and `vm/ArithmeticOps.gd` now a zero-literal file. Plus the
  chain-end full-suite gate: the complete harness set green for the PR-creation gate.
- **RED:** no executed structural record for the delivered family exists (its evidence
  absent is the failing state).
- **GREEN:** run the instrument, record the pass; run the full suite.
- **Tier marks:** no authored test — fact check (read/grep), recorded; the full-suite run
  re-rides the existing harness tiers (M0, #11, #18 `pr-validation-ig18`, this unit's
  `pr-validation-ig19`).
- **Instrument:** read/grep `vm/ArithmeticOps.gd` (13 return paths + zero `0xFFFFFFFF`
  literal) and grep all of `vm/` for `0xFFFFFFFF` (exclusions as stated); parent-rig runs
  of `test/m0/dump_header.gd` (with a real story build diffed against `glulxdump` per the
  M0 instrument), `test/m0/load_reject.gd`, `test/harness/rng_test.gd`,
  `test/m1/store_target_test.gd`, `test/m1/operand_table_test.gd`, `test/m1/router_test.gd`,
  `test/m1/arithmetic_test.gd` — all green with captured output.
- **Guard:** zero divergence is the guard; any divergence is a defect against R-2,
  remediated in the I-1 concern, never accepted here.

## 4. Dependency order

I-1 → I-2 → I-3 → I-4 → I-5.

- I-1 precedes all: every later instrument loads the class; I-2's vectors are meaningless
  without the delivered semantics.
- I-2 precedes I-3/I-4: one harness file created in I-2; the fatal and shift-edge sections
  grow it (the #18 I-2→I-3 growth precedent).
- I-3 and I-4 order only by commit chain (no technical dependency; sections are
  independent); I-4 runs second to keep one commit per item in a linear chain.
- I-5 precedes nothing: the closing record asserts the delivered final state and runs the
  chain-end suite.
No cycles: every item's RED holds at its position in the chain.

## 5. Deferrals

- **VM-level fatal surface** (what a fatal does after the signal — error surfacing, exit
  contract): owned by the integration sub-spec (inform7-godot#18 plan deferral carried
  forward); this unit defines only the `signal fatal(message)` contract and stop semantics.
- **Parent-repo submodule-pointer bump** (the parent's `dev/addons/glulxe_gd` gitlink
  after this unit's submodule PR): rides later under the parent repository's own pipeline;
  no parent PR is part of this authorization (the inform7-godot#18 recorded precedent).
  The inherited uncommitted pointer state (`2993395 → 61a5a29`, the #18 bump) and the
  parent's inherited `dev/project.godot` working-tree change are session-inherited state —
  never absorbed into this unit's commits; reported at handoff.
- **`*.gid`/`.uid` tracking policy**: repo file-spec policy, owned by the maintainer
  (inform7-godot#18 plan deferral carried forward); this unit leaves them untracked.
- **Float/double arithmetic** (`op_fadd` … `op_dpow`): deferred M7, spec §2 Not-Included
  — no float item exists here.
- No other deferred decisions: masking home, fatal surface, registration shape, view
  helpers, and every vector value are pinned in the items above.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| I-1 | SC-1 |
| I-2 | SC-2 |
| I-3 | SC-3 |
| I-4 | SC-4 |
| I-5 | SC-5 |

Every spec SC (SC-1…SC-5) is covered by exactly one item; no item lacks its SC.

## 7. Verification summary

- **Authored tests (all `pr-validation-ig19`, on-demand via the parent rig, never a
  default run):** `test/m1/arithmetic_test.gd` (SC-2 value section, SC-3 fatal section,
  SC-4 shift-edge section).
- **Fact checks (recorded, no authored test):** SC-1/I-1 (class shape + registration),
  SC-5/I-5 (single-sourced masking, executed record) — grep/read instruments, evidence
  recorded in the issue's validation entry.
- **Regression re-runs:** the prior suite at I-1 (seams guard) and at I-5 (chain end):
  M0 harnesses, `rng_test.gd` (inform7-godot#11's tier), the `pr-validation-ig18` M1
  harnesses, and this unit's `pr-validation-ig19` harness — the chain-end captured output
  serves the PR-creation full-suite gate.
- **Cycle-time vs PR-check-time:** items I-1…I-5 run their instruments at commit time in
  this session; the I-5 full-suite run is the same captured output the PR gate reads. No
  heavy tier exists in this unit; nothing is deferred to a scheduled run.
- **Failure modes the instruments do not observe, with the route that catches them:**
  (1) div/mod sign-arm corners beyond the four committed sign-arm vectors — route: the
  port is the verbatim C magnitude conversion with exactly the four arms, each covered by
  a vector (verified by the I-5 read of the delivered branch structure); (2) shift counts
  between 1 and 31 beyond the committed normal/edge cases — route: single straight-line
  shift path with the two edge arms covered (the I-5 read); (3) harness-only bugs (a
  harness asserting less than stated) — route: the fresh-context validation dispatch on
  this plan and the post-implementation verify PASS against the spec's SCs; (4) a
  regression of the router's non-fatal dispatch from the `stopped`-check insertion —
  route: `router_test.gd` rides the I-1 guard and the I-5 full suite.

## 8. Status boundary

The plan body carries no STATUS fields, completion markers, or progress indicators —
implementation state lives in the pipeline, and the issue's validation record owns
measured loop history.
