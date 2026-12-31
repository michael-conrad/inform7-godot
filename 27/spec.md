## 1. Intent and Executive Summary

**Problem Statement.** The M1 control/exit family — `op_quit`, `op_verify`, `op_restart` (3 opcodes, 0x120–0x122) — has no issue-store spec or `vm/ControlOps.gd` class. `op_quit` is the terminal opcode of the M1 exit gate ("banner → `op_quit`"); `op_verify` returns the story checksum; `op_restart` resets the VM.

**Root Cause / Motivation.** glulxe implements them as `done_executing = TRUE` (quit), `perform_verify()` (verify, from serial.c), and `vm_restart()` (restart, from vm.c); the developer directed a family class. The checksum computation and the VM reset are the exact semantics.

**Approach Chosen.** `vm/ControlOps.gd` (`RefCounted`) with the three opcode methods. `quit` is a side effect (sets the execution-done flag); `verify` returns `perform_verify()`'s checksum (Store operand); `restart` is a side effect (`vm_restart`).

**Alternatives Considered & Why Discarded.**

- Fold quit/verify/restart into the Jump family — discarded: they are not control flow; the umbrella chart separates them (its own `vm/ControlOps.gd`).
- Re-implement the checksum — discarded: `perform_verify` is the reference serial.c checksum; it is ported, not re-derived.

**Key Design Decisions.**

1. `op_restart` delegates to the `vm_restart` reset (memory/state re-initialization) — a shared VM concern, not a family-local re-init. Tradeoff: single reset path.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Quit/verify/restart family row (3 opcodes → `vm/ControlOps.gd`), dependency order item (10).

## 2. Not Included

- Save/restore/undo (`op_save` … `op_discardundo`) — M3.
- `op_restart`'s interaction with the RNG reset — that follows `GlulxRNG`'s existing `set_seed` path (inform7-godot#11), not a re-spec.

## 3. Requirements

- **R-1 (SHALL):** `vm/ControlOps.gd` SHALL be a `RefCounted` exposing `quit`, `verify`, `restart`. [developer "classes"]
- **R-2 (SHALL):** `quit` SHALL set the execution-done flag (terminate the event loop); `verify` SHALL return `perform_verify()`'s checksum; `restart` SHALL call the reference `vm_restart` reset. [exec.c op_quit/op_verify/op_restart]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/ControlOps.gd` is a `RefCounted` with the 3 named methods. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | `quit` terminates the loop; `verify` returns the reference checksum for a known story; `restart` resets the VM to the initial state. | behavioral | A harness (parent `scripts/godot.sh`) drives `quit` (loop ends), `verify` on a built story (assert the checksum matches `perform_verify`), and `restart` (assert `pc`/`stackptr`/memory reset to initial). |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-9, Quit/verify/restart row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, router | the done-flag/state this family mutates | pending — spec filed, validation in flight |
| Integration sub-spec (this spec set) | the `op_quit` terminal of the banner → quit gate (R-9) | pending — authored last |
| `exec.c` quit/verify/restart, `serial.c` perform_verify, `vm.c` vm_restart | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Quit/verify/restart row, R-9) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| quit/verify/restart dispatch | code | `.tools/ref-terp/src/glulxe/exec.c` | read 2026-12-30 |
| perform_verify | code | `.tools/ref-terp/src/glulxe/serial.c` | read 2026-12-30 |
| vm_restart | code | `.tools/ref-terp/src/glulxe/vm.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing method.
- **SC-2** — acting costs one control-flow harness; skipping it accepts a wrong checksum, a loop that fails to terminate, or a restart that does not reset — any of which breaks the M1 exit gate.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `verify` on a modified (corrupt) story | The checksum mismatch the reference reports (the check exists to detect tampering). |
| `restart` during a run | VM state (pc, stack, memory) resets to the post-`load_story` initial state; RNG re-seeds per its own path. |
| `quit` at the outermost frame | `done_executing = TRUE` — the event loop exits cleanly. |

## 10. Completion gate

Every success criterion SC-1 and SC-2 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
