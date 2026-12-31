## 1. Intent and Executive Summary

**Problem Statement.** The M1 call/frame family — `op_call`, `op_return`, `op_catch`, `op_throw`, `op_tailcall` (5 opcodes, 0x30–0x34) plus the call-frame and call-stub machinery (`funcs.c` `enter_function`/`leave_function`/`push_callstub`/`pop_callstub`) — has no issue-store spec or `vm/CallOps.gd` class. Function invocation is the load-bearing control structure every non-trivial story uses, and its frame layout and stub stack must be byte-exact to the reference for the transcript gates to hold.

**Root Cause / Motivation.** glulxe implements the five opcodes as thin dispatches into `funcs.c`; the developer directed a family class. The frame layout (locals-format list parsing, the two `StkW4` header fields, alignment) and the call-stub stack (saved desttype/destaddr, restored on `pop_callstub`) are the exact mechanics to port.

**Approach Chosen.** `vm/CallOps.gd` (`RefCounted`) owning the five opcode methods plus the frame/stub machinery. `enter_function` ports `funcs.c` verbatim: function-type byte check (0xC0/0xC1), locals-format-list parse with alignment and length accumulation, `frameptr`/`localsbase`/`valstackbase` setup, the two header fields (`frame size`, `locals size`), stack-overflow fatal, `pc`/`stackptr` set. `leave_function` restores the frame. `push_callstub`/`pop_callstub` port the stub stack.

**Alternatives Considered & Why Discarded.**

- Implement calls as GDScript function invocation — discarded: the Glulx frame/stub layout is the interpreter's own, not the host call stack; a host-function mapping cannot reproduce the reference's `pc`/`frameptr`/callstub behavior for save/restore and `op_throw`.
- Inline the frame code in the router — discarded: developer "not inline math"; the frame machinery is a family concern.

**Key Design Decisions.**

1. The call-stub stack lives in `MachineState` (per umbrella R-4); `CallOps` manipulates it through the state. Tradeoff: stub state is shared with the jump family's 0/1 return path (the `PerformJump` delegation), so it lives in the shared state, not the family.
2. `op_catch`/`op_throw` set `stackptr` directly (a side effect) and interact with the stub stack — ported verbatim, including `op_throw`'s profile hook no-op.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Call/frame/stub family row (5 opcodes → `vm/CallOps.gd`), dependency order item (4).

## 2. Not Included

- The jump family's 0/1 return path (`PerformJump`) — Jump/control sub-spec; it *delegates* to `leave_function`/`pop_callstub`, which this family owns.
- The accelerated-function path in `enter_function` (`accel_get_func`) — accel is skipped-moot (umbrella); the port takes the non-accelerated branch only.
- Save/restore/undo serialization of the frame/stub — M3.

## 3. Requirements

- **R-1 (SHALL):** `vm/CallOps.gd` SHALL be a `RefCounted` exposing the five opcode methods (`call`, `return`, `catch`, `throw`, `tailcall`) and the frame/stub machinery (`enter_function`, `leave_function`, `push_callstub`, `pop_callstub`). [developer "classes"; umbrella R-5 (call has a Store operand via its stub; return/throw/catch are side effects)]
- **R-2 (SHALL):** `enter_function` SHALL port `funcs.c` verbatim: reject a non-function type byte (0xC0/0xC1 required, else "Call to unknown type of function."/"Call to non-function."); parse the locals-format list (accumulating `locallen` with 4/2-byte alignment, "Illegal local type" fatal); set `frameptr`, `localsbase`, `valstackbase`; write the two `StkW4` header fields (frame size `8+2*ix`, locals size `8+2*ix+locallen`); fatal "Stack overflow in function call." when `valstackbase >= stacksize`; set `stackptr`/`pc`. [funcs.c enter_function]
- **R-3 (SHALL):** `leave_function` SHALL restore the caller frame; `push_callstub` SHALL save the dest (type + address) on the call-stub stack; `pop_callstub(returnvalue)` SHALL store the value to the saved dest via `store_operand` and pop the stub. [funcs.c]
- **R-4 (SHALL):** the opcodes SHALL compose the machinery exactly: `call` = `push_callstub(dest)` + `enter_function(addr, argc, argv)`; `return` = `leave_function()` + (`pop_callstub(value)`, or `done_executing` when the stack empties); `tailcall` = `leave_function()` + `enter_function()` (no new stub); `catch` = `push_callstub(dest)` + store `stackptr`; `throw` = set `stackptr` + `pop_callstub(value)`. [exec.c op_call/op_return/op_catch/op_throw/op_tailcall]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/CallOps.gd` is a `RefCounted` with the 5 opcode methods + the 4 machinery functions. | structural | Read the file; assert class declaration and the 9 named functions. |
| SC-2 | `enter_function` produces the reference frame layout for a known function header (type byte, locals-format list). | behavioral | A harness (parent `scripts/godot.sh`) calls `enter_function` on a fabricated function body; assert `frameptr`/`localsbase`/`valstackbase`/`stackptr`/`pc` and the two header `StkW4` fields match the hand-computed reference values. |
| SC-3 | The stub stack round-trips: `push_callstub` then `pop_callstub` stores the value to the saved dest via `store_operand`. | behavioral | The harness pushes a stub to a memory dest, pops with a value, and asserts the memory wrote via the correct dest mode. |
| SC-4 | `op_call`/`op_return`/`op_tailcall`/`op_catch`/`op_throw` compose the machinery as R-4 (a nested call → return → throw sequence restores the expected frames/stubs). | behavioral | A transcript-style test drives a small scripted call sequence and asserts `pc`/`stackptr`/frame state at each step matches the reference. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-3/R-4, Call family row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, `StoreTarget`, router | the state and store this family uses | pending — spec filed, validation in flight |
| Jump/control sub-spec (this spec set) | the 0/1 `PerformJump` return path delegates to this family's `leave_function`/`pop_callstub` | pending — filed (#20) |
| `funcs.c` + `exec.c` call cases (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |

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
| Umbrella spec (Call row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| enter_function/leave_function/stub | code | `.tools/ref-terp/src/glulxe/funcs.c` | read 2026-12-30 |
| call/return/catch/throw/tailcall dispatch | code | `.tools/ref-terp/src/glulxe/exec.c` | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing machinery function the opcodes depend on.
- **SC-2** — acting costs one frame-layout assertion; skipping it accepts a wrong locals-format parse — the most intricate arithmetic in the family.
- **SC-3** — acting costs one stub round-trip; skipping it accepts a stub stack that stores return values to the wrong dest.
- **SC-4** — acting costs one scripted call sequence; skipping it accepts a compose bug (`tailcall` creating a spurious stub, `throw` mis-setting `stackptr`).

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| Function type byte not 0xC0/0xC1 | Fatal "Call to unknown type of function." / "Call to non-function." |
| Locals-format list with illegal type | Fatal "Illegal local type in locals-format list." |
| `valstackbase >= stacksize` | Fatal "Stack overflow in function call." |
| `op_return` at the outermost frame (`stackptr == 0` after `leave_function`) | `done_executing = TRUE`. |
| `op_tailcall` | Reuses the current stub (no new `push_callstub`). |
| Accelerated function address | Skipped (accel moot) — the port takes the non-accelerated branch. |

## 10. Completion gate

Every success criterion SC-1 through SC-4 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
