## 1. Intent and Executive Summary

**Problem Statement.** The M1 search family — `op_linearsearch`, `op_binarysearch`, `op_linkedsearch` (3 opcodes, 0x150–0x152) — has no issue-store spec or `vm/SearchOps.gd` class. Stories use these for in-memory struct-array lookups (Inform objects/tables), so their match semantics and option flags must be exact.

**Root Cause / Motivation.** glulxe implements them via `search.c`'s `linear_search`/`binary_search`/`linked_search` (key, keysize, start, structsize, numstructs, keyoffset, options); the developer directed a family class. The `serop_*` option flags (ReturnIndex, ZeroKeyTerminates, KeyIndirect, CaseInsensitive, ResolveIndirect, FixedKeySize) and the return-address/index distinction are the exact semantics.

**Approach Chosen.** `vm/SearchOps.gd` (`RefCounted`) with the three opcode methods plus the `linear_search`/`binary_search`/`linked_search` machinery, ported from search.c. Each returns the match (address, or index under `serop_ReturnIndex`); the router stores it (all three have a Store operand).

**Alternatives Considered & Why Discarded.**

- Host-side table/index lookup — discarded: the structs live in VM memory with big-endian keys; the search must read `Mem1`/`Mem4` over the byte array.
- A single generic search — discarded: linear vs binary vs linked are distinct algorithms with distinct preconditions; they port separately.

**Key Design Decisions.**

1. The `serop_*` option flags are ported verbatim (the `options` operand's bit meanings). Tradeoff: none — a story that passes options depends on their exact interpretation.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Search family row (3 opcodes → `vm/SearchOps.gd`), dependency order item (9).

## 2. Not Included

- The key-fetching helper's cache (search.c `fetchkey`) — perf detail, not semantics.
- `op_glk`-based lookups — Integration sub-spec.
- Float/double comparison searches — deferred M7.

## 3. Requirements

- **R-1 (SHALL):** `vm/SearchOps.gd` SHALL be a `RefCounted` exposing `linearsearch`, `binarysearch`, `linkedsearch` plus the three `*_search` machinery functions. [developer "classes"]
- **R-2 (SHALL):** The three searches SHALL port search.c verbatim — the struct-array scan over `(start, structsize, numstructs)`, key compare at `keyoffset`, and the `serop_*` option flags (`ReturnIndex`, `ZeroKeyTerminates`, `KeyIndirect`, `CaseInsensitive`, `ResolveIndirect`, `FixedKeySize`). [search.c]
- **R-3 (SHALL):** `binarysearch` SHALL implement the binary search over a sorted array; `linkedsearch` SHALL implement the linked-list walk; `linearsearch` the linear scan — each with its own return semantics (match address, or index under `ReturnIndex`). [search.c]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/SearchOps.gd` is a `RefCounted` with the 3 opcode methods + 3 machinery functions. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | The three searches match the reference on a fabricated struct array (with and without `ReturnIndex`). | behavioral | A harness (parent `scripts/godot.sh`) builds an in-memory struct array, runs each search, and asserts the returned address/index matches the reference for known keys. |
| SC-3 | The `serop_*` option flags behave as the reference (e.g. `ZeroKeyTerminates`, `CaseInsensitive`). | behavioral | The harness runs a search with each option set and asserts the reference's match/no-match and termination. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-5, Search family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, `StoreTarget`, router | the seams this family builds on | pending — spec filed, validation in flight |
| `vm/GlulxMemory.gd` (this repo) | the pre-existing M0 memory scaffold the searches read (`Mem1`/`Mem4`) | satisfied — present at trunk `5858bd3` |
| `search.c` (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-3 |
| R-3 | SC-2 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Search row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| linear/binary/linked search | code | `.tools/ref-terp/src/glulxe/search.c` | read 2026-12-30 |
| Operand lists (LLLLLLS/LLLLLLLS) | code | `.tools/ref-terp/src/glulxe/operand.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing search function.
- **SC-2** — acting costs one struct-array harness; skipping it accepts a wrong match/index — silent lookup failure.
- **SC-3** — acting costs a few option-flag runs; skipping it accepts a mis-read option (e.g. case-insensitive treated as case-sensitive).

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `serop_ReturnIndex` set | Return the struct index, not the address. |
| `serop_ZeroKeyTerminates` set | A zero key terminates the scan. |
| Key not found | The reference's miss return (0 / `-1`, per algorithm), not an address. |
| `binarysearch` on an unsorted array | Undefined per the reference — no extra guard is added. |

## 10. Completion gate

Every success criterion SC-1 through SC-3 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
