## 1. Intent and Executive Summary

**Problem Statement.** The M1 arithmetic/logic family — `op_add`, `op_sub`, `op_mul`, `op_div`, `op_mod`, `op_neg`, `op_bitand`, `op_bitor`, `op_bitxor`, `op_bitnot`, `op_shiftl`, `op_sshiftr`, `op_ushiftr` (13 opcodes, 0x10–0x15 and 0x18–0x1E) — has no issue-store spec, and the existing `vm/GlulxeVM.gd` scaffold has no `vm/ArithmeticOps.gd` class. These are the simplest opcodes but carry the port's two sharpest correctness traps: 32-bit masking (GDScript ints are 64-bit; C arithmetic is mod 2³²) and signed `op_div`/`op_mod` semantics with their negative-number and fatal-error cases.

**Root Cause / Motivation.** glulxe implements these 13 opcodes inline in `exec.c`'s `switch(opcode)`. The developer directed that they be a family class (`vm/ArithmeticOps.gd`), not inline math, with a centralized `mask32` (umbrella R-7) and the value/side-effect split declared by the operand table (umbrella R-5). The spec must record the exact semantics so the port is bit-identical to the reference.

**Approach Chosen.** `vm/ArithmeticOps.gd` (`RefCounted`) with one method per opcode, each taking the fetched operands and returning the masked result; the router applies `store_operand` (all 13 have a Store operand). `op_div`/`op_mod` port the C sign-handling verbatim (truncating division toward zero; remainder sign follows the dividend) including the two fatal errors; shifts port the `<0 || >=32` edge cases. Masking uses the single `mask32` helper.

**Alternatives Considered & Why Discarded.**

- Inline the math in the router switch — discarded: developer "not use inline math … like the legacy C"; it defeats per-family testing and re-inlines masking.
- Use GDScript's native `//`/`%` for div/mod — discarded: GDScript floor-division/floored-remainder semantics differ from glulxe's truncating division and dividend-signed remainder; the port must follow the C, not the host language.

**Key Design Decisions.**

1. Each opcode is a named method returning the 32-bit-masked result; no method writes to `MachineState` (the router stores). Tradeoff: pure methods are trivially testable with zero fixture.
2. `op_div`/`op_mod` are ported verbatim from `exec.c`, not delegated to host arithmetic — the two fatal errors (division by zero, `0x80000000 / -1` overflow) and the sign handling are spec-pinned.
3. Masking is centralized in `mask32`; no opcode re-inlines `& 0xFFFFFFFF`.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session):

- "each family … performed code-wise as classes and to not use inline math … like the legacy C version does. Modern KISS/DRY object orientation."
- "per family is better"
- "proceed to spec"

