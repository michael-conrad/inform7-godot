# Plan — inform7-godot#25: M1 Gestalt/memsize/debugtrap (do_gestalt selector table + change_memsize)

## Goal

Deliver the M1 gestalt/memsize/debugtrap family per the #25 spec: `vm/GestaltOps.gd` — a `RefCounted` family class exposing `gestalt` (the complete 14-selector `do_gestalt` port from `gestalt.c`/`gestalt.h`), `getmemsize`/`setmemsize`/`change_memsize` (the `vm.c` 219–253 resize semantics with the heap-active refusal), and `debugtrap` (the reference fatal) — wired into the composition root's family registry for opcodes 0x100–0x103. One authored harness file (`test/m1/gestalt_ops_test.gd`, PR-validation tier) carries the three SCs' behavioral assertions; SC-1's structural criterion verifies through the file read plus the harness's method-existence section.

## Execution surface

- Repository: the plugin submodule (`dev/addons/glulxe_gd/`), on a feature branch created per the branch card (`feature/25-m1-gestalt`) from the verified trunk tip.
- Environment: the parent workspace's Godot rig — every harness run goes through `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/gestalt_ops_test.gd` from the parent root; reference ground `.tools/ref-terp/src/glulxe/` (gestalt.c, gestalt.h, vm.c 219–253, heap.c 68–76, exec.c 596/625–629, operand.c 205–214, main.c 121–140). Reference sources are read-only ground; they are never edited.
- Impact enumeration — the non-code surfaces the change reaches: the `vm/GlulxeVM.gd` family-registry edit makes the file a changed in-tree source, and it is a named basis of the submodule's evergreen consumer wiki (`inform7-godot.wiki.git`, checkout at the parent workspace's gitignored `.tools/wikis/inform7-godot.wiki/` — a derived view of `reference/upstream/opcodes.h`, `vm/GlulxeVM.gd`, `docs/roadmap/`). The wiki's GlulxeVM/opcode-row view refreshes when this branch's work lands on trunk (post-merge cleanup per the branch-freshness duty; direct publish per the wiki-operations card — no feature branch, no PR in the wiki) and is never edited as a second source of truth. The issue store's artifacts for this cycle (the plan, the validation record, the work's spec on the `issues-data` branch) are the other non-code surfaces, governed by the issues card, not by code items.
- Boundary exclusions (each with its ground): `op_jumpabs` (0x104) — not in the family; delivered by inform7-godot#20. The Glk `op_glk` selector dispatch — inform7-godot#28 (Integration). `op_verify`'s `perform_verify` — the Quit/verify/restart sub-spec. M1 sets no `max_undo_level`, no `FLOAT_SUPPORT`, no `DOUBLE_SUPPORT` — M3/M7 deferrals, the overrides are the spec R-2 answers. No `GlulxMemory.gd` or `OperandTable.gd` edits — the operand-table rows 0x100–0x103 already carry the verbatim `LLS`/`L`/`S`/`LS` forms (verified against operand.c 205–214 on 2027-01-01: op_gestalt LLS, op_debugtrap L, op_getmemsize S, op_setmemsize LS).

## Items

### Item 1 — Family scaffold + composition wiring (SC-1)

- **Deliverable:** `vm/GestaltOps.gd` — `RefCounted` family class in the delivered-families composition shape: `signal fatal(message)`, an injected `state: MachineState` and an injected `heap_ops: HeapOps` reference (the constructor pair the family's two heap seams require — R-2's MAllocHeap selector value and R-3's heap-active flag), and the five spec-named methods (`gestalt`, `debugtrap`, `getmemsize`, `setmemsize`, `change_memsize`) as pending-body stubs each emitting the family fatal with a pending-#25 message (the HeapOps scaffold precedent: bodies land with their items). `vm/GlulxeVM.gd`: preload, the `gestalt_ops: GestaltOps` member, construction after `heap_ops` in `_init`, the fatal signal connected to the shared `_on_store_fatal` surface. No opcode rows registered in this item.
- **RED:** the authored harness's SC-1 section (assert `vm/GestaltOps.gd` exists, preloads, extends `RefCounted`, carries the fatal signal, and `has_method`-sweeps exactly the five spec-named methods plus the injected `state`/`heap_ops` references). It fails against the current tree: the preload path itself does not exist.
- **GREEN:** the scaffold and wiring as stated; replacing nothing delivered.
- **Tier marks:** authored test `test/m1/gestalt_ops_test.gd` — `pr-validation` tier, per-spec tag `pr-validation-ig25` (code-specific change test; runs at PR-check time only, on demand via the parent rig; later items' sections join the tag).
- **Instrument:** the authored harness's SC-1 section (the executable form of the spec's read-the-file instrument) plus the file read itself (class declaration + the 5-method set).
- **Guard:** the composition-root edit is wiring-only — the delivered families' construction order and opcode rows are untouched, asserted by re-running `router_test.gd` (the changed `GlulxeVM` surface's existing suite, tag `pr-validation-ig18`) alongside the new harness at PR-check time, and by the harness's delivered-families guards (0x10 add / 0x110 random parity, the HeapOps test precedent).

