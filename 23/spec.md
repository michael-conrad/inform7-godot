## 1. Intent and Executive Summary

**Problem Statement.** The M1 heap family — `op_mzero`, `op_mcopy`, `op_malloc`, `op_mfree` (4 opcodes, 0x170–0x179) plus `heap.c`'s allocator — has no issue-store spec or `vm/HeapOps.gd` class. The allocator's free-block chain is host-side metadata (a doubly-linked list of `heapblock_t` nodes), while only the heap's data bytes live in VM memory; the save-fidelity surface is `heap_get_summary` (heap_start + alloc_count + each allocated block's addr/len).

**Root Cause / Motivation.** glulxe implements `mzero`/`mcopy` inline and `malloc`/`mfree` via `heap_alloc`/`heap_free` (heap.c); the developer directed a family class. The overlap-safe `mcopy` direction, the host-side address-ordered block list, and `heap_get_summary`'s on-demand summary are the exact semantics.

**Approach Chosen.** `vm/HeapOps.gd` (`RefCounted`) with the four opcode methods plus the `heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start`/`heap_get_summary` machinery, ported verbatim from heap.c. `mzero`/`mcopy` are side-effect opcodes (mutate memory); `malloc` returns an address (Store operand); `mfree` is a side effect.

**Alternatives Considered & Why Discarded.**

- A GDScript-native allocator (e.g. an `Array`/`Dictionary` of block objects) — discarded: the reference's block list is host-side, but its exact structure (address-ordered doubly-linked list with `isfree` flags, adjacent-free merge at alloc time) and `heap_get_summary` output must be reproduced for save fidelity; a native allocator with different semantics would diverge.
- Inline the heap in the router — discarded: developer "not inline math"; the allocator is a family concern.

**Key Design Decisions.**

1. The free-block list is host-side metadata (as in heap.c), while the heap data lives in `GlulxMemory`; the save-fidelity surface is `heap_get_summary`'s summary array. Tradeoff: host-side metadata matches the reference's own structure, at the cost of the block list living outside VM memory.
2. `mcopy` ports the direction flip (forward when `dest < src`, backward otherwise) so overlapping copies are correct. Tradeoff: none — the overlap case is spec-pinned.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Heap family row (4 opcodes → `vm/HeapOps.gd`), dependency order item (6); port-notes landmine #4.

## 2. Not Included

- `op_gestalt`'s `MAllocHeap`/`MAlloc` selectors — Gestalt sub-spec (it *reads* `heap_get_start()`).
- Save/restore serialization of the heap — M3.
- The memory zero/copy opcodes' use by other families — those families call `HeapOps`, not a re-implementation.

## 3. Requirements

- **R-1 (SHALL):** `vm/HeapOps.gd` SHALL be a `RefCounted` exposing `mzero`/`mcopy`/`malloc`/`mfree` plus `heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start`/`heap_get_summary`. [developer "classes"; umbrella R-5]
- **R-2 (SHALL):** `mzero` SHALL write `count` zero bytes at `addr`; `mcopy` SHALL copy `count` bytes `src → dest` with the reference's overlap-safe direction (forward when `dest < src`, backward otherwise). [exec.c op_mzero/op_mcopy]
- **R-3 (SHALL):** `malloc` SHALL return `heap_alloc(len)`'s address; `mfree` SHALL call `heap_free(addr)`; `heap_alloc`/`heap_free` SHALL maintain the host-side, address-ordered block list (merging adjacent free blocks at alloc time) exactly as heap.c, and `heap_get_summary` SHALL compute the summary on demand (heap_start, alloc_count, and each allocated block's addr/len in address order). [exec.c + heap.c]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/HeapOps.gd` is a `RefCounted` with the 9 named functions (`mzero`, `mcopy`, `malloc`, `mfree`, `heap_alloc`, `heap_free`, `heap_clear`, `heap_get_start`, `heap_get_summary`). | structural | Read the file; assert class declaration and the 9-function set. |
| SC-2 | `mzero`/`mcopy` (including the overlapping-copy direction) match the reference. | behavioral | A harness (parent `scripts/godot.sh`) zeroes a region and copies a pattern forward and backward across overlapping ranges; assert the resulting bytes match the C semantics. |
| SC-3 | `malloc`/`mfree` maintain the block list, `heap_get_summary`'s output matches the reference for a fixed alloc/free sequence, and the out-of-space path returns 0. | behavioral | The harness allocates/frees a sequence and asserts `heap_get_summary` returns the reference's summary array (heap_start, alloc_count, and each allocated block's addr/len in address order); a too-large `malloc` asserts `heap_alloc` returns 0, not a fatal. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-4/R-5, Heap family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, `StoreTarget`, router | the seams this family builds on | satisfied — delivered (closed, completed 2026-12-31; seams at trunk 937454c) |
| `vm/GlulxMemory.gd` (this repo) | the pre-existing M0 memory scaffold the heap data lives in | satisfied — present at trunk `5858bd3` |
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
| Port notes landmine #4 (heap allocator) | repo doc | `docs/spec/glulxe-port-notes.md` | read 2026-12-30 — corrected to host-side chain + heap_get_summary save surface |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing allocator function.
- **SC-2** — acting costs one copy harness; skipping it accepts an overlap-direction bug (silent memory corruption).
- **SC-3** — acting costs one alloc/free sequence; skipping it accepts a heap chain that diverges — which will corrupt save files (M3) and the `MAllocHeap` gestalt.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `mcopy` overlapping regions | Direction flip (forward when `dest < src`, backward otherwise) — no host `memmove` shortcut. |
| `malloc` out of heap space | `heap_alloc` returns `0` (the reference's failure signal), not a fatal. |
| `mfree` of an address | `heap_free` marks the block free (`isfree=TRUE`, `alloc_count`−1); adjacent free blocks are merged at the next `heap_alloc`, matching heap.c. |
| Heap summary after alloc/free | `heap_get_summary` returns heap_start + alloc_count + allocated blocks' addr/len (free blocks excluded), matching the reference. |

## 10. Completion gate

Every success criterion SC-1 through SC-3 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
