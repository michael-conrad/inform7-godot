## 1. Intent and Executive Summary

**Problem Statement.** The M1 gestalt/memsize/debugtrap family — `op_gestalt`, `op_debugtrap`, `op_getmemsize`, `op_setmemsize` (4 opcodes, 0x100–0x103) — has no issue-store spec or `vm/GestaltOps.gd` class. `op_gestalt` is the feature-query surface stories use at startup to learn interpreter capabilities (version, resize, undo, unicode, malloc, acceleration), so its answers must be exact.

**Root Cause / Motivation.** glulxe's `do_gestalt` returns a fixed selector table (Glulx spec 3.1.3, terp 0.6.1, …); `getmemsize`/`setmemsize` call `endmem`/`change_memsize`. The developer directed a family class. The `gestalt.h` selector values and the `change_memsize` resize (with the `MAlloc`/`ResizeMem` dependency) are the exact semantics.

**Approach Chosen.** `vm/GestaltOps.gd` (`RefCounted`) with the four opcode methods. `gestalt` ports `do_gestalt`'s selector table (the `gestalt.h` selector constants and their returns); `getmemsize` returns `endmem`; `setmemsize` calls the `change_memsize` resize; `debugtrap` raises the reference's fatal.

**Alternatives Considered & Why Discarded.**

- Hard-code only the selectors a story is "likely" to use — discarded: a missing selector answer breaks a story silently; the table is small and must be complete.
- Defer `setmemsize` — discarded: it is M1 (the `ResizeMem`/`MAlloc` selectors report it), not M3.

**Key Design Decisions.**

1. The selector table is ported verbatim, not pruned. Tradeoff: a complete but small table over a partial one that breaks feature queries.
2. `setmemsize` goes through `change_memsize` (the vm.c resize with its memory-move), not a naive realloc. Tradeoff: verbatim resize semantics.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Gestalt/memsize/debugtrap family row (4 opcodes → `vm/GestaltOps.gd`), dependency order item (8).

## 2. Not Included

- `op_jumpabs` (0x104) — grouped with Jump/control (umbrella chart).
- The Glk `op_glk` selector dispatch — Integration sub-spec.
- `op_verify`'s `perform_verify` (serial.c) — Quit/verify/restart sub-spec.

## 3. Requirements

- **R-1 (SHALL):** `vm/GestaltOps.gd` SHALL be a `RefCounted` exposing `gestalt`, `debugtrap`, `getmemsize`, `setmemsize`. [developer "classes"]
- **R-2 (SHALL):** `gestalt` SHALL port `do_gestalt`'s selector table exactly — including `GlulxVersion` → `0x00030103`, `TerpVersion` → `0x00000601`, `ResizeMem`, `Undo`, `IOSystem` (`val2` 0/1/2 → 1), `Unicode` → 1, `MemCopy` → 1, `MAlloc`, `MAllocHeap` → `heap_get_start()`, `Acceleration` — with the `FIXED_MEMSIZE`/undo guards as configured. [gestalt.c do_gestalt]
- **R-3 (SHALL):** `getmemsize` SHALL return `endmem`; `setmemsize` SHALL call the reference `change_memsize` resize (memory-move semantics); `debugtrap` SHALL raise "user debugtrap encountered." [vm.c change_memsize; exec.c]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/GestaltOps.gd` is a `RefCounted` with the 4 named methods. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | `gestalt` returns the reference answers for the full selector set. | behavioral | A harness (parent `scripts/godot.sh`) calls `gestalt` for each selector and asserts the return matches `do_gestalt` (e.g. `GlulxVersion` → `0x00030103`, `MAllocHeap` → `heap_get_start()`). |
| SC-3 | `getmemsize`/`setmemsize` return `endmem` and resize via `change_memsize`; `debugtrap` raises its fatal. | behavioral | The harness asserts `getmemsize` == current `endmem`, `setmemsize` grows/shrinks memory with the reference's move semantics, and `debugtrap` raises the fatal. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-4/R-5, Gestalt row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, `GlulxMemory` | the `endmem`/memory this family reads/resizes | pending — spec filed, validation in flight |
| Heap sub-spec — `heap_get_start()` | the `MAllocHeap` selector's value (R-2) | pending — filed (#23) |
| `gestalt.c`, `gestalt.h`, `vm.c` change_memsize (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Gestalt row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| do_gestalt selector table | code | `.tools/ref-terp/src/glulxe/gestalt.c`, `gestalt.h` | read 2026-12-30 |
| change_memsize | code | `.tools/ref-terp/src/glulxe/vm.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing method.
- **SC-2** — acting costs one selector sweep; skipping it accepts a wrong feature answer that breaks a story's startup branch.
- **SC-3** — acting costs one resize/memsize/fatal test; skipping it accepts a resize that corrupts memory or a silent debugtrap.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `gestalt(IOSystem, val2)` | `0`/`1`/`2` → 1, else 0. |
| `gestalt(MAllocHeap)` | Returns `heap_get_start()` (the heap's base in VM memory). |
| `gestalt(Undo)` | 1 when undo is enabled, 0 otherwise — matches the configured `max_undo_level`. |
| `setmemsize` shrink below a protected/heap region | `change_memsize`'s reference refusal semantics. |

## 10. Completion gate

Every success criterion SC-1 through SC-3 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