Umbrella source (inform7-godot#17): the Arithmetic/logic family row (13 opcodes → `vm/ArithmeticOps.gd`), dependency order item (2); R-5 (value/side-effect via operand table), R-7 (single `mask32`).

## 2. Not Included

- The other M1 families (jump/control, call, load/store, heap, string, gestalt, search, quit/verify/restart) — own sub-specs.
- `op_nop` (folded into the router no-op) and `op_jumpabs` (jump family) — not arithmetic.
- Float/double arithmetic (`op_fadd` … `op_dpow`) — deferred M7.
- `store_operand` and the operand table — the Seams/foundation sub-spec (#18).

## 3. Requirements

- **R-1 (SHALL):** `vm/ArithmeticOps.gd` SHALL be a `RefCounted` class exposing one method per opcode (`add`, `sub`, `mul`, `div`, `mod`, `neg`, `bitand`, `bitor`, `bitxor`, `bitnot`, `shiftl`, `sshiftr`, `ushiftr`), each taking its Load operands and returning the 32-bit-masked result; none SHALL write to `MachineState` (the router stores). [developer "classes … not inline math"; umbrella R-5]
- **R-2 (SHALL):** Every result SHALL be masked to 32 bits via the single `mask32` helper (`& 0xFFFFFFFF`); no method SHALL re-inline the mask. [umbrella R-7; port-notes landmine #1]
- **R-3 (SHALL):** `add`/`sub`/`mul` SHALL compute `(a + b)`, `(a - b)`, `(a * b)` masked to 32 bits; `neg` SHALL compute the two's-complement negation (`-(glui32)a`); `bitand`/`bitor`/`bitxor` SHALL compute the bitwise operations; `bitnot` SHALL compute `~a` (masked). [exec.c inline semantics]
- **R-4 (SHALL):** `div` SHALL implement glulxe's truncating signed division exactly: `0` divisor → fatal "Division by zero."; `0x80000000 / -1` → fatal "Division overflow."; otherwise the quotient truncates toward zero with the C sign-handling (negative operands converted to unsigned magnitude, sign re-applied). [exec.c op_div; landmine #1]
- **R-5 (SHALL):** `mod` SHALL implement glulxe's remainder exactly: divisor made positive (magnitude), the result's sign follows the dividend; a `0` divisor SHALL raise "Division by zero doing remainder." and `0x80000000 / -1` SHALL raise "Division overflow doing remainder." [exec.c op_mod]
- **R-6 (SHALL):** `shiftl`/`ushiftr` SHALL return `0` when the shift count is `< 0` or `>= 32`, else the 32-bit logical shift; `sshiftr` SHALL return `0xFFFFFFFF` when the count is `< 0` or `>= 32` and the sign bit is set (else `0`), and otherwise the arithmetic (sign-replicating) right shift. [exec.c shift cases]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/ArithmeticOps.gd` is a `RefCounted` with 13 named methods (no `MachineState` write in any). | structural | Read the file; assert class declaration, the 13 method names, and no `MachineState`/`store_operand` write. |
| SC-2 | Every opcode's result matches the reference for a named input set, including the negative div/mod and 32-bit-overflow cases. | behavioral | A golden-vector harness (parent `scripts/godot.sh`) asserts each opcode's operand → result against the `exec.c` semantics: e.g. `add(0x7FFFFFFF,1)==0x80000000`, `add(0xFFFFFFFF,1)==0`, `mul(0x10000,0x10000)==0`, `div(-7,2)==-3`, `div(7,-2)==-3`, `mod(-7,2)==-1`, `mod(7,-2)==1`, `neg(0)==0`, `sshiftr(0x80000000,1)==0xC0000000`. |
| SC-3 | Division/remainder fatal cases are raised with the exact messages, not silently wrong. | behavioral | The harness asserts `div(x,0)` → "Division by zero.", `mod(x,0)` → "Division by zero doing remainder.", `div(0x80000000,-1)` → "Division overflow.", `mod(0x80000000,-1)` → "Division overflow doing remainder." |
| SC-4 | Shift edge cases hold: counts `< 0` or `>= 32` behave per R-6. | behavioral | The harness asserts `shiftl(a,-1)==0`, `shiftl(a,32)==0`, `ushiftr(a,32)==0`, `sshiftr(0x80000000,32)==0xFFFFFFFF`, `sshiftr(0x7FFFFFFF,32)==0`. |
| SC-5 | Masking is single-sourced: each of the 13 methods' return path invokes `mask32`; no `& 0xFFFFFFFF` literal in the family. | structural | Read `vm/ArithmeticOps.gd`; assert each method's return expression routes through `mask32`, and grep for `0xFFFFFFFF` asserting it appears only inside the `mask32` helper definition. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-5, R-7, Arithmetic family row | the seams this family conforms to | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `mask32`, `StoreTarget`, operand table, router | the machinery this family uses (masking + store + dispatch) | pending — spec filed, validation in flight |
| `exec.c` arithmetic/logic cases (`.tools/ref-terp/src/glulxe/`, lines ~100–230) | the verbatim semantics source (R-3…R-6) | satisfied — read 2026-12-30 |
| Parent `scripts/godot.sh` | the harness execution surface | satisfied — parent rig (M0) |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-5 |
| R-3 | SC-2 |
| R-4 | SC-2, SC-3 |
| R-5 | SC-2, SC-3 |
| R-6 | SC-4 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (family row, R-5/R-7) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| Arithmetic/logic opcode semantics | code | `.tools/ref-terp/src/glulxe/exec.c` (op_add…op_ushiftr cases) | read 2026-12-30 — div/mod sign handling + fatals, shift edge cases |
| Operand lists (LLS/LS) | code | `.tools/ref-terp/src/glulxe/operand.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a family that writes to `MachineState` (breaks the router's single store).
- **SC-2** — acting costs one golden-vector run; skipping it leaves the negative div/mod semantics unverified — the most likely silent-divergence spot.
- **SC-3** — acting costs four fatal-path assertions; skipping it accepts a port that returns garbage on division by zero.
- **SC-4** — acting costs four shift-edge assertions; skipping it accepts wrong shift-by->=32 behavior.
- **SC-5** — acting costs one grep; skipping it accepts re-inlined masking that drifts from the single `mask32`.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `div`/`mod` by zero | Fatal error — `div`: "Division by zero."; `mod`: "Division by zero doing remainder." |
| `div(0x80000000, -1)` / `mod(0x80000000, -1)` | Fatal — `div`: "Division overflow."; `mod`: "Division overflow doing remainder." (the unsigned-magnitude path would overflow). |
| Negative `div` operands | Truncating toward zero: `div(-7,2) == -3`, `div(7,-2) == -3`. |
| Negative `mod` operands | Sign follows the dividend: `mod(-7,2) == -1`, `mod(7,-2) == 1`. |
| Shift count `< 0` or `>= 32` | `shiftl`/`ushiftr` → 0; `sshiftr` → `0xFFFFFFFF` if sign bit set, else 0. |
| `add`/`mul` overflow 32 bits | Wrapped (masked) — `add(0xFFFFFFFF,1) == 0`. |

## 10. Completion gate

Every success criterion SC-1 through SC-5 passes before this deliverable is complete; partial completion is not permitted. SC-2 through SC-4 are the behavioral proofs (golden vectors + fatal + shift edges); SC-1/SC-5 are the structural conformance (class shape + single-sourced masking).

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
