## 1. Intent and Executive Summary

**Problem Statement.** The M1 jump/control family — `op_jump`, `op_jz`, `op_jnz`, `op_jeq`, `op_jne`, `op_jlt`, `op_jge`, `op_jgt`, `op_jle`, `op_jltu`, `op_jgeu`, `op_jgtu`, `op_jleu`, `op_jumpabs` (14 opcodes, 0x20, 0x22–0x2D, 0x104) — has no issue-store spec or `vm/ControlFlowOps.gd` class. These opcodes own the signed-vs-unsigned comparison split and the branch/return mechanic every story's control flow depends on.

**Root Cause / Motivation.** glulxe implements the jumps inline in `exec.c` with a shared `PerformJump` label; the developer directed a family class, not inline math. The signed (`jlt`…`jle`) vs unsigned (`jltu`…`jleu`) comparison split (landmine #1) and the `pc + offset - 2` branch arithmetic plus the 0/1 function-return convention are the exact semantics the port must match.

**Approach Chosen.** `vm/ControlFlowOps.gd` (`RefCounted`) with one method per opcode. Each method computes its condition and, when taken, applies the shared `PerformJump` effect in place — setting `MachineState.pc = pc + offset - 2`, or the 0/1 function-return signal (delegating `leave_function`/`pop_callstub`). Signed comparisons use signed 32-bit; the `_u` variants use unsigned 32-bit. The 0/1 return delegation surface is delivered in this issue's scope — the minimal funcs.c return path (`leave_function`, `pop_callstub`) ports into the funcs.c port's charted class home `vm/CallOps.gd` (umbrella Call/frame row home), because this family precedes the Call/frame sub-spec in the umbrella's dependency order and R-4's return behavior is unobservable without it (R-4).

**Alternatives Considered & Why Discarded.**

- Inline the jumps in the router — discarded: developer "not inline math … like the legacy C"; the family class isolates the signed/unsigned split.
- Fold `op_jumpabs` into the gestalt/memsize range (its numeric neighborhood) — discarded: it is a jump, grouped with control flow (umbrella chart).

**Key Design Decisions.**

1. The jump methods mutate `MachineState` in place (umbrella R-5: a no-Store-operand opcode mutates in place), rather than returning a boolean for the router to act on. Tradeoff: the comparison-and-effect live together in one method, matching the reference's shared `PerformJump` label.
2. Signed vs unsigned is explicit per opcode: `jlt`/`jge`/`jgt`/`jle` compare signed, `jltu`/`jgeu`/`jgtu`/`jleu` compare unsigned. Tradeoff: no host-language integer comparison silently re-interprets the operands.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes and to not use inline math … like the legacy C"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Jump/control family row (14 opcodes → `vm/ControlFlowOps.gd`), dependency order item (3).

## 2. Not Included

- `op_call`/`op_return`/`op_catch`/`op_throw`/`op_tailcall` — the Call/frame family, own sub-spec. The minimal 0/1 return path this issue requires — `leave_function`/`pop_callstub` — is delivered here (R-4); the rest of the funcs.c machinery (call frames, `enter_function`, `push_callstub`, the five call opcodes) stays with that sub-spec.
- The string-stream restart arms of `pop_callstub` (desttype `0x10`/`0x12`/`0x13`/`0x14`) — the string family's stream restarts (`stream_string`/`stream_num`); unreachable in this issue's port (no currently-ported construct pushes such a stub) and surfaced as fatal until the string family lands (R-4).
- The arithmetic and comparison *values* used by `jeq`/`jlt` — the arithmetic family.
- Float/double jumps (`op_jfeq`…`op_jdisinf`) — deferred M7.

## 3. Requirements

- **R-1 (SHALL):** `vm/ControlFlowOps.gd` SHALL be a `RefCounted` class exposing one method per opcode; each SHALL apply the branch effect in place — setting `MachineState.pc` for a branch, or delegating to `leave_function`/`pop_callstub` for the 0/1 return — mutating `MachineState` per umbrella R-5 (a no-Store-operand opcode mutates in place). [developer "classes … not inline math"; umbrella R-5; exec.c PerformJump]
- **R-2 (SHALL):** `jeq`/`jne` SHALL test `==`/`!=`; `jz`/`jnz` SHALL test `== 0`/`!= 0`; `jlt`/`jge`/`jgt`/`jle` SHALL test the signed comparisons `<`/`>=`/`>`/`<=`; `jltu`/`jgeu`/`jgtu`/`jleu` SHALL test the unsigned comparisons. [exec.c jump cases; landmine #1 signed/unsigned split]
- **R-3 (SHALL):** `jump` and `jumpabs` SHALL branch unconditionally. [exec.c op_jump/op_jumpabs]
- **R-4 (SHALL):** The branch effect SHALL follow the shared `PerformJump` semantics: offset `0` or `1` is a function return (`leave_function`, then `pop_callstub(offset)` if the stack is non-empty; `done_executing` if the stack empties); any other offset sets `pc = pc + offset - 2`. The 0/1 return delegation surface SHALL be delivered in this issue's scope in `vm/CallOps.gd` — the funcs.c port's charted class home — ported verbatim for the non-string arms: the 16-byte stub pop with stack-plane reads (`desttype`@+0, `destaddr`@+4, `newpc`@+8, `newframeptr`@+12), the `pc`/`frameptr` restore, the `valstackbase`/`localsbase` recompute from the restored frame, the stack-underflow fatal (`Stack underflow in callstub.`, stackptr < 16), the `0x11` fatal with its exact reference string, the default-arm store through `store_operand` (`desttype`, `destaddr`, `returnvalue`); the string-restart arms (`0x10`/`0x12`/`0x13`/`0x14`) surface fatal naming the pending string family (Not-Included). [exec.c PerformJump; funcs.c leave_function/pop_callstub]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/ControlFlowOps.gd` is a `RefCounted` with 14 named methods that mutate `MachineState` in place (no boolean-return contract). | structural | Read the file; assert class declaration, 14 method names, and that each applies the branch effect in place. |
| SC-2 | The full signed/unsigned comparison set holds: `jlt`/`jge`/`jgt`/`jle` (signed) and `jltu`/`jgeu`/`jgtu`/`jleu` (unsigned) each compare correctly — `jlt(-1,0)` taken but `jltu(-1,0)` not (unsigned `0xFFFFFFFF > 0`). | behavioral | A golden-vector harness (parent `scripts/godot.sh`) asserts each of the eight comparison opcodes on both a taken and a not-taken path, with explicit pairs: `jlt(-1,0)` taken / `jlt(0,-1)` not; `jge(0,-1)` taken / `jge(-1,0)` not; `jgt(0,-1)` taken / `jgt(-1,0)` not; `jle(-1,0)` taken / `jle(0,-1)` not; `jltu(0,0xFFFFFFFF)` taken / `jltu(0xFFFFFFFF,0)` not; `jgeu(0xFFFFFFFF,0)` taken / `jgeu(0,0xFFFFFFFF)` not; `jgtu(0xFFFFFFFF,0)` taken / `jgtu(0,0xFFFFFFFF)` not; `jleu(0,0xFFFFFFFF)` taken / `jleu(0xFFFFFFFF,0)` not; plus the sign-boundary pair in both directions for each family: `jlt(0x80000000,1)` taken (signed −2^31 < 1) / `jlt(1,0x80000000)` not; `jge(1,0x80000000)` taken; `jge(0x80000000,1)` not; `jgt(1,0x80000000)` taken; `jgt(0x80000000,1)` not; `jle(0x80000000,1)` taken; `jle(1,0x80000000)` not; `jltu(1,0x80000000)` taken / `jltu(0x80000000,1)` not; `jgeu(0x80000000,1)` taken; `jgeu(1,0x80000000)` not; `jgtu(0x80000000,1)` taken; `jgtu(1,0x80000000)` not; `jleu(1,0x80000000)` taken; `jleu(0x80000000,1)` not. |
| SC-3 | The branch arithmetic matches `pc + offset - 2` and the 0/1 return convention, including the empty-stack case. | behavioral | The harness asserts offset `5` → `pc+3`, offset `0` → `leave_function` (`stackptr = frameptr`) then `pop_callstub`, offset `1` → `pop_callstub(1)`, and offset `0`/`1` with an empty call stack → `done_executing` (no `pop_callstub`). The non-empty-stack cases fabricate the 16-byte stub (SC-5's stated fabrication — `push_callstub` is Not-Included) plus the stub's own fabricated `pop_callstub` return value (offset or 1) on the stack plane. |
| SC-4 | The equality/zero comparisons and the unconditional/absolute jumps hold: `jeq`/`jne` test `==`/`!=`, `jz`/`jnz` test `== 0`/`!= 0`, `jump` branches unconditionally, and `jumpabs` sets `pc = value` (no `-2` adjustment). | behavioral | The harness asserts `jeq(a,a)` taken / `jeq(a,b)` not, `jne(a,b)` taken / `jne(a,a)` not, `jz(0)` taken / `jz(nonzero)` not, `jnz(0)` not / `jnz(nonzero)` taken; `jump(offset)` sets `pc = pc + offset - 2`; `jumpabs(addr)` sets `pc = addr` exactly. |
| SC-5 | The `pop_callstub` delegation surface holds verbatim for the non-string arms: the 16-byte stub is consumed field-exactly (`desttype`@+0, `destaddr`@+4, `newpc`@+8, `newframeptr`@+12), `pc`/`frameptr` restore from the stub's fields, `valstackbase`/`localsbase` recompute from the restored frame (`frameptr + Stk4(frameptr)`, `frameptr + Stk4(frameptr+4)`), the stack-underflow guard, the default-arm return value stored through `store_operand`, and every fatal path raises exactly one fatal. | behavioral | The harness fabricates VM state directly on the `MachineState` stack plane — the stated fabrication route (`push_callstub` is Not-Included; §2 records nothing currently ported pushes a stub): it writes a 16-byte stub (desttype `1`, destaddr for a main-memory destination, newpc target, newframeptr of a fabricated frame whose first two words make the recompute observable) and asserts: `stackptr < 16` underflow → fatal `Stack underflow in callstub.`; a default-desttype stub → `pc`/`frameptr` equal the stub's fields, `valstackbase`/`localsbase` match the recompute, and the return value lands at the stub's destination through `store_operand`; a `0x11` desttype → fatal `String-terminator call stub at end of function call.`; string-arm desttypes (`0x10`/`0x12`/`0x13`/`0x14`) → one fatal raised naming the pending string family. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-3, Jump family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — router, `MachineState` | the branch-effect application surface | pending — spec filed, validation in flight |
| Call/frame sub-spec (this spec set) — full funcs.c machinery (call frames, `enter_function`/`push_callstub`, the five call opcodes) | builds on the minimal 0/1 return path this issue delivers (`vm/CallOps.gd`, R-4) | pending — authored next in dependency order |
| `exec.c` jump cases + `PerformJump` (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |
| `funcs.c` `leave_function`/`pop_callstub` (`.tools/ref-terp/src/glulxe/`) | the R-4 delegation surface's verbatim port source | read 2026-12-31 (re-read this session for the R-4 amendment) |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2, SC-4 |
| R-3 | SC-4 |
| R-4 | SC-3, SC-5 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Jump row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| Jump opcode semantics | code | `.tools/ref-terp/src/glulxe/exec.c` (op_jump…op_jleu, PerformJump) | read 2026-12-30 |
| Call-stub return mechanics | code | `.tools/ref-terp/src/glulxe/funcs.c` (leave_function, push_callstub, pop_callstub) | read 2026-12-31 |
| Port notes landmine #1 (signed/unsigned split) | repo doc | `docs/spec/glulxe-port-notes.md` | read 2026-12-30 |
| Operand lists (L/LL/LLL) | code | `.tools/ref-terp/src/glulxe/operand.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a jump family that returns a boolean instead of applying the branch effect in place, breaking the umbrella R-5 mutate-in-place contract.
- **SC-2** — acting costs one signed/unsigned assertion set; skipping it accepts silent sign misinterpretation — the most common integer-port divergence.
- **SC-3** — acting costs three branch-effect assertions; skipping it accepts wrong `pc` arithmetic or a return path that corrupts the call stack.
- **SC-5** — acting costs one fabricated-stub assertion set; skipping it accepts a `pop_callstub` port with swapped field offsets, a missing register restore or base recompute, a silently dropped underflow/`0x11` fatal, or a lost default-arm return value.
- **SC-4** — acting costs a few comparison/branch assertions; skipping it accepts an untested equality/zero comparison or an `op_jumpabs` that applies the `-2` adjustment it must not.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `jlt(-1, 0)` | Taken (signed `-1 < 0`). |
| `jltu(-1, 0)` | Not taken (unsigned `0xFFFFFFFF > 0`). |
| Jump offset `0` or `1` | Function return via `leave_function` + `pop_callstub`; empty stack sets `done_executing`. |
| Jump offset `5` | `pc = pc + 3` (the `-2` instruction-length adjustment). |
| `jumpabs` target | Absolute (not `pc`-relative) branch — handled by the router's absolute form. |

## 10. Completion gate

Every success criterion SC-1 through SC-5 passes before this deliverable is complete; partial completion is not permitted. SC-2 proves the signed/unsigned split; SC-3 proves the branch/return mechanic; SC-4 proves the equality/zero comparisons and the unconditional/absolute jumps; SC-5 proves the `pop_callstub` verbatim port surface; SC-1 proves the class shape.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
