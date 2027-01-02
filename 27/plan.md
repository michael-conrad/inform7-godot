# Implementation Plan — inform7-godot#27 (M1 quit/verify/restart)

## 1. Goal

Deliver inform7-godot#27: the M1 Quit/verify/restart family — `vm/ControlOps.gd`
(`RefCounted`) with the three opcode methods per R-1 (`quit`, `verify`,
`restart`), the `GlulxeVM` composition wiring that lands the 0x120/0x121/0x122
rows, and the two reference C routes the family delegates to — `perform_verify`
(serial.c 1355–1399, the 0/1 verification result) and `vm_restart` (vm.c
156–210, the shared reset: heap clear, resize to `origendmem`, gamefile image
reload, register reset, iosys/stringtable reset, startfunc re-entry, no RNG
call) — plus the family's vector harness `test/m1/control_ops_test.gd` proving
the SC-1/SC-2 surfaces of `.issues/27/spec.md`. Answers the umbrella
`inform7-godot#17` dependency-order item 10.

## 2. Execution surface

- Repo: the `inform7-godot` submodule (session path `dev/addons/glulxe_gd`);
  branch `feature/27-m1-quit-verify-restart` off the submodule trunk tip,
  created per the `git-workflow-branch` card.
- Files touched: `vm/ControlOps.gd` (new), `vm/GlulxeVM.gd` (wiring + the two
  routes + the load-story commit additions), `test/m1/control_ops_test.gd` (new).
- Environment: the parent rig
  `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/control_ops_test.gd`
  (the vendored engine binary through the parent wrapper — the sanctioned
  build/test surface); reference sources read-only at
  `.tools/ref-terp/src/glulxe/` (exec.c, serial.c, vm.c, main.c, funcs.c) —
  never edited to make an assertion pass.
