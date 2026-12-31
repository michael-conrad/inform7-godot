## 1. Intent and Executive Summary

**Problem Statement.** The M1 heap family — `op_mzero`, `op_mcopy`, `op_malloc`, `op_mfree` (4 opcodes, 0x170–0x179) plus `heap.c`'s allocator — has no issue-store spec or `vm/HeapOps.gd` class. The allocator's free-block chain lives *inside VM memory* (landmine #4), so its behavior must be byte-exact for save files and transcript gates.

**Root Cause / Motivation.** glulxe implements `mzero`/`mcopy` inline and `malloc`/`mfree` via `heap_alloc`/`heap_free` (heap.c); the developer directed a family class. The overlap-safe `mcopy` direction, the in-memory free-block chain, and `heap_alloc`'s summary bookkeeping are the exact semantics.

**Approach Chosen.** `vm/HeapOps.gd` (`RefCounted`) with the four opcode methods plus the `heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start` machinery, ported verbatim from heap.c. `mzero`/`mcopy` are side-effect opcodes (mutate memory); `malloc` returns an address (Store operand); `mfree` is a side effect.

**Alternatives Considered & Why Discarded.**

- Host-side allocator (GDScript object heap) — discarded: the Glulx heap chain must live in VM memory (landmine #4) for save-format fidelity; a host allocator cannot reproduce it.
- Inline the heap in the router — discarded: developer "not inline math"; the allocator is a family concern.

**Key Design Decisions.**

1. The free-block chain and heap summary live in `MachineState`/`GlulxMemory`, not in host objects. Tradeoff: verbatim fidelity over host convenience.
2. `mcopy` ports the direction flip (forward when `dest < src`, backward otherwise) so overlapping copies are correct. Tradeoff: none — the overlap case is spec-pinned.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Heap family row (4 opcodes → `vm/HeapOps.gd`), dependency order item (6); port-notes landmine #4.

## 2. Not Included

- `op_gestalt`'s `MAllocHeap`/`MAlloc` selectors — Gestalt sub-spec (it *reads* `heap_get_start()`).
- Save/restore serialization of the heap — M3.
- The memory zero/copy opcodes' use by other families — those families call `HeapOps`, not a re-implementation.

## 3. Requirements

- **R-1 (SHALL):** `vm/HeapOps.gd` SHALL be a `RefCounted` exposing `mzero`/`mcopy`/`malloc`/`mfree` plus `heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start`. [developer "classes"; umbrella R-5]
- **R-2 (SHALL):** `mzero` SHALL write `count` zero bytes at `addr`; `mcopy` SHALL copy `count` bytes `src → dest` with the reference's overlap-safe direction (forward when `dest < src`, backward otherwise). [exec.c op_mzero/op_mcopy]
- **R-3 (SHALL):** `malloc` SHALL return `heap_alloc(len)`'s address; `mfree` SHALL call `heap_free(addr)`; `heap_alloc`/`heap_free` SHALL maintain the free-block chain *inside VM memory* and the heap summary exactly as heap.c. [exec.c + heap.c; landmine #4]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/HeapOps.gd` is a `RefCounted` with the 8 named functions. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | `mzero`/`mcopy` (including the overlapping-copy direction) match the reference. | behavioral | A harness (parent `scripts/godot.sh`) zeroes a region and copies a pattern forward and backward across overlapping ranges; assert the resulting bytes match the C semantics. |
| SC-3 | `malloc`/`mfree` maintain the free-block chain in VM memory and the summary; repeated alloc/free round-trips the reference. | behavioral | The harness allocates/frees a sequence and asserts the in-memory free-block chain bytes and the heap summary match the reference for that sequence. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-4/R-5, Heap family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `GlulxMemory`, `MachineState` | the memory surface the heap chain lives in | pending — spec filed, validation in flight |
| `heap.c` + `exec.c` mzero/mcopy/malloc/mfree (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Heap row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| heap alloc/free + mzero/mcopy | code | `.tools/ref-terp/src/glulxe/heap.c`, `exec.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing allocator function.
- **SC-2** — acting costs one copy harness; skipping it accepts an overlap-direction bug (silent memory corruption).
- **SC-3** — acting costs one alloc/free sequence; skipping it accepts a heap chain that diverges — which will corrupt save files (M3) and the `MAllocHeap` gestalt.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `mcopy` overlapping regions | Direction flip (forward when `dest < src`, backward otherwise) — no host `memmove` shortcut. |
| `malloc` out of heap space | `heap_alloc` returns `0` (the reference's failure signal), not a fatal. |
| `mfree` of an address | `heap_free` coalesces into the in-memory free-block chain. |
| Heap summary after alloc/free | Matches `heap_get_summary` so M3 save/restore and gestalt `MAllocHeap` are consistent. |

## 10. Completion gate

Every success criterion SC-1 through SC-3 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
