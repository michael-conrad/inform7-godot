# Plan — M1 jump/control: 14 opcodes, signed/unsigned split, branch/return mechanic

## 1. Goal

Deliver inform7-godot#20: `vm/ControlFlowOps.gd` — a `RefCounted` family class with one method per jump/control opcode (`op_jump` 0x20, `op_jz`/`op_jnz`/`op_jeq`/`op_jne`/`op_jlt`/`op_jge`/`op_jgt`/`op_jle`/`op_jltu`/`op_jgeu`/`op_jgtu`/`op_jleu` 0x22–0x2D, `op_jumpabs` 0x104; 14 total), each computing its condition and applying the shared `PerformJump` effect in place (branch `pc = pc + offset - 2`, or the 0/1 function-return convention); the minimal 0/1 return delegation surface `vm/CallOps.gd` — the funcs.c port's charted class home — carrying `leave_function()` and `pop_callstub()` ported verbatim for the non-string arms; the `GlulxeVM` composition wiring and 14-row family registration; and the family's golden-vector harness `test/m1/control_flow_test.gd` proving the SC-1…SC-5 surfaces of `.issues/20/spec.md`.

## 2. Execution surface

- **Repository**: the inform7-godot submodule checkout (`dev/addons/glulxe_gd`); all commits inside that repo on the feature branch `feature/20-m1-jump-control` (created after trunk freshness; one branch for the single-issue scope). Build/run/test commands execute from the workspace-root parent repo (`scripts/godot.sh` — the parent's sanctioned engine wrapper; the parent's harness is the exclusive toolchain).
- **Test runner shape** (precedent: `test/m1/arithmetic_test.gd`): `extends SceneTree`, `check(label, got, want, ok)` accumulator, `quit(0)` / `quit(1)`; invocation from the workspace root: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/control_flow_test.gd`.
- **Environment facts the items depend on**: vendored engine home `.godotengine/` and isolated `.godot-home/` are provisioned (`provision-godot.sh` if missing); reference sources live at `.tools/ref-terp/src/glulxe/` (exec.c, funcs.c, opcodes.h); `reference/upstream/opcodes.h` is the tracked opcode-number citation.
- **Design statement (brief)**: GDScript is a cardless language — the DI mandate is satisfied by manual constructor injection from the composition root (`GlulxeVM` constructs and wires `CallOps` and `ControlFlowOps`, mirroring the `StoreTarget`/`ArithmeticOps` precedent): `calls := CallOps.new(state, store)` (needs the mutable state record + the single `store_operand` surface for the default arm); `control := ControlFlowOps.new(state, state.mem, calls)` (mem for the canonical `mask32` home, umbrella R-7). `ControlFlowOps` exposes a `done_executing` signal; `GlulxeVM` connects it to a normal stop (`stopped = true`, no fatal message — the C `done_executing` exit analogue; the run/exit-value refinement stays the integration sub-spec's deferral). `MachineState` stays a pure data record; its `call_stubs: Array` field is untouched (the call/frame sub-spec's recorded contract).
- **Boundary exclusions (with grounds)**:
  - No call-frame machinery (`enter_function`, `push_callstub`, frame layout beyond what `pop_callstub`'s restore reads) — the call/frame sub-spec's pending work; only the two funcs.c helpers R-4 names are in scope.
  - No string-stream restart arms (desttype `0x10`/`0x12`/`0x13`/`0x14` raise fatal naming the pending string family) — Not-Included, unreachable from any ported construct.
  - No float jumps (M7), no arithmetic-family work, no `MachineState`/`StoreTarget`/`OperandTable` content changes (composition-context files are read/used, never edited).
  - No `op_call`-class opcodes registered; unregistered jump rows never occur (14 rows registered across the items close the family set).
  - No parent-repo file edits; the submodule pointer bump rides the parent's next real change.

## 3. Items — one item per success criterion

**Item 1 — SC-3 + SC-5 (branch/return mechanic + the CallOps delegation surface).**

- **Deliverable**: `vm/CallOps.gd` (`RefCounted`; `fatal` signal; `_init(p_state: MachineState, p_store: StoreTarget)`; `leave_function()` = `state.stackptr = state.frameptr`; `pop_callstub(returnvalue: int)` ported verbatim for the non-string arms: underflow guard `stackptr < 16` → fatal `Stack underflow in callstub.`; 16-byte stub pop with stack-plane reads `desttype`@+0, `destaddr`@+4, `newpc`@+8, `newframeptr`@+12; `pc = newpc`, `frameptr = newframeptr`; `valstackbase = frameptr + Stk4(frameptr)`, `localsbase = frameptr + Stk4(frameptr+4)`; `0x11` → fatal `String-terminator call stub at end of function call.`; desttypes `0x10`/`0x12`/`0x13`/`0x14` → one fatal naming the pending string family; default → `store.store_operand(desttype, destaddr, returnvalue)`) + `vm/ControlFlowOps.gd` (RefCounted; `fatal`-free, `done_executing` signal; `_init(p_state: MachineState, p_mem: GlulxMemory, p_calls: CallOps)`; `mask32`/`_signed32` helpers delegated to the injected `mem` — umbrella R-7; `_perform_jump(offset: int)` — signed offset: if `offset == 0 or offset == 1`: `calls.leave_function()`, then if `state.stackptr == 0` emit `done_executing`, else `calls.pop_callstub(offset)`; else `state.pc = state.pc + offset - 2`; `jump(offset)` = `_perform_jump(offset)`; `jumpabs(addr)` = `state.pc = addr` exactly) + `GlulxeVM` wiring (construct `calls`/`control` in `_init`, connect `calls.fatal` → `_on_store_fatal` and `control.done_executing` → a normal-stop forwarder setting `stopped` without a fatal; register rows 0x20 and 0x104 with `_op_jump`/`_op_jumpabs` wrappers unpacking the Load values onto the family methods) + `test/m1/control_flow_test.gd` created with the SC-3 and SC-5 vector groups (fabricating stub + frame words directly on the `MachineState.stack` plane per the spec's stated fabrication route) and one router-path assertion dispatching opcode 0x20 through `GlulxeVM._execute_instruction`.
- **RED**: the harness run fails — `vm/ControlFlowOps.gd` and `vm/CallOps.gd` do not exist (preload/construct error; no vectors execute).
- **GREEN**: deliver the surfaces above — minimal, no speculative additions.
- **Tier marks**: `test/m1/control_flow_test.gd` — `pr-validation`, per-spec tag `pr-validation-ig20` (code-specific change test; on-demand via the parent rig, never a default run); the router-path assertion is part of the same file's SC-3 group (the wiring deliverable is exercised through one crossed module boundary; the SC-5 group stays class-level).
- **Instrument**: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/control_flow_test.gd` from the workspace root — exit 0, zero FAIL lines; plus the affected-area regression re-run (the four existing `test/m1/*` harnesses — router, operand table, store target, arithmetic — exit 0).
- **Guard**: the existing suite's behavior (operand parsing, store modes, arithmetic, router default-fatal parity) — guarded by re-running the four existing m1 harnesses after the change (the composition edits must not alter registered-row behavior or fatal parity for unregistered opcodes); unchanged surfaces `MachineState`/`StoreTarget`/`OperandTable` verified untouched via `git status`/diff bounds at commit.