- Boundary exclusions (each with its ground):
  - serial.c save/restore/undo machinery stays M3 (spec §2) — only
    `perform_verify` lands.
  - No event-loop/integration wiring — #28 owns the banner → quit gate;
    no GlkShim, scene, or parent-project files change (spec §2's integration
    sub-spec dependency).
  - No op_protect delivery — `vm_restart` carries the reference's protect-range
    skip as its semantics (the range reads the state's protectstart/protectend,
    which stay 0 until op_protect's own spec lands).
  - No submodule pointer bump or parent-repo change rides this work (the
    parent's pointer capture happens in a parent-repo cycle).

## 3. Items

**Item 1 — SC-1 (the family class surface).**

- **Deliverable**: `vm/ControlOps.gd` — `RefCounted`; signals
  `fatal(message: String)` and `done_executing`; methods `quit()` (side
  effect: emits `done_executing` — the exec.c op_quit `done_executing = TRUE`
  analogue via the CallOps/ControlFlowOps normal-stop signal precedent),
  `verify() -> int` (delegates to the injected verify route),
  `restart()` (side effect: delegates to the injected restart route);
  constructor `_init(p_verify_route: Callable, p_restart_route: Callable)`
  (the injected-Callable seam — the #24 StringOps emission-seam precedent, no
  GlulxeVM back-reference). Plus the harness file `test/m1/control_ops_test.gd`
  created with the SC-1 structural group (method-surface enumeration on a
  constructed instance with fabricated routes; `RefCounted` shape).
- **RED**: the harness run fails — `vm/ControlOps.gd` does not exist (the
  preload aborts the SceneTree script) and there is no family instance to
  enumerate.
- **GREEN**: the file + the structural group pass.
- **Tier marks**: the harness file is authored `pr-validation`, per-spec tag
  `pr-validation-ig27` (code-specific change test for this unit; runs at
  PR-check time only; the items' instrument runs execute it this cycle).
- **Instrument**: `scripts/godot.sh --headless --script
  res://addons/glulxe_gd/test/m1/control_ops_test.gd` — exit 0, zero failing
  checks.
- **Guard**: the item creates a file and touches no existing surface — no
  existing behavior is at risk (stated as its own guard content).

**Item 2 — SC-2 (the behavioral surface).**

- **Deliverable**: `vm/GlulxeVM.gd` — (a) `load_story` commit block
  additionally retains the story bytes (`gamefile: PackedByteArray` member,
  byte-duplicated — the gamefile/gamefile_len stream parity both routes read)
  and commits `state.origendmem = l_endmem` (setup_vm parity: memory starts at
  original size); (b) the two root routes as the single homes of their C
  bodies: `perform_verify() -> int` (serial.c verbatim: the length guards, the
  header read — the extstart-vs-len check, the checksum capture and the masked
  32-bit accumulation, the remaining words, sum-vs-checksum → 0/1) and
  `vm_restart()` (vm.c verbatim: `heap_ops.heap_clear()`; the resize to
  `origendmem` through the shared public change_memsize route with the
  resize-fidelity fatal `Memory could not be reset to its original size.`
  guarded to the no-family-fatal case; the gamefile-image reload —
  0..endgamefile with the protect-range skip, zero fill endgamefile..origendmem;
  the register reset stackptr/frameptr/pc/prevpc/valstackbase/localsbase = 0;
  `string_ops.setiosys(0, 0)` + `string_ops.setstringtbl(decodingtbl)` —
  stream_set_iosys(0,0)/stream_set_table(origstringtable) parity; then
  `calls.enter_function(startfunc, 0, [])`; NO RNG call anywhere); (c) family
  construction after the `control` wiring (order: needs string_ops,
  gestalt_ops, calls) with the two `Callable(self, …)` routes injected,
  `fatal` → `_on_store_fatal`, `done_executing` → `_on_control_done`;
  (d) the three rows `register(0x120, _op_quit)`,
  `register(0x121, _op_verify)`, `register(0x122, _op_restart)` with the
  `_op_<op>` wrappers (the `_op_gestalt` value-row precedent — verify's single
  Store operand is router-applied). Plus the harness SC-2 behavioral groups:
  (i) quit — the decoded route (pc on a `0x120` byte) and the direct method
  surface, asserting the loop end (the composition root's normal-stop state);
  (ii) verify — a fabricated valid story (header + body, valid checksum)
  `load_story`-ed, the decoded 0x121 drive applying its Store operand into a
  memory slot → stored 0; a corrupt image fabricated on the VM (the
  checksum-mismatch leg; and a malformed leg — a non-256-byte-multiple length)
  → stored 1; (iii) restart — a deterministic seeded RNG (`rng.set_seed`,
  non-default table), mutated RAM bytes, memory extended through the delivered
  resize route, dirty registers, and the fixture's stack-plane fabrication
  (`state.stack.resize(state.stacksize)` — the sibling-suite practice, e.g.
  `call_ops_test.gd; the real setup path's allocation is #28's, the deferral
  below) → restart → `pc` equals the entry address `enter_function`
  computes for the fabricated start function (the address just past the type
  byte and the locals-format list — funcs.c line 120, never `startfunc`
  itself), the frame registers equal to `enter_function`'s computed
  post-conditions for the fabricated start function, `endmem == origendmem`
  with the image restored
  (file bytes 0..endgamefile, zero tail), RNG detstate unchanged
  (get_detstate captured before and asserted after).
- **RED**: the harness behavioral groups fail against post-item-1 state — the
  0x120/0x121/0x122 rows are unregistered (the router's "Illegal or
  unimplemented opcode" fatal on the decoded drives), the family is
  unconstructed, the routes/gamefile/origendmem substrate is absent, and the
  restart group's stack-plane fixture is unprepared.
- **GREEN**: the wiring + the behavioral groups pass.
- **Tier marks**: the same authored harness file (`pr-validation` /
  `pr-validation-ig27`); no other tests are authored.
- **Instrument**: the harness run above — exit 0, zero failing checks — plus
  the suite-wide guard run (below).
- **Guard**: sibling families still dispatch — the M0/M1 harness set
  (`test/m0/*.gd`, `test/m1/*_test.gd` as delivered) runs green after item 2
  (the wiring touches the composition root; the new rows must not disturb
  existing dispatch). The `load_story` commit-block addition is the one change
  riding an existing M0 guard surface (the M0 load harnesses' assertions).

## 4. Dependency order

Item 1 → item 2. Item 1 is item 2's RED precondition: the class must exist
for the composition wiring to construct it, and the harness file item 2
extends is item 1's artifact. No cycles; item 2's RED is written against the
post-item-1 state (rows unregistered, routes absent).

## 5. Deferrals

- Loop/banner integration and the story-run entry path — #28 (the integration
  sub-spec; this plan's quit flag is the C `done_executing` analogue, #28
  lands the loop wiring).
- op_protect's own delivery (its state surface is outside spec §2) — its spec
  when filed.
- save/restore/undo (serial.c's remaining body) — M3.
- The real setup path's stack-plane allocation (setup_vm's
  `glulx_malloc(stacksize)` parity) — #28, the story-run entry path owner;
  item 2's harness fixture fabricates the plane per the sibling-suite practice.
- No decision is deferred to developer direction.

## 6. Traceability

| Item | SC |
|------|-----|
| 1 | SC-1 |
| 2 | SC-2 |

Every SC is covered by exactly one item; every item traces to exactly one SC.

## 7. Verification summary

- Authored tests: `test/m1/control_ops_test.gd`, tier `pr-validation`, tag
  `pr-validation-ig27` — the tier's placement is PR-check time; this cycle
  runs it as the items' RED/GREEN instrument (execution evidence), and the
  cycle-time full-suite run is the guard: the existing M0/M1 harness set via
  the parent rig.
- Fact checks: SC-1's file-read assertions live in the harness's structural
  group.
- Recorded dispatch evidence: the plan-validation dispatch record lands in the
  record's validation artifact (the store's practice).
- Closed-set coverage of the failure modes the harness does not observe:
  (a) composition-wiring regressions in sibling families — the full-suite M0/M1
  run (the guard); (b) fixture-math defects in the harness's own fabricated
  images — reviewer judgment at the plan-validation dispatch and at the
  fresh-context verify; (c) resize-route interplay with heap-active state —
  out of #27's reach (restart clears the heap first; the route's refusal
  semantics are the #25-delivered, tested surface) — recorded preservation
  exclusion.

## 8. Status boundary

No status fields in this body; implementation state lives in the pipeline and
the record's validation artifact.

🤖 Co-authored with AI: Build/Plan Agent (glm-5.3-flash)