### Item 2 — The 14-selector gestalt table + the 0x100 row (SC-2)

- **Deliverable:** `GestaltOps.gestalt(selector, val2)` — the complete `do_gestalt` port: the verbatim guard-driven answers (GlulxVersion → 0x00030103; TerpVersion → 0x00000601; ResizeMem → 1 (FIXED_MEMSIZE unset); Undo → 0 in M1 (max_undo_level 0); IOSystem → val2 0/1/2 → 1, else 0; Unicode → 1; MemCopy → 1; MAlloc → 1 (FIXED_MEMSIZE unset); MAllocHeap → `heap_ops.heap_get_start()`; Acceleration → 1), the four documented M1 overrides (AccelFunc → 0 — no native functions registered, #21's transparent accel; Float → 0; ExtUndo → 0; Double → 0), and default → 0. `vm/GlulxeVM.gd`: `register(0x100, _op_gestalt)` with the wrapper delegating the two loads (`loads[0]`, `loads[1]`) to the method — the router applies the Store operand.
- **RED:** the authored harness's SC-2 section sweeps every selector through the decoded 0x100 route and directly against the method; against the current state each query hits the scaffold fatal (and the 0x100 row is unregistered, the router's unimplemented-opcode fatal) — the sweep cannot pass.
- **GREEN:** the method body, the 0x100 row, and the wrapper. The stub bodies of the four memsize/debugtrap methods stay untouched.
- **Tier marks:** `pr-validation-ig25` (the SC-2 sections join item 1's tag).
- **Instrument:** the authored sweep: all 14 selectors asserted against R-2's enumerated values; IOSystem val2 = 3 → 0; an out-of-table selector → 0; MAllocHeap asserted against a real allocation (a `heap_ops.malloc` sets `heap_start != 0`, then gestalt(8) equals `heap_get_start()`).
- **Guard:** delivered families and rows unaffected — the harness's delivered-families guards still pass; the four not-yet-delivered methods remain scaffold-fatal, asserted by item 3's own RED; `router_test.gd` re-run at PR-check time (the `GlulxeVM` surface's suite).

### Item 3 — memsize/resize/debugtrap bodies + the 0x101/0x102/0x103 rows (SC-3)

- **Deliverable:** `GestaltOps.getmemsize()` → `state.endmem`. `GestaltOps.setmemsize(newlen)` → the `change_memsize(newlen)` value. `GestaltOps.change_memsize(newlen)`: the unchanged-size fast return (0); the heap-active refusal — `heap_ops.heap_get_start() != 0` → the verbatim fatal "Cannot resize Glulx memory space while heap is active." (the refusal emits the fatal and returns 1, the family-fatal precedent `_resize_memory` follows); then the resize body by delegating to `heap_ops._resize_memory(newlen)` — the #23-validated verbatim port of the origendmem refusal / 256-boundary refusal / realloc-failure-1 / zero-fill-growth / `endmem = newlen` lines (vm.c 219–253's shared body; no duplicated copy). `GestaltOps.debugtrap(val)` → the family fatal carrying the value — the "user debugtrap encountered." message with the parenthesized value per main.c's `fatal_error_handler` value format (the heap family's addr-parenthetical precedent). `vm/GlulxeVM.gd`: `register(0x101, _op_debugtrap)` (the L row — side-effect wrapper), `register(0x102, _op_getmemsize)` and `register(0x103, _op_setmemsize)` (value rows — the wrapper returns, the router applies the Store).
- **RED:** the authored harness's SC-3 section: `getmemsize` does not return `endmem`; a valid 256-aligned grow does not move `endmem` or zero-fill the growth; a resize while the heap is active raises no heap-active refusal (the methods are item 1's pending stubs at this state — the scaffold fatal surfaces instead of the verbatim refusal); the origendmem and non-256-boundary refusals are absent; `debugtrap` raises no value-carrying fatal (the stub's pending message, not the reference's). Every verbatim-message and value assertion fails against the scaffold state.
- **GREEN:** the three memsize bodies, the debugtrap body, and the three rows/wrappers.
- **Tier marks:** `pr-validation-ig25` (the SC-3 sections join the tag).
- **Instrument:** the authored section: `getmemsize` == current `endmem`; a valid aligned grow zero-fills the grown range, moves `endmem`, and returns 0; a heap-active resize (after a real `heap_ops.malloc`) surfaces the heap-active fatal through the decoded 0x103 route with `endmem` unchanged; a below-`origendmem` resize and a non-256-boundary resize surface the reference's verbatim fatal messages; `debugtrap` surfaces its fatal carrying the operand value.
- **Guard:** `HeapOps.gd` is consumed, never edited — the heap surface's behavior this family's contract rides is guarded by the ig25 sweep's own behavioral assertions over the same route and by `heap_ops_test.gd` (tag `pr-validation-ig23`) at its own gate; the delivered families and rows in `GlulxeVM._init` are guarded by the harness's delivered-families guards, and the composition edit by `router_test.gd` re-run at PR-check time.

## Dependency order

1 → 2 → 3, strictly. Item 1 creates the family class, its constructor shape (the injected `state`/`heap_ops` pair), and the composition wiring — item 2's RED (the selector sweep against the method and the decoded route) and item 3's RED (the memsize/resize sweep, needing the `heap_ops` reference for the heap-active assertion) both run against item 1's scaffold. Item 2 changes only the `gestalt` body and the 0x100 row; item 3 changes the four remaining bodies and their rows — no item's RED or GREEN reaches work a later item owns.

## Deferrals

No deferred decisions. The decisions the implementation needs are all resolved and sourced: the heap access path is the injected `HeapOps` reference (the composition precedent: `ControlFlowOps` receives `calls`, `CallOps` receives `control` — injected sibling references, no GlulxeVM back-reference), because R-2's MAllocHeap value and R-3's heap-active flag both live on the heap family's host-side state and the spec's round-5 resolution anchors both seams to `heap_get_start()`; `change_memsize` composes its verbatim semantics as the heap-active guard plus the existing `#23`-validated resize body — reuse over duplication, the spec's delegation ground ("the reachability is the same dependency #25 already carries for the MAllocHeap selector"); the debugtrap message's value parenthetical follows the reference's `fatal_error_handler` value format; AccelFunc's 0 answer is grounded by the spec's round-7 amendment (#21's no-entry registration). Spec design decisions R-1–R-3 are the governing source for every behavior; none is reopened here.

