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

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing search function.
- **SC-2** — acting costs one struct-array harness; skipping it accepts a wrong match/index — silent lookup failure.
- **SC-3** — acting costs a few option-flag runs; skipping it accepts a mis-read option (e.g. case-insensitive treated as case-sensitive).

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/SearchOps.gd` is a `RefCounted` with the 3 opcode methods + 3 machinery functions. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | The three searches match the reference on a fabricated struct array (with and without `ReturnIndex`). | behavioral | A harness (parent `scripts/godot.sh`) builds an in-memory struct array, runs each search, and asserts the returned address/index matches the reference for known keys. |
| SC-3 | The `serop_*` option flags behave as the reference (e.g. `ZeroKeyTerminates`, `CaseInsensitive`). | behavioral | The harness runs a search with each option set and asserts the reference's match/no-match and termination. |

> Full spec and plan artifacts: https://github.com/michael-conrad/inform7-godot/tree/issues-data/26/
> Artifacts pointer (AI-facing, branch-relative): `26/` on the `issues-data` branch.
