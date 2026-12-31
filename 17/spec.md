## 1. Intent and Executive Summary

**Problem Statement.** Roadmap milestone M1 ("Core VM, headless") is the next tracked item and is unanchored in the issue store: no spec record exists for the ~75 Glulx opcodes (across ~9 opcode families) that M1 must port, nor for the VM composition architecture the developer directed during exploration (composition-root `GlulxeVM`, a thin mutable `MachineState`, per-family classes, and a value/side-effect split declared by the operand table). Two roadmap defects compound it: the M1/M2 boundary is ambiguous — M1's exit gate ("a no-input story (banner → op_quit) runs headless; transcript == reference") requires emitting the banner, i.e. the stream-output opcodes plus a minimal Glk surface, yet the roadmap files "string decoding" under M1 and "Glk text windows/streams" under M2 without saying where the headless output slice lands; and the `accel.c`/`float.c` deferral is imprecise — `accel.c` is optional (no native layer exists in a GDScript port), while `float.c` is deferred *semantics* (float stories break without it), a distinction the "Deferred: accel.c 692, float.c 300" note does not draw.

**Root Cause / Motivation.** The roadmap YAML/README describe M1 at milestone granularity (one item), not at work-unit granularity, and the exploration's architectural decisions live only in the session record — none of it is anchored to issue-store specs, so no plan → implement → PR cycle can start. This is the same missing-anchoring defect the RNG work (inform7-godot#11) and the M0 baseline (inform7-godot#15) each had and fixed.

**Approach Chosen.** File this umbrella spec recording (a) the VM composition architecture, (b) the complete opcode-family decomposition (the 150-opcode chart with milestone disposition and GDScript class home), (c) the dependency order, (d) the seams — the shared interfaces every family spec builds on — and (e) the roadmap boundary adjustment. Then file one sub-spec per M1 opcode family, each carrying its own requirements and success criteria and citing this umbrella's seams, in the dependency order §3 records. Implementation follows the composition shape the developer settled: `GlulxeVM` as composition root + router + event loop; a thin mutable `MachineState`; per-family `RefCounted` classes; value opcodes return their result and the router applies `store_operand`, side-effect opcodes mutate state — the split declared by the ported `lookup_operandlist` table, never by hand.

**Alternatives Considered & Why Discarded.**

