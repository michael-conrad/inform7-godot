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

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing method.
- **SC-2** — acting costs one control-flow harness; skipping it accepts a wrong checksum, a loop that fails to terminate, or a restart that does not reset — any of which breaks the M1 exit gate.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/ControlOps.gd` is a `RefCounted` with the 3 named methods. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | `quit` terminates the loop; `verify` returns the reference checksum for a known story; `restart` resets the VM to the initial state. | behavioral | A harness (parent `scripts/godot.sh`) drives `quit` (loop ends), `verify` on a built story (assert the checksum matches `perform_verify`), and `restart` (assert `pc`/`stackptr`/memory reset to initial). |

> Full spec and plan artifacts: https://github.com/michael-conrad/inform7-godot/tree/issues-data/27/
> Artifacts pointer (AI-facing, branch-relative): `27/` on the `issues-data` branch.
