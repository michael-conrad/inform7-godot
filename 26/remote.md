## 1. Intent and Executive Summary

**Problem Statement.** The M1 search family — `op_linearsearch`, `op_binarysearch`, `op_linkedsearch` (3 opcodes, 0x150–0x152) — has no issue-store spec or `vm/SearchOps.gd` class. Stories use these for in-memory struct-array lookups (Inform objects/tables), so their match semantics and option flags must be exact.

**Root Cause / Motivation.** glulxe implements them via `search.c`'s `linear_search`/`binary_search`/`linked_search` — the array scans take `(key, keysize, start, structsize, numstructs, keyoffset, options)`, the linked walk takes `(key, keysize, start, keyoffset, nextoffset, options)` (a 4-byte link field at `nextoffset`, 0 ends the list). The developer directed a family class. The three `serop_*` option flags (KeyIndirect 0x01, ZeroKeyTerminates 0x02, ReturnIndex 0x04), the KeyIndirect key handling (with the direct-key 1/2/4 fatal), and the return-address/index distinction are the exact semantics.

**Approach Chosen.** `vm/SearchOps.gd` (`RefCounted`) with the three opcode methods plus the `linear_search`/`binary_search`/`linked_search` machinery, ported from search.c. `linearsearch`/`binarysearch` return the match (address, or index when `serop_ReturnIndex` is set; miss `0`/`-1` correspondingly); `linkedsearch` always returns the struct's address (miss `0`); the router stores each return (all three have a Store operand).

**Alternatives Considered & Why Discarded.**

- Host-side table/index lookup — discarded: the structs live in VM memory with big-endian keys; the search must read `Mem1`/`Mem4` over the byte array.
- A single generic search — discarded: linear vs binary vs linked are distinct algorithms with distinct preconditions; they port separately.

**Key Design Decisions.**

1. The three `serop_*` option flags (`KeyIndirect` 0x01, `ZeroKeyTerminates` 0x02, `ReturnIndex` 0x04) are ported verbatim (the `options` operand's bit meanings, each flag read only by the functions search.c reads it in). Tradeoff: none — a story that passes options depends on their exact interpretation.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Search family row (3 opcodes → `vm/SearchOps.gd`), dependency order item (9).

## 2. Not Included

- The literal 4-byte `keybuf` scratch-buffer mechanics of search.c's `fetchkey` helper — its *semantics* are not excluded: the KeyIndirect key read and the direct-key 1/2/4 fatal are inside R-2's port.
- `op_glk`-based lookups — Integration sub-spec.

## 3. Requirements

- **R-1 (SHALL):** `vm/SearchOps.gd` SHALL be a `RefCounted` exposing `linearsearch`, `binarysearch`, `linkedsearch` plus the three `*_search` machinery functions. [developer "classes"]
- **R-2 (SHALL):** The three searches SHALL port search.c verbatim — the key render (`fetchkey` semantics: `KeyIndirect` reads the key from memory; a direct key with `keysize` not 1/2/4 raises the fatal "Direct search key must hold one, two, or four bytes.", else the key sits in the low bytes big-endian), the key compare at `keyoffset` (byte-compare against the rendered key when `keysize <= 4`, against `Mem1(key+ix)` otherwise), and the `serop_*` option flags (`KeyIndirect`, `ZeroKeyTerminates` — an all-zero key terminates the scan unless the zero key is itself the match; `ReturnIndex`). [search.c linear_search/binary_search/linked_search/fetchkey; search.c lines 9–11 (flag values), 240–266 (fetchkey)]
- **R-3 (SHALL):** `linearsearch` SHALL be the linear scan over `(start, structsize, numstructs)` (numstructs may be `0xFFFFFFFF` for no upper limit); `binarysearch` SHALL be the binary search over `(start, structsize, numstructs)` — its precondition is a forward-ordered, duplicate-free array and `numstructs` must be the exact length, and the port SHALL add no defensive guard the reference lacks (no sort check, no validity fatal); `linkedsearch` SHALL be the linked walk over the 4-byte link field at `nextoffset` (0 ends the list). Returns: linear/binary return the match address, or the index when `ReturnIndex` is set, miss `0`/`-1` per mode; linked returns the match address, miss `0`. [search.c linear_search/binary_search/linked_search]

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing search function.
- **SC-2** — acting costs one struct-array harness; skipping it accepts a wrong match/index or a wrong miss return — silent lookup failure.
- **SC-3** — acting costs a few option-flag runs; skipping it accepts a mis-read option (e.g. a direct key fatality omitted) or a mis-read `KeyIndirect` key.
- **SC-4** — acting costs one unsorted-array harness; skipping it accepts a defensive sort/validity guard the reference lacks, changing behavior on unordered data.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/SearchOps.gd` is a `RefCounted` with the 3 opcode methods + 3 machinery functions. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | The three searches match the reference on a fabricated struct array — for known keys with and without `ReturnIndex`, and for misses (an exhausted scan, a `ZeroKeyTerminates` termination on linear, a 0-link end on linked): address mode miss returns 0, index mode miss returns -1, linked miss always 0. | behavioral | A harness (parent `scripts/godot.sh`) builds an in-memory struct array, runs each search, and asserts the returned address/index matches the reference for known keys AND for miss cases (exhausted linear scan, zero-key terminated linear scan, exhausted linked walk, absent key in a sorted binary array). |
| SC-3 | The `serop_*` option flags behave as the reference: `KeyIndirect` (key read from memory at `key`), `ZeroKeyTerminates` (zero key ends the scan, key-match precedence), `ReturnIndex` (index return on linear/binary; the bit is inert on linked). A direct key with keysize not 1/2/4 raises "Direct search key must hold one, two, or four bytes." | behavioral | The harness runs a search per flag combination and asserts the reference's match/no-match and termination; separately drives a direct key of keysize 3 and asserts the fatal. |
| SC-4 | `binarysearch` adds no guard the reference lacks: driven on an unsorted array, the port runs the plain algorithm (no added fatal, no reorder attempt) and returns the same value the reference's plain walk returns for the same input. | behavioral | The harness drives `binarysearch` on a fabricated unsorted array (with the sought key present) and asserts no custom fatal/guard fires and the return equals the reference interpreter's result for the identical input. |

> Full spec and plan artifacts: https://github.com/michael-conrad/inform7-godot/tree/issues-data/26/
> Artifacts pointer (AI-facing, branch-relative): `26/` on the `issues-data` branch.
