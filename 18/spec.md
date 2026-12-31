## 1. Intent and Executive Summary

**Problem Statement.** The M1 composition architecture recorded in the umbrella spec (inform7-godot#17) needs its shared foundation before any opcode family can be implemented: the VM state scalars currently live as members of `GlulxeVM` (the "global state → one class" containment shape), `store_operand` (the four dest modes) has no home, the operand table (`operand.c` `lookup_operandlist`) is unported, the dispatch loop is not yet a thin router, and `op_random`/`op_setrandom` are not wired to the delivered `GlulxRNG` engine (inform7-godot#11).

**Root Cause / Motivation.** The existing `vm/GlulxeVM.gd` scaffold was built for M0 (header parse/load_story) as a single class holding both state and behavior. The developer's composition-shape direction (umbrella R-3/R-4/R-5/R-6/R-7) requires that shape to be refactored into the composition form — a thin mutable `MachineState`, a single `StoreTarget` collaborator, a ported operand table, and a decode → fetch → dispatch → store router — before any family lands. Nothing here re-invents the RNG or M0 work; it re-homes and wires what already exists.

**Approach Chosen.** Refactor `vm/GlulxeVM.gd` in place: (1) move the VM state scalars (and the stack and call-stub stack) into a new `vm/MachineState.gd` (`RefCounted`, no methods, no `GlulxeVM` back-reference); (2) add `vm/StoreTarget.gd` porting `store_operand`/`store_operand_s`/`store_operand_b` verbatim from `operand.c` (dest modes 0=discard, 1=main memory, 2=locals, 3=push); (3) port `lookup_operandlist` as the operand table the router consults; (4) make `_execute_loop` the thin router (decode → fetch operands → dispatch to family → apply `store_operand`); (5) wire `op_random`/`op_setrandom` to `GlulxRNG`. The `mask32` helper is established here (one place), per umbrella R-7.

**Alternatives Considered & Why Discarded.**

- Keep state scalars on `GlulxeVM` (the containment shape) — discarded: umbrella R-4 mandates a thin mutable `MachineState`; the developer chose the composition shape and rejected injecting `GlulxeVM` into families.
- Put `store_operand` as a method on `GlulxeVM` or on `MachineState` — discarded: umbrella R-6 mandates a single `StoreTarget` collaborator, and `MachineState` is behavior-free (umbrella R-4).
- Hand-code the value/side-effect split per opcode — discarded: umbrella R-5 mandates the ported operand table declare it.
- Re-implement the RNG engine for `op_random` — discarded: inform7-godot#11 already delivered `GlulxRNG` with golden vectors; this unit only wires it.

**Key Design Decisions.**

1. `MachineState` is a behavior-free `RefCounted` data record — the registers, stack, call-stub stack, and a `GlulxMemory` reference — mutated in place by families; it holds no methods and no `GlulxeVM` reference. Tradeoff: a "thin mutable state object" (umbrella R-4) trades a little ceremony for testability (a fabricated `MachineState` is cheap to build).
2. `StoreTarget` is the single `store_operand` implementation; dest modes are ported verbatim so a store to locals, memory, or the stack is bit-exact to the reference. Tradeoff: a small collaborator object instead of a `GlulxeVM` method — the DRY/correctness win (landmine #8) justifies it.
3. The operand table is a direct port of `lookup_operandlist` — the single source of truth for operand counts, Load/Store modeforms, and the value/side-effect split. Tradeoff: a 150-row table, but it removes all per-opcode hand-coding.
4. The router owns decode/fetch/store; families receive fetched operands (and `MachineState` where they mutate) and return values for Store-operand opcodes. Tradeoff: the router is the one mutation orchestrator.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session; full set in inform7-godot#17):

- "use the composition shape = good form per your analysis and recommendation"
- "item 2, collaborator seems more testable and reliable"
- "I prefer a thinner MachineState/ExecutionContext class value object (testability, etc)"
- "this reads like mutability is better for a VM composition class internals?"
- "proceed to spec"

Umbrella source (inform7-godot#17): R-3 (composition shape + router contract decode → fetch → dispatch → store), R-4 (thin mutable MachineState), R-5 (value/side-effect split declared by the operand table), R-6 (single `StoreTarget`, four dest modes), R-7 (single `mask32`).

## 2. Not Included

- The opcode implementations themselves — the family sub-specs own each family's arithmetic/jump/call/load/store/etc.; this unit provides only the shared machinery and wiring.
- The RNG engine (`xoshiro128**` + SplitMix32) — delivered inform7-godot#11; only `op_random`/`op_setrandom` dispatch wiring is in scope.
- M0 `load_story` header parse/image/checksum logic — re-homed, not re-specified (R-6 preserves it).
- The Glk shim surface — the Integration sub-spec owns the minimal `put_char`/`select`/`exit` slice.
- Save/restore/undo, float/double — M3 / deferred-M7 (umbrella chart); native acceleration — moot (skipped; the `op_accelfunc`/`op_accelparam` opcodes are implemented transparently by the Call family, inform7-godot#21).

## 3. Requirements

- **R-1 (SHALL):** `vm/MachineState.gd` SHALL be a `RefCounted` data record holding the VM registers (`pc`, `prevpc`, `stackptr`, `frameptr`, `valstackbase`, `localsbase`, `endmem`, `ramstart`, `endgamefile`, `stacksize`, `stringtable`, `protectstart`, `protectend`, `origendmem`), the stack, the call-stub stack, and a `GlulxMemory` reference; it SHALL hold no methods and SHALL NOT hold a `GlulxeVM` reference. [umbrella R-4; developer "thinner MachineState"]
- **R-2 (SHALL):** `vm/StoreTarget.gd` SHALL port `store_operand`/`store_operand_s`/`store_operand_b` verbatim from `operand.c`: dest mode 0 discards, 1 writes main memory (`MemW4`), 2 writes locals (`StkW4` at `localsbase + destaddr`), 3 pushes to the stack (`StkW4` at `stackptr`, `stackptr += 4`, stack-overflow fatal); `_s` masks `storeval & 0xFFFF` (writes `W2`), `_b` masks `& 0xFF` (writes `W1`). It SHALL be the only `store_operand` implementation. [umbrella R-6, R-5; developer "collaborator seems more testable and reliable"]
- **R-3 (SHALL):** The operand table SHALL port `operand.c` `lookup_operandlist` exactly — each of the 150 opcodes maps to its operand list (operand count and per-operand Load/Store modeform), matching the C source for every opcode, including the float/double rows under their `FLOAT_SUPPORT`/`DOUBLE_SUPPORT` guards. [umbrella R-5]
- **R-4 (SHALL):** `GlulxeVM`'s execution loop SHALL be the thin router implementing decode → fetch operands (via the operand table) → dispatch to the family → apply `store_operand` for Store-operand opcodes; it SHALL NOT contain inline opcode math. [umbrella R-3]
- **R-5 (SHALL):** `op_random` SHALL dispatch to `GlulxRNG.next_u32()` (the raw draw) and apply the reference's range reduction — range `0` returns the raw draw, range `>= 1` returns `draw % range`, negative range returns `-(draw % -range)` — and `op_setrandom` SHALL dispatch to `GlulxRNG.set_seed()`; seeded runs SHALL remain sequence-identical to the reference (inform7-godot#11's golden vectors); no RNG logic SHALL be re-implemented here. [umbrella chart "RNG wiring"; inform7-godot#11; exec.c op_random]
- **R-6 (SHALL NOT):** the refactor SHALL NOT change `load_story` (M0 #8) or `GlulxMemory` (big-endian read/write) behavior — those move home without re-specification, and their M0 acceptance still holds after this unit. [developer: composition refactor, not a rewrite]
- **R-7 (SHALL):** 32-bit masking SHALL be centralized in one `mask32` helper (established here), used by every family thereafter; no family SHALL re-inline `& 0xFFFFFFFF`. [umbrella R-7]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/MachineState.gd` is a `RefCounted` holding the named registers + stack + call-stub stack + `GlulxMemory` ref, with no methods and no `GlulxeVM` reference. | structural | Read `vm/MachineState.gd`; assert the class declaration, the field set, and the absence of any method definition or `GlulxeVM` reference. |
| SC-2 | `StoreTarget.store_operand` writes each dest mode exactly as `operand.c`: discard = no-op, memory = `MemW4` at addr, locals = `StkW4` at `localsbase+addr`, push = `StkW4` at `stackptr` then `stackptr += 4`. | behavioral | A GDScript unit test (parent `scripts/godot.sh`) drives each desttype 0–3 with known `storeval`/`destaddr` against a fabricated `MachineState` and asserts the resulting memory/stack bytes and `stackptr`. |
| SC-3 | `StoreTarget.store_operand_s` masks to 16-bit and `store_operand_b` to 8-bit before writing (and `_s` mode 3 still pushes 4 bytes). | behavioral | The same unit test asserts `store_operand_s(3, 0, 0x1FFFF)` pushes `0xFFFF` and `store_operand_b(1, addr, 0x1FF)` writes `0xFF`. |
| SC-4 | The operand table matches `operand.c` `lookup_operandlist` for all 150 opcodes. | structural | An exhaustive golden table generated from `operand.c` (all 150 opcode → operand-list rows: count + per-operand Load/Store modeform) is compared programmatically against the ported table; assert zero divergence. |
| SC-5 | The router decodes a synthetic instruction and dispatches to the correct family with correctly fetched operands. | behavioral | Feed a fabricated instruction stream (e.g. `op_add` L,L,S) through the router with a stub family; assert the family method received the two fetched Load values and that the returned value was `store_operand`-ed to the Store operand. |
| SC-6 | `op_random`/`op_setrandom` dispatch to `GlulxRNG` and reproduce the reference sequence. | behavioral | Drive `op_setrandom(seed)` then `op_random(0)` (range 0 → raw draw) through the router; assert the raw-draw sequence matches inform7-godot#11's `next_u32()` golden vector for that seed (e.g. seed `1` → `443636e7 …`); separately assert `op_random(5)` returns `draw % 5` and `op_random(-5)` returns `-(draw % 5)`. |
| SC-7 | `load_story` (M0) and `GlulxMemory` behavior are unchanged by the refactor. | behavioral | Re-run the M0 #8 acceptance (headless `load_story` + header dump vs `glulxdump`) after this unit; assert zero divergence. |
| SC-8 | 32-bit masking is single-sourced: the `mask32` helper exists once, and no file (router or family) re-inlines `& 0xFFFFFFFF`. | structural | Grep `vm/` for `0xFFFFFFFF`; assert it appears only inside the `mask32` helper definition. |
| SC-9 | The router contains no inline opcode math: its decode/fetch/dispatch/store loop holds no opcode arithmetic/logic. | structural | Read the router (in `vm/GlulxeVM.gd`); assert the loop delegates to families and contains no inline opcode computation. |
| SC-10 | The `op_random`/`op_setrandom` dispatch delegates to `GlulxRNG.next_u32()`/`set_seed()` and contains no inline RNG math (xoshiro128**/SplitMix32). | structural | Read the dispatch code (router in `vm/GlulxeVM.gd`); assert it calls `GlulxRNG.next_u32()`/`set_seed()` and contains no RNG algorithm inline. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-3/R-4/R-5/R-6/R-7 | the seams this unit realizes | satisfied — validated PASS 2026-12-30 |
| `operand.c` `store_operand`/`lookup_operandlist` (`.tools/ref-terp/src/glulxe/`) | the verbatim port source (R-2, R-3) | satisfied — read 2026-12-30 |
| inform7-godot#11 — `vm/GlulxRNG.gd` + `docs/spec/glulx-rng.md` golden vectors | the delivered RNG engine this unit wires (R-5, SC-6) | satisfied — closed, delivered |
| `vm/GlulxeVM.gd`, `vm/GlulxMemory.gd` (this repo) | the scaffold refactored in place (R-1, R-6) | satisfied — present at trunk `5858bd3` |
| Parent `scripts/godot.sh` | the execution surface for the unit tests and M0 re-check | satisfied — parent rig (M0) |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2, SC-3 |
| R-3 | SC-4 |
| R-4 | SC-5, SC-9 |
| R-5 | SC-6, SC-10 |
| R-6 | SC-7 |
| R-7 | SC-8 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 — R-3…R-7 seams |
| store_operand + dest modes | code | `.tools/ref-terp/src/glulxe/operand.c` (lines 601–710) | read 2026-12-30 — four dest modes, `_s`/`_b` masking |
| lookup_operandlist | code | `.tools/ref-terp/src/glulxe/operand.c` (lines 72–330) | read 2026-12-30 — 150-opcode operand lists |
| `op_random`/`op_setrandom` dispatch | code | `.tools/ref-terp/src/glulxe/exec.c` (lines 663–674) | read 2026-12-30 — range reduction (0 → raw draw, ≥1 → `% range`, negative → `-(% -range)`) |
| RNG golden vectors | repo doc | `docs/spec/glulx-rng.md` §6 (this repo) | read 2026-12-30 — seed 1 → `443636e7 …` |
| Existing scaffold | code | `vm/GlulxeVM.gd`, `vm/GlulxMemory.gd`, `vm/GlulxRNG.gd` (this repo) | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a `MachineState` that holds methods or a `GlulxeVM` back-reference, re-introducing the singleton the composition shape rejects.
- **SC-2/SC-3** — acting costs one small GDScript unit test; skipping it leaves dest-mode writing unverified — the single most shared, correctness-critical operation (landmine #8), so a bug here propagates to every family.
- **SC-4** — acting costs one table-to-source comparison; skipping it risks a mis-ported operand list that silently breaks operand fetch and the value/side-effect split for a family.
- **SC-5** — acting costs one synthetic-instruction test; skipping it leaves the router's decode/fetch/dispatch unverified — the seam every family's dispatch depends on.
- **SC-6** — acting costs one seeded sequence assertion; skipping it leaves the RNG wiring unverified against the reference.
- **SC-7** — acting costs one M0 re-run; skipping it risks the refactor silently breaking `load_story`/memory.
- **SC-8** — acting costs one grep; skipping it accepts re-inlined masking drifting from the single `mask32`.
- **SC-9** — acting costs reading the router; skipping it accepts a router that re-inlines opcode math and defeats the composition shape.
- **SC-10** — acting costs reading the RNG dispatch; skipping it accepts an inline RNG re-implementation, diverging from the delivered `GlulxRNG` and breaking seeded-sequence parity.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| `store_operand` stack overflow (mode 3 with `stackptr+4 > stacksize`) | Fatal error "Stack overflow in store operand." — ported verbatim, not silently truncated. |
| `store_operand` unknown desttype (>3) | Fatal error "Unknown destination type in store operand." |
| `store_operand_s` mode 3 | Masks to 16-bit but pushes a 4-byte value (reference behavior, not 2-byte). |
| `op_setrandom(0)` | `GlulxRNG.set_seed(0)` native-entropy branch (inform7-godot#11) — the wiring passes the seed through, never "fixes" it toward determinism. |
| Operand table float/double rows | Ported under the same `FLOAT_SUPPORT`/`DOUBLE_SUPPORT` guards as `operand.c`, so the table matches the deferred families' opcodes without implementing them. |

## 10. Completion gate

Every success criterion SC-1 through SC-10 passes before this deliverable is complete; partial completion is not permitted. SC-1/SC-4/SC-8/SC-9/SC-10 (MachineState shape, exhaustive operand table, single `mask32`, no inline router math, RNG delegation) are the structural foundations; SC-2/SC-3/SC-5/SC-6 (store, router, RNG wiring) are the behavioral proofs; SC-7 confirms the refactor preserved the M0 work.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