**Item 2 — SC-2 (the signed/unsigned comparison split).**

- **Deliverable**: the eight comparison methods (`jlt`/`jge`/`jgt`/`jle` comparing `_signed32` views of the masked operands; `jltu`/`jgeu`/`jgtu`/`jleu` comparing the masked values directly — the C `vals*`/`val*` split), each taken branch applying `_perform_jump(offset)` in place; `GlulxeVM` rows 0x26–0x2D registered with wrappers unpacking three Load values onto the named methods; the SC-2 vector group appended to `control_flow_test.gd` exactly per the spec's stated taken/not-taken pairs (including the `0x80000000`/`1` sign-boundary pair in both directions for both families).
- **RED**: the appended SC-2 vector group fails — the eight comparison methods do not exist (rows unregistered; direct harness calls error), while the item-1 groups stay green (daisy-chain precondition = item 1's commit).
- **GREEN**: the eight methods + registrations + vector group.
- **Tier marks**: SC-2 group appended to the same `pr-validation-ig20` file.
- **Instrument**: the parent-rig harness run (exit 0, zero FAIL lines) + the affected-area regression re-run (four existing harnesses).
- **Guard**: item-1's SC-3/SC-5 groups and the four existing harnesses stay green after the registration growth; no registered-row behavior outside 0x26–0x2D changes.

**Item 3 — SC-4 (equality/zero + unconditional/absolute jumps) and SC-1 (structural class shape).**

- **Deliverable**: `jz`/`jnz` (`mask32(cond) == 0` / `!= 0`) and `jeq`/`jne` (`mask32(a) == mask32(b)` / `!=`) methods applying `_perform_jump(offset)` when taken; `GlulxeVM` rows 0x22–0x25 registered with wrappers; the SC-4 vector group appended; the SC-1 structural group appended: harness-side method-surface enumeration asserting the 14 names (`jump`, `jumpabs`, `jz`, `jnz`, `jeq`, `jne`, `jlt`, `jge`, `jgt`, `jle`, `jltu`, `jgeu`, `jgtu`, `jleu`) present on a constructed `ControlFlowOps` instance (RefCounted shape), plus the agent's file fact check that the class declaration reads `class_name ControlFlowOps` / `extends RefCounted` and each method routes through `_perform_jump` (mutate-in-place, no boolean-return contract).
- **RED**: the SC-4 vector group fails (the four equality/zero methods do not exist) and the SC-1 14-name assertion fails (item 2's state carries 10 of 14 methods).
- **GREEN**: the four methods + registrations + both added groups.
- **Tier marks**: SC-4 and SC-1 groups appended to the same `pr-validation-ig20` file.
- **Instrument**: the parent-rig harness run (exit 0, zero FAIL lines) + the file fact check + the affected-area regression re-run (four existing harnesses).
- **Guard**: items 1–2's groups and the four existing harnesses stay green; the full 14-row registration set (0x20, 0x22–0x2D, 0x104) lands complete in this item — no jump-class opcode remains unregistered (C switch-default parity applies only outside the family).

## 4. Dependency order

Item 1 → Item 2 → Item 3. Item 1 delivers every surface the other items call — the `_perform_jump` mechanic, the CallOps delegation surface, the composition wiring, the harness file; no later item can run its RED without it. Item 2 completes the class's method surface to 10 of 14; Item 3 completes it to 14 — Item 3's SC-1 assertion (14-name surface) is deliberately last-item, so its RED genuinely fails against item 2's committed state, per the daisy-chain rule (item N's commit is item N+1's RED precondition). No cycles: no item's RED or GREEN reads a later item's deliverable.

## 5. Deferrals

- **String-restart arm behavior** (desttype `0x10`/`0x12`/`0x13`/`0x14`): fatal naming the pending string family; exact message text is implementation-derived (the reference calls `stream_string`/`stream_num` there and never fatals) — asserted by SC-5 as a fatal raised, not an exact string. Route: the string family sub-spec (umbrella item 7) replaces the arms with the real restarts.
- **Run/exit-value contract** for `done_executing`: the normal-stop surface (`stopped = true`, no fatal message) is the composition-root analogue; the C run-exit-value chain (`glulx_run` return, outermost-function semantics beyond what SC-3 asserts) is the integration sub-spec's (#18 plan deferral).
- **`MachineState.call_stubs: Array`** stays untouched: the field shape is the call/frame sub-spec's recorded contract (`MachineState` comment; M3 save format serializes stubs); this issue's stubs live on the stack plane per funcs.c — the reconciliation decision belongs to the call/frame sub-spec, not this plan.
- **`pop_callstub` relocation** when the full call/frame machinery lands: `vm/CallOps.gd` is the umbrella chart's funcs.c home; whether the call/frame sub-spec extends or restructures it is that sub-spec's decision.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| Item 1 | SC-3, SC-5, SC-4 (the `jump`/`jumpabs` carrier methods this item delivers; their SC-4 vectors assert in Item 3) |
| Item 2 | SC-2 |
| Item 3 | SC-4, SC-1 |

Every SC is covered by at least one item; every item traces to at least one SC (Item 1's SC-4 partial mapping is stated, not an orphan).

## 7. Verification summary

- **Authored tests**: one file, `test/m1/control_flow_test.gd` — `pr-validation` tier, tag `pr-validation-ig20`, vector groups per SC (SC-3+SC-5 in item 1; SC-2 in item 2; SC-4+SC-1 in item 3). Runs on demand through the parent rig (`scripts/godot.sh --headless --script …`), never a default run; at PR-check it runs as this ticket's pr-validation group at the suite-green gate's pr-validation surface. No test exists outside this file and the four pre-existing m1 harnesses.
- **Cycle-time runs** (per item): the family harness (current group set) + the four existing m1 harnesses as the affected-area regression; item 1 additionally runs the four first as the pre-change baseline (a failing baseline is a defect to report, never coded around).
- **Tiers run vs not run**: smoke + changed-area regression only; no `heavy-regression`, no full suite (release boundaries or explicit developer request only).
- **Unobserved failure modes, closed set**: (1) a jump-row operand-form mis-parse — unobservable by direct-method vectors — is caught by the item-1 router-path assertion (dispatches opcode 0x20 through the real router) and the existing `operand_table_test.gd` regression; (2) the string-restart arm's real semantics are unobservable until the string family lands — route: the string family sub-spec's own instrument when it replaces the arms (spec Not-Included records the divergence route); (3) composition-root wiring regressions beyond the 0x20 router assertion are caught by the existing `router_test.gd`/`store_target_test.gd` regressions; (4) codebase-conformance concerns outside the SCs (naming, comment parity with the reference) are reviewer judgment at the plan validation and verify dispatches, not instrumented.

## 8. Status boundary

No status fields, completion markers, or progress indicators appear in this plan; implementation state lives in the pipeline, and measured loop history lives in `.issues/20/audit/validation.yaml`.
