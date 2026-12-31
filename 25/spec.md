## 1. Intent and Executive Summary

**Problem Statement.** The M1 gestalt/memsize/debugtrap family — `op_gestalt`, `op_debugtrap`, `op_getmemsize`, `op_setmemsize` (4 opcodes, 0x100–0x103) — has no issue-store spec or `vm/GestaltOps.gd` class. `op_gestalt` is the feature-query surface stories use at startup to learn interpreter capabilities (version, resize, undo, unicode, malloc, acceleration), so its answers must be exact.

**Root Cause / Motivation.** glulxe's `do_gestalt` returns a fixed selector table (Glulx spec 3.1.3, terp 0.6.1, …); `getmemsize`/`setmemsize` call `endmem`/`change_memsize`. The developer directed a family class. The `gestalt.h` selector values and the `change_memsize` resize (with the `MAlloc`/`ResizeMem` dependency) are the exact semantics.

**Approach Chosen.** `vm/GestaltOps.gd` (`RefCounted`) with the four opcode methods plus the `change_memsize` resize method. `gestalt` returns M1's answers for the `gestalt.h` selector table; `getmemsize` returns `endmem`; `setmemsize` calls `change_memsize`; `change_memsize` ports the `vm.c` resize; `debugtrap` raises the reference's fatal.

**Alternatives Considered & Why Discarded.**

- Hard-code only the selectors a story is "likely" to use — discarded: a missing selector answer breaks a story silently; the table is small and must be complete.
- Defer `setmemsize` — discarded: it is M1 (the `ResizeMem`/`MAlloc` selectors report it), not M3.

**Key Design Decisions.**

1. The selector table ports all 14 selectors (not pruned): the guard-driven selectors port `do_gestalt`'s switch verbatim, while the four deferred features (`AccelFunc`/`Float`/`ExtUndo`/`Double`) are overridden to 0. Tradeoff: a complete table over a partial one that breaks feature queries.
2. `setmemsize` goes through `change_memsize` (the vm.c resize with its memory-move), not a naive realloc. Tradeoff: verbatim resize semantics.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Gestalt/memsize/debugtrap family row (4 opcodes → `vm/GestaltOps.gd`), dependency order item (8).

## 2. Not Included

- `op_jumpabs` (0x104) — grouped with Jump/control (umbrella chart).
- The Glk `op_glk` selector dispatch — Integration sub-spec.
- `op_verify`'s `perform_verify` (serial.c) — Quit/verify/restart sub-spec.

## 3. Requirements

