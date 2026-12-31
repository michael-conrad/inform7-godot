## 1. Intent and Executive Summary

**Problem Statement.** The M1 control/exit family — `op_quit`, `op_verify`, `op_restart` (3 opcodes, 0x120–0x122) — has no issue-store spec or `vm/ControlOps.gd` class. `op_quit` is the terminal opcode of the M1 exit gate ("banner → `op_quit`"); `op_verify` stores 0 when the story's checksum verifies and 1 on mismatch/malformed file/read failure; `op_restart` resets the VM.

**Root Cause / Motivation.** glulxe implements them as `done_executing = TRUE` (quit), `perform_verify()` (verify, from serial.c), and `vm_restart()` (restart, from vm.c); the developer directed a family class. The checksum-verification semantics (0/1 result over serial.c's sum-vs-header comparison) and the VM reset are the exact semantics.

**Approach Chosen.** `vm/ControlOps.gd` (`RefCounted`) with the three opcode methods. `quit` is a side effect (sets the execution-done flag); `verify` returns `perform_verify()`'s 0/1 verification result (Store operand); `restart` is a side effect (`vm_restart`).

**Alternatives Considered & Why Discarded.**

- Fold quit/verify/restart into the Jump family — discarded: they are not control flow; the umbrella chart separates them (its own `vm/ControlOps.gd`).
- Re-implement the verification — discarded: `perform_verify`'s sum-vs-header comparison (with its 0/1 result) is the reference semantic; it is ported, not re-derived.

**Key Design Decisions.**

1. `op_restart` delegates to the `vm_restart` reset (memory/state re-initialization) — a shared VM concern, not a family-local re-init. Tradeoff: single reset path.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Quit/verify/restart family row (3 opcodes → `vm/ControlOps.gd`), dependency order item (10).

## 2. Not Included

- Save/restore/undo (`op_save` … `op_discardundo`) — M3.
- `op_restart`'s RNG interaction is excluded as change-free: the reference leaves RNG state untouched across restart — `vm_restart` (vm.c) clears the heap, resets memory and registers, and performs no RNG call. The interpreter's own seed call happens once at start-up (main.c:54, before `setup_vm`); the reference's runtime re-seed path is `op_setrandom` (exec.c:674), preserved in the port by the #18 wiring (`op_setrandom` → `GlulxRNG.set_seed`, inform7-godot#11/#18). The port keeps all three facts: restart introduces no `set_seed` call.

## 3. Requirements

- **R-1 (SHALL):** `vm/ControlOps.gd` SHALL be a `RefCounted` exposing `quit`, `verify`, `restart`. [developer "classes"]
- **R-2 (SHALL):** `quit` SHALL set the execution-done flag (terminate the event loop); `verify` SHALL port `perform_verify()` (serial.c) and return its result — 0 when the re-computed sum matches the header checksum (and the file length is a 256-byte multiple with the header readable), 1 on mismatch, malformed file, or read failure — NOT the checksum value itself; `restart` SHALL call the reference `vm_restart` reset (heap clear, memory reset to `origendmem`, gamefile reload, register reset) and SHALL NOT re-seed the RNG across restart (`vm_restart` performs no RNG call; the reference's re-seed paths are interpreter start-up, main.c:54, and `op_setrandom` dispatch, exec.c:674 — neither is a restart effect). [exec.c op_quit/op_verify/op_restart; serial.c perform_verify (lines 1355–1399); vm.c vm_restart; main.c glulx_setrandom placement]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/ControlOps.gd` is a `RefCounted` with the 3 named methods. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | `quit` terminates the loop; `verify` stores 0 for a built valid story and 1 for a corrupt/malformed story (never the checksum value); `restart` resets the VM to the initial state without re-seeding the RNG. | behavioral | A harness (parent `scripts/godot.sh`) drives `quit` (loop ends), `verify` on a built story (assert the stored value is 0) and on a corrupted story (assert 1), and `restart` (assert `pc`/`stackptr`/memory reset to initial and the RNG state unchanged). |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-9, Quit/verify/restart row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, router | the done-flag/state this family mutates | satisfied — validated PASS (round 4) |
| Integration sub-spec (this spec set) | the `op_quit` terminal of the banner → quit gate (R-9) | pending — filed (#28) |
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
| perform_verify | code | `.tools/ref-terp/src/glulxe/serial.c` (lines 1355–1399 — returns 0/1, never the checksum value) | read 2026-12-30 |
| vm_restart | code | `.tools/ref-terp/src/glulxe/vm.c` (no RNG call — the reset does not re-seed) | read 2026-12-30 |
| glulx_setrandom placement (start-up seed + op_setrandom runtime re-seed paths) | code | `.tools/ref-terp/src/glulxe/main.c` (line 54, before `setup_vm`), `exec.c` (line 674) | read 2026-12-31 — exactly two call sites; neither is a restart effect |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing method.
- **SC-2** — acting costs one control-flow harness; skipping it accepts a verify that stores the checksum (or any non-0/1 value) instead of the verification result, a loop that fails to terminate, an RNG re-seed the reference never performs, or a restart that does not reset — any of which breaks transcript parity with the reference.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `verify` on a modified (corrupt) story | Stored value `1` — the reference's mismatch/malformed-file/read-failure result (`perform_verify` returns 1, never the checksum). |
| `restart` during a run | VM state (pc, stack, memory) resets to the post-`load_story` initial state; RNG state is left untouched (`vm_restart` performs no RNG call — start-up seeding and `op_setrandom` are the reference's only re-seed paths, and neither is a restart effect). |
| `quit` at the outermost frame | `done_executing = TRUE` — the event loop exits cleanly. |

## 10. Completion gate

Every success criterion SC-1 and SC-2 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
