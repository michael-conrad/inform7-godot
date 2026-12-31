## 1. Intent and Executive Summary

**Problem Statement.** The M1 string family — `op_streamchar`, `op_streamnum`, `op_streamstr`, `op_streamunichar`, `op_getstringtbl`, `op_setstringtbl`, `op_getiosys`, `op_setiosys` (8 opcodes, 0x70–0x73 + 0x140–0x149) plus `string.c`'s decoder — has no issue-store spec or `vm/StringOps.gd` class. String decoding is what turns a story's compressed text into the banner the M1 exit gate diffs against.

**Root Cause / Motivation.** glulxe's `stream_string`/`stream_num` decode compressed type-2/3 strings through a tree cache and type-5 tables (landmine #3); the developer directed a family class. The decoder is correctness-critical (the banner is a type-2 string) and the cache is a perf detail, not semantics.

**Approach Chosen.** `vm/StringOps.gd` (`RefCounted`) with the 8 opcode methods plus the decode machinery, ported from string.c. The stream opcodes decode and emit via the Glk shim (the headless output buffer owned by the Integration sub-spec); `getstringtbl`/`getiosys` return values; `setstringtbl`/`setiosys` are side effects. Decode is correct without the tree cache (the cache is a perf optimization, deferred to M7).

**Alternatives Considered & Why Discarded.**

- Port the tree cache now — discarded: port-notes landmine #3 records decode-on-demand without the cache is simpler and correct; the cache is perf-only.
- Re-implement Unicode/glyph handling — discarded: the stream functions port string.c verbatim, delegating to the Glk shim.

**Key Design Decisions.**

1. The decoder ports string.c's compressed-format semantics (type-2/3 tree, type-5 tables) without the perf cache. Tradeoff: correct now, cache deferred to M7 (measurement-driven).
2. Output emission goes through the Glk shim's headless buffer, not a bespoke path. Tradeoff: the string family stays decoupled from the visual rendering (M2).

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec"; "item 4; the road map needs adjustment" (M1 gains the headless stream-output slice).

Umbrella source (inform7-godot#17): Stream output + stringtbl/iosys family rows (8 opcodes → `vm/StringOps.gd`), dependency order item (7); R-8(a) boundary; port-notes landmine #3.

## 2. Not Included

- The visual `RichTextLabel` rendering and the full Glk selector surface — M2.
- The minimal Glk output buffer (`glk_put_char`, `select`/`exit`) — Integration sub-spec; this family *emits into* it.
- Save/restore of the stringtable — M3.

## 3. Requirements

- **R-1 (SHALL):** `vm/StringOps.gd` SHALL be a `RefCounted` exposing the 8 opcode methods plus the string-decode machinery; value opcodes (`getstringtbl` → `S`, `getiosys` → `SS`) return values, side-effect opcodes (`stream*`, `set*`) decode/emit/set. [developer "classes"; umbrella R-5]
- **R-2 (SHALL):** The decoder SHALL port string.c's compressed-format semantics — type-2/3 strings through the tree, type-5 tables — producing the same bytes/text as the reference; decode SHALL be correct without the tree cache (cache is a perf optimization, not semantics). [string.c; landmine #3]
- **R-3 (SHALL):** `streamchar`/`streamnum`/`streamstr`/`streamunichar` SHALL decode and emit to the output stream via the Glk shim; `streamstr` SHALL handle the type-2/3/5 forms. [string.c stream_string/stream_num]
- **R-4 (SHALL):** `getstringtbl`/`setstringtbl` SHALL get/set the stringtable address; `getiosys`/`setiosys` SHALL get/set the IOSystem mode + rock (getiosys stores two values: `SS`). [string.c stream_get/set_table, stream_get/set_iosys]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/StringOps.gd` is a `RefCounted` with the 8 opcode methods + decode machinery. | structural | Read the file; assert class declaration and the function set. |
| SC-2 | Type-2/3 and type-5 string decode matches the reference (the tree walk, byte expansion, and table lookup). | behavioral | A harness (parent `scripts/godot.sh`) decodes fabricated compressed strings (type-2, type-3, and type-5) and asserts the output bytes/text match the reference decode. |
| SC-3 | The stream opcodes emit into the headless output buffer: `streamstr` emits the banner text, and `streamchar`/`streamnum`/`streamunichar` emit the reference's char/number/unicode output. | behavioral | Drive `streamstr` on the adopted sample story's banner string and `streamchar`/`streamnum`/`streamunichar` on known inputs; assert the emitted buffer matches the reference transcript's bytes for each. |
| SC-4 | `getstringtbl`/`setstringtbl` get/set the stringtable address, and `getiosys`/`setiosys` get/set the IOSystem mode + rock (`getiosys` returns two values). | behavioral | The harness sets a stringtable then asserts `getstringtbl` returns it; sets the iosys mode/rock then asserts `getiosys` returns both values. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-8(a), String rows | seams + boundary | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `GlulxMemory`, `MachineState` | the memory the decoder reads | pending — spec filed, validation in flight |
| Integration sub-spec (this spec set) — headless Glk output buffer | the emission destination (R-3) | pending — authored last |
| `string.c` (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3 |
| R-4 | SC-4 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (String rows, R-8(a)) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| stream/decode/table/iosys | code | `.tools/ref-terp/src/glulxe/string.c` | read 2026-12-30 |
| Port notes landmine #3 | repo doc | `docs/spec/glulxe-port-notes.md` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing decode function.
- **SC-2** — acting costs one decode harness; skipping it accepts a decoder that diverges on compressed text — the banner itself.
- **SC-3** — acting costs one streamstr run; skipping it accepts a banner that differs from the reference transcript, failing the M1 gate.
- **SC-4** — acting costs a few set/get assertions; skipping it accepts a stringtable or IOSystem get/set that returns the wrong value (or `getiosys` returning only one of its two values).

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| Type-2/3 compressed string | Decoded via the tree walk; identical bytes to the reference. |
| Type-5 table string | Decoded via the table; identical text. |
| `getiosys` | Stores two values (mode + rock) — the `SS` operand list, not a single store. |
| Tree cache | Not required for correctness; deferred to M7. |

## 10. Completion gate

Every success criterion SC-1 through SC-4 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