- **R-1 (SHALL):** `vm/GestaltOps.gd` SHALL be a `RefCounted` exposing `gestalt`, `debugtrap`, `getmemsize`, `setmemsize`, and `change_memsize` (5 methods). [developer "classes"]
- **R-2 (SHALL):** `gestalt` SHALL return M1's answers for all 14 `gestalt.h` selectors (0–13): `GlulxVersion` → `0x00030103`, `TerpVersion` → `0x00000601`, `ResizeMem` → 1 (`FIXED_MEMSIZE` unset), `Undo` → `max_undo_level > 0 ? 1 : 0` (0 in M1 — undo deferred M3), `IOSystem` (`val2` 0/1/2 → 1, else 0), `Unicode` → 1, `MemCopy` → 1, `MAlloc` → 1 (`FIXED_MEMSIZE` unset), `MAllocHeap` → `heap_get_start()`, `Acceleration` → 1, `AccelFunc` → 0 (no native functions exist to accelerate — native acceleration is skipped as moot; the `op_accelfunc`/`op_accelparam` opcodes are implemented transparently by the Call family, inform7-godot#21), `Float` → 0 (`FLOAT_SUPPORT` unset — float deferred M7), `ExtUndo` → 0 (explicit M1 override — the reference returns 1 unconditionally; undo deferred M3), `Double` → 0 (`DOUBLE_SUPPORT` unset — double deferred M7). The guard-driven selectors port `do_gestalt`'s switch + guards verbatim; the four deferred-feature answers (`AccelFunc`/`Float`/`ExtUndo`/`Double`) are M1 overrides to 0. [gestalt.c do_gestalt; gestalt.h selectors 0–13]
- **R-3 (SHALL):** `getmemsize` SHALL return `endmem`; `setmemsize` SHALL call `change_memsize` and return its result (0 success / 1 fail); `change_memsize` SHALL port `vm.c`'s resize verbatim (lines 219–253) — `newlen == endmem` → 0; heap active (`heap_is_active()`, i.e. `heap_get_start() != 0`) → fatal "Cannot resize Glulx memory space while heap is active."; `newlen < origendmem` → fatal "Cannot resize Glulx memory space smaller than it started."; `newlen & 0xFF` → fatal "Can only resize Glulx memory space to a 256-byte boundary."; realloc `mem` (failure → 1, old block intact); zero-fill the growth; `endmem = newlen`; return 0. `debugtrap` SHALL raise "user debugtrap encountered." [vm.c change_memsize; exec.c]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/GestaltOps.gd` is a `RefCounted` with the 5 named methods. | structural | Read the file; assert class declaration and the 5-method set (`gestalt`, `debugtrap`, `getmemsize`, `setmemsize`, `change_memsize`). |
| SC-2 | `gestalt` returns M1's answers for the full 14-selector set: the reference table where the feature is M1, 0 for the deferred/skipped features. | behavioral | A harness (parent `scripts/godot.sh`) calls `gestalt` for all 14 selectors and asserts each against R-2: `GlulxVersion` → `0x00030103`, `TerpVersion` → `0x00000601`, `ResizeMem` → 1, `Undo` → 0, `IOSystem` (`0`/`1`/`2` → 1, else 0), `Unicode` → 1, `MemCopy` → 1, `MAlloc` → 1, `MAllocHeap` → `heap_get_start()`, `Acceleration` → 1, and `AccelFunc`/`Float`/`ExtUndo`/`Double` → 0. |
| SC-3 | `getmemsize`/`setmemsize`/`change_memsize` return `endmem` and resize with the reference's move + refusal semantics; `debugtrap` raises its fatal. | behavioral | The harness asserts `getmemsize` == current `endmem`; `setmemsize` on a valid 256-byte-aligned grow/shrink moves memory (zero-filling the growth) and updates `endmem`, returning 0 through its Store operand; `setmemsize` while the heap is active (a prior `malloc` set `heap_get_start() != 0`) raises the heap-active fatal; `setmemsize` below `origendmem` or on a non-256 boundary raises the reference fatal; and `debugtrap` raises its fatal. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-4/R-5, Gestalt row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState` (holds `endmem`/`origendmem`) | the seams this family builds on; `getmemsize` reads `endmem`, `change_memsize` moves `endmem` and checks `origendmem` | pending — spec filed, validation in flight |
| `vm/GlulxMemory.gd` (this repo) | the pre-existing M0 big-endian memory-access scaffold (the `mem` byte array + `read1/2/4`/`write1/2/4`/`mask32`) | satisfied — present at trunk `5858bd3` |
| Heap sub-spec — `heap_get_start()` | the `MAllocHeap` selector's value (R-2) and the `change_memsize` heap-active flag (`heap_get_start() != 0`, R-3) | pending — filed (#23) |
| `gestalt.c`, `gestalt.h`, `vm.c` change_memsize, `exec.c` op_debugtrap/getmemsize/setmemsize (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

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
| Selector guard config (`FLOAT_SUPPORT`/`DOUBLE_SUPPORT` defines; `FIXED_MEMSIZE` flag; `max_undo_level` global) | code | `.tools/ref-terp/src/glulxe/glulxe.h` (lines 72–73), `serial.c` (line 32) | read 2026-12-30 — reference build sets FLOAT_SUPPORT/DOUBLE_SUPPORT (1); M1 unsets them (float/double deferred M7) and max_undo_level 0 (undo M3) |
| `vm/GlulxMemory.gd` (this repo) | code (this repo) | `dev/addons/glulxe_gd/vm/GlulxMemory.gd` | read 2026-12-30 — `mem` byte array + big-endian `read1/2/4`/`write1/2/4` + `mask32`; holds no `endmem` |
| change_memsize | code | `.tools/ref-terp/src/glulxe/vm.c` (lines 219–253) | read 2026-12-30 — `newlen == endmem`→0; heap-active/origendmem/256-boundary fatals; realloc fail→1; zero-fill growth; `endmem = newlen` |
| heap_is_active / heap_get_start | code | `.tools/ref-terp/src/glulxe/heap.c` (lines 68–76) | read 2026-12-30 — `heap_is_active()` returns `heap_start != 0`; `heap_get_start()` returns `heap_start` (0 when inactive) |
| op_debugtrap/op_getmemsize/op_setmemsize dispatch | code | `.tools/ref-terp/src/glulxe/exec.c` (lines 596, 625–629) | read 2026-12-30 — debugtrap fatal, getmemsize returns endmem, setmemsize calls change_memsize |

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
| `gestalt(Float)` / `gestalt(Double)` | 0 in M1 — float/double opcodes are deferred to M7 (`FLOAT_SUPPORT`/`DOUBLE_SUPPORT` unset). |
| `gestalt(ExtUndo)` | 0 in M1 — undo is deferred to M3 (`hasundo`/`discardundo` not yet implemented). |
| `gestalt(AccelFunc, n)` | 0 in M1 — no native functions exist to accelerate (native acceleration skipped; the accel opcodes are implemented transparently by the Call family, inform7-godot#21). |
| `setmemsize` while the heap is active | The heap-active fatal — `change_memsize` guards any resize while `heap_get_start() != 0` (not the protect range, not only shrink). |
| `setmemsize` below `origendmem` | The reference fatal "Cannot resize Glulx memory space smaller than it started." |
| `setmemsize` on a non-256 boundary | The reference fatal "Can only resize Glulx memory space to a 256-byte boundary." |

## 10. Completion gate

Every success criterion SC-1 through SC-3 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