- Literal C port — one giant `switch(opcode)` with inline arithmetic (exec.c's 1,373-line shape) — discarded: the developer directed "not use inline math … like the legacy C version does. Modern KISS/DRY object orientation"; it also defeats per-family unit testing.
- One monolithic M1 spec — discarded: the developer directed "per family is better" and "specs file for the work units … the spec set."
- Injecting `GlulxeVM` itself into families (a VM back-reference) — discarded: the developer flagged this as "a special class singleton injection"; families depend on the narrow `MachineState` data instead.
- A uniform method signature — every opcode returns a value, or every opcode mutates state — discarded: the operand table already declares which opcodes store a result (they carry a Store operand) and which are pure side effects; forcing uniformity would re-inline dest-mode writing into ~40 opcodes (a DRY violation and a correctness risk, landmine #8).
- An immutable "value object" `MachineState` — discarded: VM state (memory + stack) is large and mutated by nearly every opcode; copy-on-write per opcode is wrong and slow; the term is retired in favor of "thin mutable state object."

**Key Design Decisions.**

1. Composition shape: `GlulxeVM` (RefCounted) is the composition root + router + event loop; it constructs and holds `MachineState`, `GlulxMemory`, the `StoreTarget` collaborator, and one instance per family class. No family class holds a reference to `GlulxeVM`.
2. Thin mutable `MachineState`: a behavior-free RefCounted data record holding the ~20 registers/pointers (`pc`, `frameptr`, `stackptr`, `valstackbase`, `localsbase`, `stringtable`, `protectstart/end`, `endmem`, …), the stack, the call-stub stack, and a `GlulxMemory` reference. Injected into families by reference.
3. Value/side-effect split declared by the ported `lookup_operandlist` table: an opcode whose operand list has a Store operand returns its computed value and the router applies `store_operand`; an opcode without a Store operand mutates `MachineState` in place. `store_operand` is one `StoreTarget` collaborator implementing the four dest modes.
4. Per-family RefCounted classes + per-family specs, authored in dependency order (the §3 order).
5. Deferral taxonomy: `accel.c`'s native acceleration is moot (skipped — there is no native layer in GDScript; every function call runs interpreted, with identical results). The `op_accelfunc`/`op_accelparam` opcodes themselves are implemented minimally in M1 (the Call family: type-check fatal + inert registration), so accelerated stories do not fatal on the registration opcodes. `float.c`/`double` is deferred *semantics* (M7 hardening — float stories break without it).

**User Intent / Original Prompt** — verbatim, dated (all 2026-12-30, this session):

- "what is the next item on the roadmap"
- "ok, this reads like we need a full opcode chart/list, then to have the opcodes grouped into small related atomic work units, then specs file for the work units. analyze and report."
- "item 4; the road map needs adjustment - do so as a part of the spec set.; per family is better; as a general rule of thumb, it is preferred that each family or other organization grouping be performed code-wise as classes and to not use inline math, etc, like the legacy C version does. Modern KISS/DRY object orientation. discuss."
- "item 1, this reads like a special class singleton injection.; item 2, collaborator seems more testable and reliable; item 4, I'm not sure the accel is as much a concern as it was when the code was first developed due to modern hardware speeds; I prefer a thinner MachineState/ExecutionContext class value object (testability, etc); discuss."
- "could we wrap the VM into a special VM class that then instantiates the other classes? so that the VM is sort of self-contained"
- "use the composition shape = good form per your analysis and recommendation; I have no way of knowing what the return values are"
- "this reads like mutability is better for a VM composition class internals?"
- "ok, this reads good."
- "proceed to spec"

Roadmap source (this repo, `docs/roadmap/README.md`, M1): "Opcodes: arithmetic/logic (32-bit masking), control flow, calls/frames/stubs (funcs.c), heap (heap.c), string decoding (string.c), searches, gestalt. `store_operand` dest modes exact; `perform_verify` parity. `vm/GlulxRNG.gd`: exact port of `osdepend.c`'s seeded xoshiro128** + SplitMix32 … `op_random`/`op_setrandom` wired in dispatch." M1 exit: "a no-input story (banner → op_quit) runs headless; transcript == reference."

## 2. Not Included

- RNG engine (`op_random`/`op_setrandom`, xoshiro128** + SplitMix32) — delivered inform7-godot#11; only the M1 dispatch wiring is in scope here.
- M0 deliverables (`GlulxeVM.load_story` header parse/image/checksum — inform7-godot#8; glulxercise baseline — inform7-godot#15).
- The full Glk selector surface, visual windows/streams (`RichTextLabel`), and the line/char event loop — M2.
- Save/restore/undo (`op_save` … `op_discardundo`, serial.c) — M3.
- Float/double opcodes (`op_callf*`, float math, double math) — deferred to M7.
- Native acceleration (`accel.c`'s accelerated-function support) — skipped as moot (no native layer in GDScript; functions run interpreted with identical results). The `op_accelfunc`/`op_accelparam` registration opcodes are implemented transparently in M1 by the Call/frame/stub family (see the chart's accel row).
- Per-opcode specs — the work-unit granularity is the family, not the opcode.
- The actual opcode implementations and their transcripts/vectors — the per-family sub-specs own those; this umbrella owns architecture + decomposition + roadmap adjustment only.

## 3. Requirements

- **R-1 (SHALL):** This spec set SHALL decompose M1 into one sub-spec per M1 work unit — the seams/foundation (MachineState + StoreTarget + operand table + router skeleton + RNG wiring), each M1 opcode family, and the integration gate — each filed as a sub-issue of this umbrella and linked via the `link` relationship, authored in the dependency order the table below records. [developer statement: "grouped into small related atomic work units, then specs file for the work units"; "per family is better"]
- **R-2 (SHALL):** This spec SHALL record the complete opcode chart — every one of the 150 Glulx opcodes (`opcodes.h`) mapped to exactly one family, with its milestone disposition (M1 / M2 / M3 / deferred-M7 / skipped-moot) and its GDScript class home — in the table below. [developer statement: "we need a full opcode chart/list"]
- **R-3 (SHALL):** The VM composition SHALL follow the composition shape: `GlulxeVM` is the composition root + router + event loop and instantiates the family classes and shared collaborators; no family class SHALL hold a reference to `GlulxeVM`. The router's per-instruction contract SHALL be decode → fetch operands (via the operand table) → dispatch to the family → apply `store_operand` for Store-operand opcodes. [developer statement: "wrap the VM into a special VM class that then instantiates the other classes"; "use the composition shape"; "item 1 … singleton injection" (rejected)]
- **R-4 (SHALL):** The shared machine state SHALL live in a thin mutable `MachineState` — a behavior-free RefCounted data record (registers, stack, call-stub stack, `GlulxMemory` reference) injected into families — and SHALL NOT be a back-reference to `GlulxeVM`, nor an immutable copy-on-write value object. [developer statement: "thinner MachineState/ExecutionContext class value object"; "mutability is better for a VM composition class internals"]
- **R-5 (SHALL):** The value/side-effect split SHALL be declared by the ported operand table (`operand.c` `lookup_operandlist`), never by hand: an opcode whose operand list carries a Store operand returns its value to the router, which applies `store_operand`; an opcode without a Store operand mutates `MachineState` in place. [developer statement: "I have no way of knowing what the return values are" (resolved by the table, not hand-coding)]
- **R-6 (SHALL):** `store_operand` SHALL have exactly one implementation — the `StoreTarget` collaborator — implementing the four dest modes; no opcode family SHALL re-implement dest writing. [developer statement: "item 2, collaborator seems more testable and reliable"; port-notes landmine #8 "dest modes must be exact"]
- **R-7 (SHALL):** 32-bit masking SHALL be centralized in one `mask32` helper; no opcode family SHALL re-inline `& 0xFFFFFFFF`. [developer statement: "not use inline math … like the legacy C"; port-notes landmine #1 "mask every result"]
- **R-8 (SHALL):** The roadmap files (`docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml`, and the `docs/spec/glulxe-port-notes.md` deferral note) SHALL be adjusted to (a) resolve the M1/M2 boundary — M1 includes the headless stream-output slice (`op_streamchar`/`op_streamnum`/`op_streamstr`/`op_streamunichar`) and the minimal Glk surface (headless output buffer, `glk_put_char`, `select`→quit) needed for the banner → quit transcript gate, while visual window rendering and the line/char event loop stay M2 — and (b) reclassify `accel.c`'s native acceleration as skipped-moot (the `op_accelfunc`/`op_accelparam` opcodes themselves are M1 work, implemented transparently by the Call family) and `float.c`/double as deferred-semantics (M7), replacing the "Deferred: accel.c 692, float.c 300" phrasing. [developer statement: "item 4; the road map needs adjustment - do so as a part of the spec set"; "item 4 … accel … modern hardware speeds"]
- **R-9 (SHALL):** The M1 completion gate SHALL be the roadmap M1 exit — a no-input story (banner → `op_quit`) runs headless with transcript identical to the reference interpreter — realized as a behavioral success criterion on the integration sub-spec, with this umbrella recording the gate's shape. [developer statement: roadmap M1 exit]
- **R-10 (SHALL):** The roadmap adjustment SHALL be scoped to exactly what R-8 changes: the M1/M2 boundary wording (the M1 and M2 items) and the accel/float deferral wording (the M7 item, the M1 item's accel-opcode note, and the `glulxe-port-notes.md` deferral note). Every other roadmap content — the M0, M3, M4, M5, M6 items, and the non-deferral portions of the M7 item — SHALL remain unchanged. [developer statement: "item 4; the road map needs adjustment" — a bounded adjustment, not a rewrite]

### Decomposition (the opcode chart)

| Family | Opcodes | Count | C source | GDScript class | Disposition |
|---|---|---|---|---|---|
| nop | `op_nop` | 1 | exec.c | router (no-op) | M1 |
| Arithmetic/logic | `op_add` `op_sub` `op_mul` `op_div` `op_mod` `op_neg` `op_bitand` `op_bitor` `op_bitxor` `op_bitnot` `op_shiftl` `op_sshiftr` `op_ushiftr` (0x10–0x1E) | 13 | exec.c inline | `vm/ArithmeticOps.gd` | M1 |
| Jump/control | `op_jump` `op_jz` `op_jnz` `op_jeq` `op_jne` `op_jlt` `op_jge` `op_jgt` `op_jle` `op_jltu` `op_jgeu` `op_jgtu` `op_jleu` `op_jumpabs` (0x20, 0x22–0x2D, 0x104) | 14 | exec.c inline | `vm/ControlFlowOps.gd` | M1 |
| Call/frame/stub | `op_call` `op_return` `op_catch` `op_throw` `op_tailcall` (0x30–0x34) | 5 | funcs.c | `vm/CallOps.gd` | M1 |
| Copy/load/store/stack | `op_copy` `op_copys` `op_copyb` `op_sexs` `op_sexb` `op_aload` `op_aloads` `op_aloadb` `op_aloadbit` `op_astore` `op_astores` `op_astoreb` `op_astorebit` `op_stkcount` `op_stkpeek` `op_stkswap` `op_stkroll` `op_stkcopy` (0x40–0x54) | 18 | operand.c | `vm/OperandOps.gd` | M1 |
| Stream output | `op_streamchar` `op_streamnum` `op_streamstr` `op_streamunichar` (0x70–0x73) | 4 | string.c | `vm/StringOps.gd` | M1 |
| Gestalt/memsize/debugtrap | `op_gestalt` `op_debugtrap` `op_getmemsize` `op_setmemsize` (0x100–0x103) | 4 | gestalt.c / vm.c | `vm/GestaltOps.gd` | M1 |
| RNG wiring | `op_random` `op_setrandom` (0x110–0x111) | 2 | osdepend.c (engine) | `vm/GlulxRNG.gd` (exists) + router | M1 (wiring only) |
| Quit/verify/restart | `op_quit` `op_verify` `op_restart` (0x120–0x122) | 3 | serial.c / vm.c | `vm/ControlOps.gd` | M1 |
| Save/restore/undo | `op_save` `op_restore` `op_saveundo` `op_restoreundo` `op_protect` `op_hasundo` `op_discardundo` (0x123–0x129) | 7 | serial.c | — | M3 |
| glk | `op_glk` (0x130) | 1 | glkop.c | `glk/GlkShim.gd` (exists) | M1 (minimal selector subset: put_char/select/exit — owned by the Integration unit) / M2 (full surface + visual rendering) |
| stringtbl/iosys | `op_getstringtbl` `op_setstringtbl` `op_getiosys` `op_setiosys` (0x140–0x149) | 4 | string.c | `vm/StringOps.gd` | M1 |
| Search | `op_linearsearch` `op_binarysearch` `op_linkedsearch` (0x150–0x152) | 3 | search.c | `vm/SearchOps.gd` | M1 |
| callf (float dispatch) | `op_callf` `op_callfi` `op_callfii` `op_callfiii` (0x160–0x163) | 4 | float.c | — | deferred M7 |
| Heap | `op_mzero` `op_mcopy` `op_malloc` `op_mfree` (0x170–0x179) | 4 | heap.c | `vm/HeapOps.gd` | M1 |
| accel | `op_accelfunc` `op_accelparam` (0x180–0x181) | 2 | accel.c, exec.c | `vm/CallOps.gd` | M1 |
| float math | `op_numtof` … `op_jisinf` (0x190–0x1C9) | 29 | float.c | — | deferred M7 |
| double math | `op_numtod` … `op_jdisinf` (0x200–0x239) | 32 | float.c | — | deferred M7 |

Dependency order (each unit builds on the ones above it): (1) Seams/foundation — `MachineState` + `StoreTarget` (store_operand) + the ported operand table + the router skeleton + RNG wiring; (2) Arithmetic/logic; (3) Jump/control; (4) Call/frame/stub; (5) Copy/load/store/stack; (6) Heap; (7) String decode + stream output + stringtbl/iosys; (8) Gestalt/memsize/debugtrap; (9) Search; (10) Quit/verify/restart; (11) integration — the minimal Glk selector subset (put_char/select/exit) + the banner → quit gate.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | The roadmap files record the corrected boundary and deferral: `docs/roadmap/README.md` and `roadmap.yaml` state that M1 includes the headless stream-output slice + minimal Glk surface (banner → quit gate) while visual windows and the event loop stay M2; the `README.md` M7 item and `roadmap.yaml` m7 item reclassify `accel.c` as skipped-moot and `float.c`/double as deferred-semantics (M7) rather than lumping both as "ports"; and `docs/spec/glulxe-port-notes.md` reclassifies them likewise. | structural | Read the three files; assert the corrected boundary phrasing is present, the M7 items no longer lump `accel.c` and `float.c` as "ports", and the old "Deferred: accel.c 692, float.c 300" phrasing is gone. |
| SC-2 | The opcode chart (this spec's Decomposition table) maps all 150 opcodes: the table's family counts sum to 150, and every opcode number 0x00–0x239 is accounted for with a disposition and a class home (or an explicit M2/M3/deferred/skipped marker). | structural | Count the table's per-family opcodes against `opcodes.h`'s 150 `#define op_` entries; assert the sum is 150 and no opcode is unassigned or double-assigned. |
| SC-3 | Each M1 work unit has a linked sub-spec issue, in dependency order: the `link` relationship names one sub-issue per M1 work unit (Seams/foundation, Arithmetic/logic, Jump/control, Call/frame/stub, Copy/load/store/stack, Heap, String, Gestalt/memsize, Search, Quit/verify/restart, Integration — the last owning the minimal Glk selector subset). | structural | `local-issues read-sub-issues --number <repo>#<this>` lists the sub-issues; assert one per M1 work unit with the expected titles. |
| SC-4 | The seams are recorded and single-sourced: this spec states the `MachineState` shape (registers + stack + call-stub stack + `GlulxMemory` ref, no methods), the `StoreTarget` contract (four dest modes), the router contract (decode → fetch → dispatch → store), and the `mask32` contract, and each family spec cites these rather than restating them. | structural | Read §3 of this spec and the family specs' Dependencies sections; assert the seams are stated once here and cited (not re-derived) in each family spec. |
| SC-5 | No family spec re-derives the seams: none states its own `store_operand`, its own masking helper, its own per-opcode return-vs-mutate behavior (hand-coded instead of citing the operand table), or a `GlulxeVM` back-reference; each family spec's class is a `RefCounted` taking `MachineState` by reference, and each cites the operand-table declaration for its value/side-effect split. | structural | Read each family spec's requirements; assert R-3/R-5/R-6/R-7 conformance (no VM back-ref, single `StoreTarget`, single `mask32`, value/side-effect split cited from the operand table, not hand-coded). |
| SC-6 | The roadmap adjustment is scoped to R-8's changes: the diff is confined to the M1/M2 boundary wording (M1 and M2 items) and the accel/float deferral wording (M7 item + port-notes deferral note); the M0, M3, M4, M5, M6 items and the non-deferral M7 content are unchanged. | structural | `git diff` the three files at the implementation branch; assert the change touches only the M1/M2 boundary + deferral wording and no M0/M3/M4/M5/M6 or non-deferral M7 content differs. |
| SC-7 | The integration sub-spec carries a behavioral success criterion realizing the banner → `op_quit` transcript gate (headless run, transcript identical to the reference interpreter). | structural | Read the integration sub-spec's Success criteria section; assert a behavioral SC with a transcript-diff instrument (port run vs reference run) is present. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| `docs/spec/glulxe-port-notes.md` (this repo) | the port table, landmines, and deferral note this spec corrects (R-8) | satisfied — present at trunk `5858bd3`, read 2026-12-30 |
| `docs/roadmap/README.md` + `roadmap.yaml` (this repo) | the M1 item + exit gate this spec anchors and adjusts (R-8, R-9) | satisfied — present, read 2026-12-30 |
| Upstream `opcodes.h` + `operand.c` `lookup_operandlist` + `exec.c` (`.tools/ref-terp/src/glulxe/`) | the 150-opcode enumeration and the operand table that declares the value/side-effect split (R-2, R-5) | satisfied — read 2026-12-30 |
| inform7-godot#11 (`glulxe_gd#11`) — GlulxRNG spec + `vm/GlulxRNG.gd` | the delivered RNG engine whose M1 wiring (R-1 family 10) is in scope; excluded from re-spec | satisfied — closed, delivered |
| `docs/spec/glulx-rng.md` (this repo) | the RNG golden-vector scaffold the wiring cites | satisfied — present |
| `vm/GlulxeVM.gd`, `vm/GlulxMemory.gd`, `glk/GlkShim.gd`, `glk/Gestalt.gd` (this repo) | the existing scaffold the composition shape refactors (state scalars move to `MachineState`; opcode methods move to family classes) | satisfied — present at trunk, read 2026-12-30 |
| Parent `scripts/godot.sh` / `scripts/run_tests.sh` / `scripts/build_reference.sh` | the execution surface for every family spec's transcript/vector gate (R-9) | satisfied — parent rig exists (M0) |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-3 |
| R-2 | SC-2 |
| R-3 | SC-4, SC-5 |
| R-4 | SC-4 |
| R-5 | SC-4, SC-5 |
| R-6 | SC-4, SC-5 |
| R-7 | SC-4, SC-5 |
| R-8 | SC-1, SC-6 |
| R-9 | SC-3, SC-7 |
| R-10 | SC-6 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Roadmap README + YAML (M1 item, M1 exit) | repo doc | `docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml` (this repo) | read 2026-12-30 |
| Port notes (port table, landmines #1/#8, deferral note) | repo doc | `docs/spec/glulxe-port-notes.md` (this repo) | read 2026-12-30 |
| Upstream opcode enumeration | code | `.tools/ref-terp/src/glulxe/opcodes.h` | read 2026-12-30 — 150 `#define op_` entries |
| Upstream operand table | code | `.tools/ref-terp/src/glulxe/operand.c` (`lookup_operandlist`, `init_operands`, `store_operand`) | read 2026-12-30 — Store-vs-Load operand lists |
| Upstream dispatch + inline opcodes | code | `.tools/ref-terp/src/glulxe/exec.c` (`execute_loop` switch, 150 cases) | read 2026-12-30 |
| Upstream accel (accelerated functions) | code | `.tools/ref-terp/src/glulxe/accel.c` | read 2026-12-30 — native C for I6 library routines; transparent |
| Existing scaffold | code | `vm/GlulxeVM.gd`, `vm/GlulxMemory.gd`, `vm/GlulxRNG.gd`, `glk/GlkShim.gd`, `glk/Gestalt.gd` (this repo) | read 2026-12-30 — `GlulxeVM extends RefCounted`, state scalars on `GlulxeVM`, `GlulxMemory` big-endian read/write |

## 8. Cost Frame

- **SC-1** — acting costs reading three roadmap/notes files and asserting the corrected text; skipping it leaves the M1/M2 boundary ambiguous and the accel/float deferral imprecise, and the family specs would encode the wrong scope.
- **SC-2** — acting costs one count against `opcodes.h`; skipping it risks an opcode family missing an opcode (or double-assigning one) and a family spec silently omitting an opcode.
- **SC-3** — acting costs one `read-sub-issues`; skipping it leaves families unlinked and the dependency order unenforced, so plan/PR sequencing cannot be checked.
- **SC-4** — acting costs reading the seams + family Dependencies sections; skipping it risks the seams being restated (and drifting) per family rather than single-sourced.
- **SC-5** — acting costs reading the family specs' requirements; skipping it accepts a family that re-implements `store_operand`, re-inlines masking, or holds a `GlulxeVM` back-reference — each a DRY/correctness regression.
- **SC-6** — acting costs one `git diff` of the three roadmap/notes files; skipping it risks the boundary adjustment silently rewording an M0 or M3–M6 item and broadening the change beyond its stated scope.
- **SC-7** — acting costs reading the integration sub-spec's Success criteria section; skipping it leaves the M1 gate asserted rather than verified — the milestone could close without the banner → quit transcript ever being diffed against the reference.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| A family's opcode count in the chart disagrees with `opcodes.h` | SC-2 fails; the chart is corrected to match the source — the source (`opcodes.h`) is authoritative. |
| A story compiled with the I6 library issues `@accelparam`/`@accelfunc` | The opcodes are implemented transparently by the Call family (`vm/CallOps.gd`, accel chart row): the type-check fatal is ported, registration is inert (`accelparam` params stored host-side, never consulted), and every function call runs interpreted with identical results. `AccelFunc` gestalt → 0 (Gestalt family). |
| A story uses floating point during M1 | Out of scope — float/double opcodes are deferred to M7; such a story is not a valid M1 test target, and the banner → quit story is float-free. |
| The banner → quit transcript requires stream output before `op_quit` | Covered by R-8's boundary adjustment: M1 includes the headless stream-output slice + minimal Glk surface; the visual `RichTextLabel` rendering remains M2. |
| `op_jumpabs` (0x104) placement | Grouped with Jump/control (it is a jump), not with the neighboring gestalt/memsize range; the chart records this. |

## 10. Completion gate

Every success criterion SC-1 through SC-7 passes before this deliverable is complete; partial completion is not permitted. SC-1/SC-6 (roadmap files corrected and the change scoped) and SC-2/SC-3 (chart complete and work units linked) are the immediate gates; SC-4/SC-5 (seams single-sourced and not re-derived) hold across the family sub-specs and are re-checked when the last sub-spec is filed; SC-7 (integration sub-spec carries the behavioral banner → quit gate) is re-checked when the integration sub-spec is filed.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