## Traceability

| Item | SC(s) |
|------|-------|
| Item 1 | SC-1 |
| Item 2 | SC-2 |
| Item 3 | SC-3 |

Every SC is covered by exactly one item; every item traces to exactly one SC. No orphans in either direction.

## Verification summary

- Authored test: `test/m1/gestalt_ops_test.gd`, tier `pr-validation`, per-spec tag `pr-validation-ig25` — runs at PR-check time only, on demand via the parent rig (`scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/gestalt_ops_test.gd`, exit 1 on any failed assertion). Its sections carry SC-1 (method set), SC-2 (the selector sweep), SC-3 (the memsize/resize/refusal/debugtrap sweep) and never become a default-suite member.
- Cycle-time instruments: the per-item fact checks (SC-1's read-the-file check at item 1; the reference-ground cross-checks against gestalt.c/gestalt.h/vm.c/heap.c/exec.c during items 2–3's GREEN) and the harness RED runs itself.
- PR-check-time runs: `pr-validation-ig25` plus `router_test.gd` (`pr-validation-ig18` — the changed `GlulxeVM` surface's existing suite).
- Unobserved failure modes, closed: (1) the realloc-failure route (return 1) — the engine's `PackedByteArray.resize` does not refuse allocations at the byte counts the harness reaches; the route is covered by the `heap_ops_test` fake-collaborator precedent (documented in the #23 delivery) and by reviewer judgment at the validation dispatch, not by a gigabyte allocation; (2) a wrongly nonzero AccelFunc for accelerated functions — impossible to observe in M1 because no native function is registered, so the flat-0 answer is the observable contract (spec round-7 amendment) and the M3/M7 deferral markers carry the future guard; (3) the parameterized `max_undo_level` guard — M1 is flat 0; the undo sub-spec (M3) owns the parameterized surface.
