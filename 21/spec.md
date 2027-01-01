## 1. Intent and Executive Summary

**Problem Statement.** The M1 call/frame family — `op_call`, `op_return`, `op_catch`, `op_throw`, `op_tailcall` (5 opcodes, 0x30–0x34) plus the two transparent accel registration opcodes (`op_accelfunc`/`op_accelparam`, 0x180–0x181 — the umbrella's accel chart row shares this class home) plus the call-frame and call-stub machinery (`funcs.c` `enter_function`/`leave_function`/`push_callstub`/`pop_callstub`) — has no issue-store spec or `vm/CallOps.gd` class. Function invocation is the load-bearing control structure every non-trivial story uses, and its frame layout and stub stack must be byte-exact to the reference for the transcript gates to hold.

**Root Cause / Motivation.** glulxe implements the five opcodes as thin dispatches into `funcs.c`; the developer directed a family class. The frame layout (locals-format list parsing, the two `StkW4` header fields, alignment) and the call-stub stack (saved desttype/destaddr, restored on `pop_callstub`) are the exact mechanics to port.

**Approach Chosen.** `vm/CallOps.gd` (`RefCounted`) owning the seven opcode methods (the five call/frame opcodes plus the two transparent accel registration opcodes) plus the frame/stub machinery. `enter_function` ports `funcs.c` verbatim: function-type byte check (0xC0/0xC1), locals-format-list parse with alignment and length accumulation, `frameptr`/`localsbase`/`valstackbase` setup, the two header fields (`frame size`, `locals offset`), stack-overflow fatal, `pc`/`stackptr` set. `leave_function` pops the current call frame (`stackptr = frameptr`). `push_callstub`/`pop_callstub` port the stub stack (the caller-frame `pc`/`frameptr` restoration is `pop_callstub`'s effect). `accelfunc`/`accelparam` are implemented transparently (native acceleration is skipped — functions always run interpreted).

**Alternatives Considered & Why Discarded.**

- Implement calls as GDScript function invocation — discarded: the Glulx frame/stub layout is the interpreter's own, not the host call stack; a host-function mapping cannot reproduce the reference's `pc`/`frameptr`/callstub behavior for save/restore and `op_throw`.
- Inline the frame code in the router — discarded: developer "not inline math"; the frame machinery is a family concern.

**Key Design Decisions.**

1. The call-stub stack lives in `MachineState` (per umbrella R-4); `CallOps` manipulates it through the state. Tradeoff: stub state is shared with the jump family's 0/1 return path (the `PerformJump` delegation), so it lives in the shared state, not the family.
2. `op_throw` sets `stackptr` directly; `op_catch` reads the current `stackptr` into its Store operand and branches — ported verbatim, including `op_throw`'s profile hook no-op. Tradeoff: verbatim-port fidelity over host-idiomatic encapsulation — the direct `stackptr` manipulation matches the reference byte-exactly at the cost of the mutation being less encapsulated.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "each family … as classes … not inline math"; "per family is better"; "proceed to spec".

Umbrella source (inform7-godot#17): Call/frame/stub family row (5 opcodes → `vm/CallOps.gd`) + the accel chart row (2 registration opcodes → the same class home, M1 transparent), dependency order item (4).

## 2. Not Included

- The jump family's 0/1 return path (`PerformJump`) — Jump/control sub-spec; it *delegates* to `leave_function`/`pop_callstub`, which this family owns.
- The accelerated-function path in `enter_function` (`accel_get_func`) — native acceleration is skipped as moot (umbrella chart); the port takes the non-accelerated branch only. The `op_accelfunc`/`op_accelparam` registration opcodes themselves ARE in this spec (R-6: transparent implementation).
- The 0x10–0x14 string/number-print restart cases inside `pop_callstub` — the String family owns the stream-restart mechanism (`stream_string`/`stream_num`); the Call family's `pop_callstub` delegates to them (the 0x11 terminator fatal is retained here and exercised by SC-3).
- `pop_arguments`'s non-zero `addr` branch (reading string-function arguments from main memory) — the String family's string-decoding path (`string.c`) is its only caller; the Call family reaches only the `addr == 0` path.
- Save/restore/undo serialization of the frame/stub — M3.

## 3. Requirements

- **R-1 (SHALL):** `vm/CallOps.gd` SHALL be a `RefCounted` exposing the seven opcode methods (`op_call` — the `op_call` method's name: GDScript forbids the bare `call` override ("The method "call()" overrides a method from native class "Object"", parse error, Godot Engine v4.8-stable `--check-only` evidence, 2026-01-01; the same evidence fixed `ret` for `op_return`, `return` being reserved —, `ret` — the `op_return` method's name: GDScript reserves `return` and rejects it at parse ("Expected function name after func", Godot Engine v4.8-stable `--check-only` evidence, 2026-01-01) —, `catch`, `throw`, `tailcall`, `accelfunc`, `accelparam`) and the frame/stub/argument machinery (`enter_function`, `leave_function`, `push_callstub`, `pop_callstub`, `pop_arguments`). Per the operand table and umbrella R-5, `call` (`LLS`) and `catch` (`SL`) carry a Store operand; `return` (`L`), `throw` (`LL`), `tailcall` (`LL`), `accelfunc` (`LL`), `accelparam` (`LL`) are side effects. [developer "classes"; umbrella R-5; operand.c lookup_operandlist]
- **R-2 (SHALL):** `enter_function` SHALL port `funcs.c` verbatim: reject a non-function type byte (0xC0/0xC1 required; 0xC0–0xDF → "Call to unknown type of function.", otherwise → "Call to non-function."); parse the locals-format list (accumulating `locallen` with 4/2-byte alignment, "Illegal local type" fatal); set `frameptr`/`localsbase`/`valstackbase`; write the two `StkW4` header fields — frame size `8+2*ix+locallen` (word at `frameptr`) and locals offset `8+2*ix` (word at `frameptr+4`); fatal "Stack overflow in function call." when `valstackbase >= stacksize`; set `stackptr`/`pc`; zero the locals (`locallen` bytes); then place the arguments — 0xC0: push `argc` args (reversed) plus the count, "Stack overflow in function arguments." fatal; 0xC1: copy args into the locals per the format (masked `&0xFFFF`/`&0xFF`, extras dropped). [funcs.c enter_function]
- **R-3 (SHALL):** `leave_function` SHALL pop the current call frame (`stackptr = frameptr`); `push_callstub` SHALL save four words — `desttype`, `destaddr`, `pc`, `frameptr` — and bump `stackptr` by 16 ("Stack overflow in callstub." fatal); `pop_callstub(returnvalue)` SHALL — after the "Stack underflow in callstub." fatal when `stackptr < 16` — pop the four words, restore `pc`/`frameptr`, recompute `valstackbase`/`localsbase`, and — for desttype 0–3 — store the value via `store_operand` (desttype 0x10–0x14 restart a string/number print via the String family; 0x11 is the "String-terminator call stub" fatal). [funcs.c push_callstub/pop_callstub]
- **R-4 (SHALL):** the opcodes SHALL compose the machinery exactly: `call` = `pop_arguments(argc, 0)` + `push_callstub(dest)` + `enter_function(addr, argc, argv)`; `return` = `leave_function()` + (`pop_callstub(value)`, or `done_executing` when the stack empties); `tailcall` = `pop_arguments(argc, 0)` + `leave_function()` + `enter_function()` (no new stub); `catch` = `push_callstub(dest)` + store `stackptr` to its Store operand + branch to `inst[1].value` (the shared `PerformJump` branch `pc = pc + value - 2`); `throw` = set `stackptr` + `pop_callstub(value)`. [exec.c op_call/op_return/op_catch/op_throw/op_tailcall]
- **R-5 (SHALL):** `pop_arguments(count, 0)` SHALL pop `count` arguments off the value stack (`stackptr -= 4*count`, "Stack underflow in arguments." fatal when `stackptr < valstackbase+4*count`, arguments read in reverse); `count & 0x80000000` SHALL raise "Argument count is negative". [vm.c pop_arguments; exec.c op_call/op_tailcall invoke it with addr 0]
- **R-6 (SHALL):** `accelfunc`/`accelparam` SHALL be implemented transparently (native acceleration is skipped — every function call runs interpreted): `accelfunc` SHALL validate the function type byte at the address (`Mem1(addr)` must be 0xC0 or 0xC1, else fatal "Attempt to accelerate non-function.") and then register nothing (no acceleration entry is ever created — matching `accel_set_func`'s unknown-index `return` path but extended to every index, since no native functions are registered); `accelparam` SHALL store its `(index, val)` pairs host-side (`accel_set_param`'s param slots), never consulted since nothing accelerates. [accel.c accel_set_func (line 123: fatal at 133, unknown-index return)/accel_set_param (line 171); exec.c op_accelfunc/op_accelparam]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `vm/CallOps.gd` is a `RefCounted` with the 7 opcode methods + the 5 machinery functions (`enter_function`, `leave_function`, `push_callstub`, `pop_callstub`, `pop_arguments`). | structural | Read the file; assert class declaration and the 12 named functions. |
| SC-2 | `enter_function` produces the reference frame layout (header fields, locals zeroing, argument placement) for known function headers, and the fatal paths raise their named fatals. | behavioral | A harness (parent `scripts/godot.sh`) calls `enter_function` on fabricated 0xC0 and 0xC1 function bodies and asserts `frameptr`/`localsbase`/`valstackbase`/`stackptr`/`pc`, the two header `StkW4` fields (frame size at `frameptr`, locals offset at `frameptr+4`), zeroed locals, and the pushed (0xC0) or copied (0xC1) arguments; separately asserts a 0xC8 type byte → "Call to unknown type of function.", a non-function byte → "Call to non-function.", an illegal local type → "Illegal local type in locals-format list.", `valstackbase >= stacksize` → "Stack overflow in function call.", and a 0xC0 call with `stackptr+4*(argc+1) >= stacksize` → "Stack overflow in function arguments." |
| SC-3 | The stub stack round-trips: `push_callstub` saves `desttype`/`destaddr`/`pc`/`frameptr`; `pop_callstub` restores `pc`/`frameptr`, recomputes `valstackbase`/`localsbase`, and stores the value to the saved dest via `store_operand`. | behavioral | The harness pushes a stub from a known `pc`/`frameptr`, pops with a value, and asserts `pc`/`frameptr` restored, `valstackbase`/`localsbase` recomputed, and the memory wrote via the correct dest mode; separately asserts `pop_callstub` with `stackptr < 16` → "Stack underflow in callstub.", `push_callstub` with `stackptr+16 > stacksize` → "Stack overflow in callstub.", and `pop_callstub` with desttype `0x11` → "String-terminator call stub at end of function call." |
| SC-4 | `op_call`/`op_return`/`op_tailcall`/`op_catch`/`op_throw` compose the machinery as R-4 (a nested call → return → throw sequence restores the expected frames/stubs, and `catch` branches over the try block). | behavioral | A transcript-style test drives a small scripted call sequence and asserts `pc`/`stackptr`/frame state at each step matches the reference, including `stackptr` reduced by `4*argc` after `pop_arguments` before `enter_function`, and `catch`'s branch to `inst[1].value`; separately asserts `pop_arguments` with `stackptr < valstackbase+4*count` → "Stack underflow in arguments." and `count & 0x80000000` → "Argument count is negative". |
| SC-5 | `accelfunc`/`accelparam` are transparent: `accelfunc`'s type-check fatal fires on a non-function address; no acceleration entry is ever created (a later `enter_function` of the same address runs interpreted); `accelparam` stores its params host-side. | behavioral | The harness drives `accelfunc` on a fabricated non-function address (asserts "Attempt to accelerate non-function."), on a valid function address (asserts no entry — the address runs interpreted thereafter), and `accelparam` with a known index/value and asserts the stored param. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-3/R-4, Call family row + accel chart row | seams + family assignment | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — `MachineState`, `StoreTarget`, router | the state and store this family uses | pending — spec filed, validation in flight |
| Jump/control sub-spec (this spec set) | the 0/1 `PerformJump` return path delegates to this family's `leave_function`/`pop_callstub` | pending — filed (#20) |
| `funcs.c` + `exec.c` call cases (`.tools/ref-terp/src/glulxe/`) | verbatim semantics source | satisfied — read 2026-12-30 |
| `accel.c` accel_set_func/accel_set_param, `exec.c` op_accelfunc/op_accelparam, `operand.c` list_LL (`.tools/ref-terp/src/glulxe/`) | the transparent accel opcode semantics (R-6) | satisfied — read 2026-12-30 |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-3 |
| R-4 | SC-4 |
| R-5 | SC-4 |
| R-6 | SC-5 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (Call row) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| enter_function/leave_function/stub | code | `.tools/ref-terp/src/glulxe/funcs.c` | read 2026-12-30 |
| pop_arguments | code | `.tools/ref-terp/src/glulxe/vm.c` (lines 260–328) | read 2026-12-30 — stack pop + reverse read, underflow/negative-count fatals |
| call/return/catch/throw/tailcall dispatch | code | `.tools/ref-terp/src/glulxe/exec.c` | read 2026-12-30 |
| op_accelfunc/op_accelparam + accel_set_func/accel_set_param | code | `.tools/ref-terp/src/glulxe/accel.c` (line 123 / line 171), `exec.c` (lines 807–810), `operand.c` (lines 244–246, `list_LL`) | read 2026-12-30 — type-byte fatal before registration ("Attempt to accelerate non-function."), unknown-index return (no entry), param slots stored host-side |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing machinery function the opcodes depend on.
- **SC-2** — acting costs one frame-layout assertion; skipping it accepts a wrong locals-format parse — the most intricate arithmetic in the family.
- **SC-3** — acting costs one stub round-trip; skipping it accepts a stub stack that stores return values to the wrong dest.
- **SC-4** — acting costs one scripted call sequence; skipping it accepts a compose bug (`tailcall` creating a spurious stub, `throw` mis-setting `stackptr`).
- **SC-5** — acting costs one accel harness; skipping it accepts a story fataling on `@accelfunc` (missing type-check) or the acceleration path silently erroring instead of running interpreted.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| Function type byte not 0xC0/0xC1 | Fatal "Call to unknown type of function." / "Call to non-function." |
| Locals-format list with illegal type | Fatal "Illegal local type in locals-format list." |
| `valstackbase >= stacksize` | Fatal "Stack overflow in function call." |
| 0xC0 argument push with `stackptr+4*(argc+1) >= stacksize` | Fatal "Stack overflow in function arguments." |
| `push_callstub` with `stackptr+16 > stacksize` / `pop_callstub` with `stackptr < 16` | Fatal "Stack overflow in callstub." / "Stack underflow in callstub." |
| `pop_callstub` desttype `0x11` | Fatal "String-terminator call stub at end of function call." |
| `pop_arguments` with `stackptr < valstackbase+4*count` / `count & 0x80000000` | Fatal "Stack underflow in arguments." / "Argument count is negative". |
| `op_return` at the outermost frame (`stackptr == 0` after `leave_function`) | `done_executing = TRUE`. |
| `op_tailcall` | Reuses the current stub (no new `push_callstub`). |
| Accelerated function address | Native acceleration is skipped — `enter_function` takes the non-accelerated branch; the function runs interpreted. |
| `op_accelfunc` on a non-function address | Fatal "Attempt to accelerate non-function." (the type-byte check runs before any registration). |
| `op_accelfunc` on a known function id | No entry is created; the function always runs interpreted (acceleration is skipped as moot). |
| `op_accelparam` | Params stored host-side (`accel_set_param`'s slots), never consulted. |

## 10. Completion gate

Every success criterion SC-1 through SC-5 passes before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
