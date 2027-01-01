## 1. Intent and Executive Summary

**Problem Statement.** The M1 copy/load/store/stack family — `op_copy`, `op_copys`, `op_copyb`, `op_sexs`, `op_sexb`, `op_aload`, `op_aloads`, `op_aloadb`, `op_aloadbit`, `op_astore`, `op_astores`, `op_astoreb`, `op_astorebit`, `op_stkcount`, `op_stkpeek`, `op_stkswap`, `op_stkroll`, `op_stkcopy` (18 opcodes, 0x40–0x54) — has no issue-store spec or `vm/OperandOps.gd` class. These opcodes own the memory access and stack manipulation every other family relies on.

**Root Cause / Motivation.** glulxe implements them inline in `exec.c` over `operand.c`'s `store_operand`; the developer directed a family class. The address arithmetic (`base + scale*index`), the bit-indexed `aloadbit`/`astorebit`, sign extension (`sexs`/`sexb`), and the stack ops' fatal-error guards are the exact semantics to port.

**Approach Chosen.** `vm/OperandOps.gd` (`RefCounted`) with one method per opcode. Value opcodes (with a Store operand: `copy`/`copys`/`copyb`/`sexs`/`sexb`/`aload`*/`stkcount`/`stkpeek`) return their value and the router stores; side-effect opcodes (`astore`*/`stkswap`/`stkroll`/`stkcopy`) mutate memory/stack via `GlulxMemory`/`MachineState` (the `StoreTarget` collaborator is applied only by the router on the value-opcode path). *Operative-truth amendment (2027-01-01, at #22 implementation completion):* `copys`/`copyb` are value opcodes in the R-1 split, but their stores are handler-owned — they register through the store-class registry (the `_op_call` precedent) and apply `StoreTarget.store_operand_s`/`store_operand_b` themselves, because R-2 pins the clamped MemW2/W1 · StkW2/W1 · 4-byte-push destinations the router's generic `store_operand` step does not produce; this sentence's original grouping ("the router stores") described the value rows generically, and the delivered work established the store-class routing for these two.

**Alternatives Considered & Why Discarded.**

- Inline in the router — discarded: developer "not inline math"; the family class isolates the memory/stack semantics and their fatal paths.
- Host array indexing for `aload`/`astore` — discarded: Glulx memory is big-endian byte-addressed; the port uses `GlulxMemory`'s `read1`/`read2`/`read4`/`write*`, not host arrays.

**Key Design Decisions.**

1. Address arithmetic and `Mem1/2/4` access go through `GlulxMemory`; the scale (`4`/`2`/`1`) is explicit per opcode. Tradeoff: verbatim fidelity over host-array convenience.
2. The bit variants (`aloadbit`/`astorebit`) port the `(vals0 & 7)` bit-select and the signed `>> 3` byte-offset arithmetic verbatim. Tradeoff: none — the bit indexing is spec-pinned.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Copy/load/store/stack family row (18 opcodes → `vm/OperandOps.gd`), dependency order item (5).

## 2. Not Included

- `store_operand` itself and the operand table — Seams/foundation sub-spec (#18); this family *uses* them.
- Heap (`mzero`/`mcopy`/`malloc`/`mfree`) — Heap sub-spec.
- The search opcodes — Search sub-spec.

## 3. Requirements

- **R-1 (SHALL):** `vm/OperandOps.gd` SHALL be a `RefCounted` exposing one method per opcode; value opcodes return their value (router stores), side-effect opcodes mutate via `GlulxMemory`/`MachineState`. [developer "classes"; umbrella R-5]
- **R-2 (SHALL):** `copy`/`copys`/`copyb` SHALL store via `store_operand`/`store_operand_s`/`store_operand_b`; `sexs` SHALL sign-extend 16 bits, `sexb` 8 bits, before storing. [exec.c op_copy/op_copys/op_copyb/op_sexs/op_sexb]
- **R-3 (SHALL):** `aload`/`aloads`/`aloadb` SHALL read `Mem4`/`Mem2`/`Mem1` at `base + scale*index` (`scale` 4/2/1); `aloadbit` SHALL read the bit `(vals0 & 7)` of the byte at the signed `>> 3` offset. `astore`/`astores`/`astoreb` SHALL write `MemW4`/`MemW2`/`MemW1` at the same address; `astorebit` SHALL set/clear the bit in the existing byte. [exec.c load/store cases]
- **R-4 (SHALL):** `stkcount` SHALL return `(stackptr - valstackbase) / 4`; `stkpeek` SHALL return `Stk4(stackptr - (vals0+4))` with the "Stkpeek outside current stack range." fatal when out of range. [exec.c op_stkcount/op_stkpeek]
- **R-5 (SHALL):** `stkswap` SHALL swap the top two stack words ("Stack underflow in stkswap." when `stackptr < valstackbase+8`); `stkcopy` SHALL copy the top `vals0` words to the top ("Negative operand", "Stack underflow", "Stack overflow" fatals); `stkroll` SHALL roll the stack per the reference's two-case `% vals0` arithmetic ("Negative operand", "Stack underflow" fatals). [exec.c stack cases]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/OperandOps.gd` is a `RefCounted` with 18 named methods, value opcodes returning and side-effect opcodes mutating per R-1. | structural | Read the file; assert class declaration, 18 method names, and the value/side-effect split. |
| SC-2 | Load/store address arithmetic and `Mem1/2/4`/`MemW1/2/4` access match the reference, including `sexs`/`sexb` sign extension. | behavioral | A harness (parent `scripts/godot.sh`) writes a known byte pattern, then asserts `aload`/`aloads`/`aloadb`/`aloadbit` read the reference values and `astore`*/`sexs`/`sexb` write them back. |
| SC-3 | The bit variants index correctly: `aloadbit`/`astorebit` read/set/clear the `(vals0 & 7)` bit at the signed `>> 3` byte offset. | behavioral | The harness asserts bit set/clear on a fabricated byte across positive and negative `vals0`. |
| SC-4 | Stack ops match the reference including the fatal guards. | behavioral | The harness asserts `stkcount`/`stkpeek`/`stkswap`/`stkcopy`/`stkroll` on a fabricated stack, and that the out-of-range/underflow/negative cases raise their named fatals. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-5/R-6, Copy family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `GlulxMemory`, `StoreTarget`, operand table | the memory/store surface this family uses | pending — spec filed, validation in flight |
| `exec.c` copy/load/store/stack cases (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-2, SC-3 |
| R-4 | SC-4 |
| R-5 | SC-4 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Copy row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| copy/load/store/stack opcode semantics | code | `.tools/ref-terp/src/glulxe/exec.c` (op_copy…op_stkroll) | read 2026-12-30 |
| store_operand variants | code | `.tools/ref-terp/src/glulxe/operand.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a mis-split family (a value opcode mutating, or a side-effect opcode returning).
- **SC-2** — acting costs one memory round-trip harness; skipping it accepts wrong scale/address arithmetic — silent memory corruption.
- **SC-3** — acting costs a few bit-set/clear assertions; skipping it accepts wrong bit indexing on negative offsets.
- **SC-4** — acting costs one stack harness; skipping it accepts a stack op that corrupts the operand stack or misses a fatal guard.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `aloadbit` with negative `vals0` | Signed `>> 3` byte offset (`value -= 1 + ((-1 - vals0) >> 3)`), bit `(vals0 & 7)`. |
| `stkpeek` out of range | Fatal "Stkpeek outside current stack range." |
| `stkswap` with `< 2` words on the stack | Fatal "Stack underflow in stkswap." |
| `stkcopy`/`stkroll` negative operand | Fatal "Negative operand …". |
| `stkroll` `vals1` negative | `(-(glui32)vals1) % vals0` — the two-case `%` arithmetic, not host `%`. |

## 10. Completion gate

Every success criterion SC-1 through SC-4 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
