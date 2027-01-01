# Plan — inform7-godot#24: M1 String family (`vm/StringOps.gd` — stream output + stringtbl/iosys + string.c decoder)

## 1. Goal

This plan delivers the M1 String family for the pure-GDScript Glulx runtime:
`vm/StringOps.gd` (`RefCounted`) — the 8 opcode methods (`streamchar` 0x70, `streamnum` 0x71,
`streamstr` 0x72, `streamunichar` 0x73, `getstringtbl` 0x140, `setstringtbl` 0x141,
`getiosys` 0x148, `setiosys` 0x149, per the tracked `reference/upstream/opcodes.h`), string.c's
decode machinery (`stream_string`/`stream_num`, decode-on-demand, landmine #3), and the
stringtable/iosys get-set pairs, registered in `GlulxeVM.gd`'s dispatcher and verified by a
per-spec harness (`test/m1/string_ops_test.gd`). It answers inform7-godot#24's spec (validated
PASS, round 2, 2026-12-30, zero findings) and completes the umbrella's stream-output +
stringtbl/iosys family rows (inform7-godot#17 dependency-order item 7). The foundation it
builds on — `MachineState` (the `stringtable` member in place), `GlulxMemory` (big-endian
`read1/read4`, `mask32`), `StoreTarget`, the router registry, and the operand table (the 8
rows already present) — was delivered by inform7-godot#18 (closed); families #19–#23 set the
delivery convention (class + wiring + rows + per-spec harness in one cycle).

## 2. Execution surface

- **Repository:** the plugin submodule `dev/addons/glulxe_gd` (its own git repo, remote
  `github.com/michael-conrad/inform7-godot`). Branch: `feature/24-m1-string`, cut from the
  submodule trunk tip (verified live at branch time per the git-workflow-branch card;
  trunk tip at planning time: `744b9d2`). The parent repo records the pointer bump after
  the submodule PR merges (post-merge cleanup; no parent PR this cycle).
- **Build/test framework (exclusivity floor):** all engine calls run through the parent
  framework — `scripts/provision-godot.sh` first on a fresh session (idempotent), then
  `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_ops_test.gd`.
  No submodule-local or ad-hoc engine invocation.
- **Reference ground (read-only):**
  - `.tools/ref-terp/src/glulxe/string.c` — full file; the plain-branch decode
    (the `tablecache_valid == FALSE` arm, lines 423–592) is the landing path;
    `stream_set_iosys` 72–98, `stream_num` 129–195, `stream_string` 203–671,
    `stream_get/set_table` 673–712. Never edited to make an assertion pass.
  - `.tools/ref-terp/src/glulxe/vm.c` line 199 (`stream_set_iosys(0, 0)`) — the
    reference initializes iosys to mode 0 (no-op output), rock forced 0: the port's
    initial family state matches it.
  - `reference/upstream/opcodes.h` — the 8 opcode numbers (verified this session:
    0x70–0x73, 0x140, 0x141, 0x148, 0x149).
  - `docs/spec/glulxe-port-notes.md` landmine #3 — the decode-without-cache premise.
- **Banner ground truth (SC-3's reference anchor):** a dated reference run —
  `.tools/ref-terp/bin/glulxe dev/builds/disenchantment-bay.ulx < /dev/null`, executed this
  session 2027-01-01 — the game's own banner text (title / "An Interactive Fiction" /
  release line, following cheapglk's 5-line library preamble). The harness literal carries
  the exact bytes with this provenance comment; the integration gate (#28 SC-3) is the
  end-to-end transcript diff and separately re-proves it.
- **Emission seam (the spec's KDD #2 realized):** `StringOps` does not touch
  `glk/GlkShim.gd`. `_init` injects two emission callables — `emit_char(ch: int)` and
  `emit_char_uni(val: int)` — which the Glk-mode emission paths call (string.c's
  `glk_put_char` / `glkio_unichar_han_ptr` call sites). The composition root injects
  interim callables that surface the shared fatal ("headless output buffer pending,
  inform7-godot#28") when reached; #28 replaces them by wiring the shim's real buffer
  methods (names per #28's spec R-1) as those callables. No bespoke output path is added —
  the seam *is* the route to the shim's headless buffer, injected rather than reached
  through an unimplemented shim surface this cycle. The harness injects capture callables.
- **Pre-existing working-tree state, this cycle's excluded noise (never staged):** untracked
  Godot-generated `*.gd.uid` sidecars (in-tree convention: no `.uid` file is committed in the
  submodule repo), any test scratch probes, and the `.issues/` issue-store mount appearing
  untracked from the `main` worktree (the store lives on its own `issues-data` worktree).
- **Boundary exclusions** (each with ground):
  - `glk/GlkShim.gd` — untouched: the headless output buffer and its put methods are the
    Integration sub-spec's R-1 deliverable; this family *emits through the seam into it*
    (spec §2 Not Included).
  - `vm/CallOps.gd`, `vm/MachineState.gd`, `vm/GlulxMemory.gd`, `vm/StoreTarget.gd`,
    `vm/OperandTable.gd` — untouched: the 8 operand rows are present (planning-time
    verified: 0x70–0x73 `[1 L]`, 0x140 `[1 S]`, 0x141 `[1 L]`, 0x148 `[2 S]`,
    0x149 `[2 LL]`); the state members read/written here (`state.stringtable`) exist;
    the string-on-string machinery edits are a deferral (D-1), not this cycle's content.
  - **String-on-string print chains** — string.c's `iosys_Filter` function printing and
    the E1 indirect-reference leaves (0x08–0x0B, requiring `pop_callstub_string` /
    `enter_function` chains): not delivered. No spec SC observes them — every SC exercises
    the Glk/None dispositions and leaf-level decode; delivering the chains requires porting
    `pop_callstub_string` and the `CallOps` string-restart arms (the delivered class comment
    names exactly that pending surface), which edits surface outside this spec's affected
    set. Deferral D-1 records the route; these paths surface the family fatal naming the
    pending machinery (the `CallOps` pending-string fatal precedent).
  - The tree cache (`buildcache`/`dropcache`/`tablecache`) — not delivered: landmine #3
    (decode-on-demand is simpler and correct; the cache is perf-only, M7).
  - Save/restore of `stringtable`/iosys — M3 (spec §2 Not Included); `stream_get_table`'s
    value is observable through `getstringtbl` regardless.
  - `sstreamnum` 0x142 / `sstreamunichar` 0x143 — not in this spec's 8 (umbrella chart);
    their rows stay unregistered (the unregistered-opcode fatal, C NULL-row parity).
  - Visual `RichTextLabel` rendering and the Glk selector/event surface — M2 (#28 owns
    `op_glk`/put_char/select/exit).
  - The dirty/noise items above.
- **Impact enumeration — non-code surfaces reached:** the submodule consumer wiki
  (`inform7-godot.wiki.git` → workspace `.tools/wikis/inform7-godot.wiki/`, foreign clone,
  the submodule AGENTS.md's evergreen duty): its derived sources of truth include
  `vm/GlulxeVM.gd` and `docs/roadmap/` — at implementation completion its GlulxeVM/opcode
  coverage and M1-status claims are checked against the delivered change and refreshed by
  direct commit to its single default branch on divergence (no feature branches, no PRs, no
  force-push; sync-before-edit, verify-before-push; the wiki-operations card governs any
  edit). `docs/` is otherwise untouched (the roadmap boundary wording was #17's delivery;
  no port-notes landmine rides this cycle). The parent wiki
  (`inform7-godot-dev.wiki.git`) derives from parent-side docs — none touched; not reached.
  The record's spec/plan artifacts live in this store (`issues-data`), refreshed by its
  own tooling.

## 3. Items

### Item 1 — Scaffold `StringOps.gd` + router registration (SC-1)

- **Deliverable:** new `vm/StringOps.gd` — `RefCounted`; `_init(p_state: MachineState,
  p_emit_char: Callable, p_emit_char_uni: Callable)` (composition-root injection — no
  `GlulxeVM` back-reference, umbrella R-4); `signal fatal(message: String)` (the
  `StoreTarget`/`ArithmeticOps`/`CallOps`/`HeapOps` forwarding precedent, connected in
  `GlulxeVM._init` to the shared fatal surface); the 8 opcode methods scaffolded raising
  the family fatal with an "unimplemented" message (`streamchar`, `streamnum`, `streamstr`,
  `streamunichar`, `getstringtbl`, `setstringtbl`, `getiosys`, `setiosys`) plus the decode
  machinery's entry scaffolded (`stream_string(addr, inmiddle, bitnum)` and `stream_num(val)`
  — the C names) and the private string.c-static state (`iosys_mode`, `iosys_rock` —
  `stringtable` lives on `state`, the glulxe.h global's delivered home). Router wiring in
  `GlulxeVM.gd`: `string_ops = StringOps.new(...)` construction beside the sibling families
  (interim emission callables per the surface section), `fatal` connection, and the 8
  registration rows via wrappers unpacking the Load array onto the named methods (the
  `_op_add`/`_op_mzero` precedent): `register(0x70 … 0x73)` (side effects, one load each),
  `register(0x140)` (returns the table address — the router applies the single Store),
  `register(0x141)` (side effect, one load), `register(0x148)` (returns the two-element
  array `[mode, rock]` — the router's multi-store value list applies both SS Stores,
  values.size() == stores.size()), `register(0x149)` (side effect, two loads). All value
  rows use plain `register` — no row consumes its Stores inside the handler (the router's
  post-handler store step applies them; `register_store` belongs to rows like `call`).
- **RED:** the harness file `test/m1/string_ops_test.gd`, authored in this item, fails
  before GREEN because: (a) `preload("res://addons/glulxe_gd/vm/StringOps.gd")` fails —
  the file does not exist; (b) the structural assertions — the class is `RefCounted`, and
  its `get_method_list()` carries the 8 opcode methods plus the decode entry points —
  cannot pass; (c) dispatching each of the 8 opcodes in a fabricated machine hits the
  unregistered-opcode fatal, and the harness asserts each reaches a family handler instead
  — distinguished from the unregistered fatal by the message emitted.
- **GREEN:** create the class with the scaffolded split, wire construction/signal, land
  the 8 rows + wrappers.
- **Tier marks:** `test/m1/string_ops_test.gd` — `pr-validation` tier, per-spec tag
  `pr-validation-ig24` (the in-tree tag-normalization precedent: `ig<N>`; runs at
  PR-check time only via the parent rig; `m1` family placement matching #18–#23).
  Sections carried forward by items 2–4 join the same tag.
- **Instrument:** the parent-framework harness run
  (`scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_ops_test.gd`)
  exiting zero with no FAIL lines; the RED run first (assertions fail), then the GREEN run.
- **Guard:** the harness asserts delivered rows still dispatch — 0x10 `add` executes and
  stores, 0x110 `random` still dispatches to the delivered RNG wiring, and 0x171 `mcopy`
  still copies (the #22/#23 guards kept): the `GlulxeVM.gd` edit is additive
  construction/registration, and the guards observe no existing row displaced.

### Item 2 — `getstringtbl`/`setstringtbl`/`getiosys`/`setiosys` (SC-4)

- **Deliverable:** bodies for the four: `getstringtbl()` returns `state.stringtable`;
  `setstringtbl(addr)` writes `state.stringtable = mask32(addr)`
  (stream.c `stream_get_table`/`stream_set_table` sans the cache work — no-op when the
  address is unchanged, verbatim `stream_set_table` 686–687, and no cache per landmine #3);
  `setiosys(mode, rock)` verbatim `stream_set_iosys` 72–98: unknown mode → mode forced 0
  falling through to the no-op arm; `None` (0) → rock forced 0, no-op emission; `Filter`
  (1) → rock *kept*, emission routes to the filter-function print chain (pending — D-1:
  the stream paths surface the family fatal naming the pending surface; item 4 asserts the
  disposition); `Glk` (2) → rock forced 0, char-handler = `emit_char`, unicode-handler =
  `emit_char_uni`; `getiosys()` returns `[iosys_mode, iosys_rock]` (the router applies
  both SS Stores). The reference's initial state is recorded at construction:
  `iosys_mode = 0`, `iosys_rock = 0` (vm.c:199's `stream_set_iosys(0, 0)`).
- **RED:** the harness's get/set section, added in this item, fails against the scaffolded
  stubs (every body raises the "unimplemented" fatal). The section asserts, through router
  dispatch with fabricated operands: `setstringtbl` then `getstringtbl` round-trips a
  fabricated address through the SS-single/S stores; `setiosys(2, 5)` reads back
  `(2, 0)` — the Glk-mode rock forcing; `setiosys(1, 77)` reads back `(1, 77)` — Filter
  keeps rock; `setiosys(9, 3)` reads back `(0, 0)` — unknown mode → the no-op arm; and a
  fresh machine reads `(0, 0)` before any setiosys — vm.c:199's recorded initial state.
- **GREEN:** implement the four bodies verbatim from string.c.
- **Tier marks:** extends the `pr-validation-ig24` sections in `test/m1/string_ops_test.gd`
  (no new test file; scratch probes stay out).
- **Instrument:** the parent-framework harness run; the RED run fails the new section only,
  then the GREEN run passes the full file (item 1's sections included).
- **Guard:** the harness's item-1 sections re-run unmodified.

### Item 3 — the decode machinery: `stream_string` E0/E1/E2 (SC-2)

- **Deliverable:** the `stream_string(addr, inmiddle, bitnum)` decode body, verbatim from
  string.c 203–671's plain branch (decode-on-demand, no tablecache): the top-level loop
  reads the type byte when `inmiddle == 0` (`0xE2 → addr += 4`, else `addr++`,
  `bitnum = 0`); `0xE0` emits zero-terminated bytes through the mode split (Glk →
  `emit_char` per byte; None → silence; Filter → D-1 fatal); `0xE2` emits zero-terminated
  32-bit values through `emit_char_uni` (same split); `0xE1` (the compressed form —
  landmine #3's "type-2/3 strings through the tree" and "type-5 tables": the walk over the
  decoding table the address identifies) first asserts
  `state.stringtable != 0` — else the verbatim fatal "Attempted to print a compressed
  string with no table set." — then walks the root tree node (`Mem4(state.stringtable+8)`
  via `state.mem`) bit-wise per string.c 432–493: node types `0x00` branch
  (byte&1 → `Mem4(node+4)` else `Mem4(node+0)`, with the bitnum/byte advance at 445–454),
  `0x01` terminator, `0x02` single char (`Mem1`), `0x04` single unicode char (`Mem4`),
  `0x03` C string (zero-terminated byte walk), `0x05` C unicode string (zero-terminated
  32-bit walk) — leaf emission through the same mode split; the indirect-reference leaves
  `0x08`–`0x0B` (and any in-middle substring continuation, `inmiddle != 0` never dispatched
  internally this cycle) surface the family fatal naming the pending D-1 print-chain
  surface (the `CallOps` pending-string precedent) instead of the stub machinery; type
  bytes `0xE3`–`0xFF` → the verbatim fatal "Attempt to print unknown type of string.";
  type `< 0xE0` (other) and the unhandled forms → the verbatim fatal
  "Attempt to print non-string."; `addr == 0` → the verbatim fatal "Called stream_string
  with null address.". All memory reads through `state.mem`'s big-endian accessors; all
  values masked (`& 0xFFFFFFFF` per landmine #1).
- **RED:** the harness's decode section, added in this item, fails against the scaffolds.
  The section fabricates memory and stringtables and asserts, for each form, the decoded
  character stream (captured at the injection seam; None-mode cases assert the walk ran —
  the fatal dispositions — with zero emitted chars): (a) a `0xE1` string backed by a
  fabricated decoding table exercising char leaves + terminator — "the tree walk";
  (b) a `0xE1` whose table carries `0x03`/`0x05` leaves — the table's byte/unicode-string
  expansion ("byte expansion, table lookup"); (c) a `0xE2` unicode string — byte
  expansion; (d) the two branch directions at a `0x00` node (both bit paths land); —
  each decoded byte/text per the cited string.c walk; (e) the no-table fatal and the
  unknown-type/non-string fatals on their fabricated inputs; (f) `emit_char_uni` receives
  the unicode leaves' full codepoints (the seam's character-stream contract).
- **GREEN:** implement the decode body verbatim from string.c's plain branch,
  landing with it the one-line `streamstr` body (`stream_string(addr, 0, 0)`)
  — the decode machinery's opcode-side anchor: item 3's RED instruments drive
  the walk through the 0x72 router row, so the landing line is the minimal
  change that turns them green (the re-evaluation pass, 2027-01-01: the
  item-4 deliverable's one-line overlap lands here; item 4 delivers the
  other three bodies and the composed banner coverage).
- **Tier marks:** extends the `pr-validation-ig24` sections (no new test file).
- **Instrument:** the parent-framework harness run; the RED run fails the new section
  only, then the GREEN run passes the full file (items 1–2's sections included).
- **Guard:** the harness's items 1–2 sections re-run unmodified.

### Item 4 — the four stream opcodes' emission (SC-3)

- **Deliverable:** bodies for the four stream side-effect methods, each a mode split then
  emission: `streamchar(ch)` — string.c's char-handler split: Glk → `emit_char(ch)`;
  None → nothing; Filter → the D-1 fatal (the reference enters the filter function —
  pending machinery); `streamunichar(val)` — same split, `emit_char_uni(val)` (the
  no-Unicode shim fallback's "?" mapping is the shim layer's #28 concern, below the seam);
  `streamnum(val)` — verbatim `stream_num(val, 0, 0)` 129–195: 0 → `'0'`, negatives build
  the digit buffer (reversed order) with `'-'` prepended, Glk mode emits from the buffer's
  top (`ix -= charnum` with charnum 0 at opcode level) through `emit_char` per digit;
  None → nothing; Filter → D-1 fatal; `streamstr(addr)` —
  `stream_string(addr, 0, 0)` (the landing line already delivered by item 3's
  GREEN, 2027-01-01 — item 4's coverage is the composed banner case and the
  re-run item-1 dispatch guards). Banner assertion: a fabricated `0xE1`
  tree whose decoded text is the adopted sample story's banner — the emitted character
  stream equals the dated reference run's banner bytes (the execution-surface provenance;
  cheapglk's library preamble excluded from the literal).
- **RED:** the harness's emission section, added in this item, fails against the
  scaffolds. The section asserts: `streamstr` on the banner-encoded fabricated string
  emits the banner bytes; `streamchar` emits `'H'` through the capture;
  `streamnum` emits `"42"`, `"-7"`, `"0"` for inputs 42 / −7 / 0 (the reference format);
  `streamunichar(0x263A)` delivers codepoint 0x263A to `emit_char_uni` and
  `streamunichar(0x41)` delivers `'A'`; the None-mode dispositions emit zero chars
  (a fresh machine dispatches all four opcodes with the capture staying empty — item 2's
  `setiosys(9,3)` disposition holds); and Filter-mode dispatches surface the D-1 fatal.
- **GREEN:** implement the four bodies per the mode split; the wrappers already wired in
  item 1 dispatch onto them.
- **Tier marks:** extends the `pr-validation-ig24` sections (no new test file).
- **Instrument:** the parent-framework harness run; the RED run fails the new section
  only, then the GREEN run passes the full file (items 1–3's sections included).
- **Guard:** the harness's items 1–3 sections re-run unmodified; the D-1
  fatal-message assertions observe the guarded disposition (absence-observing: the
  Filter/subcall paths must surface *that* fatal, never print through an invented path).

## 4. Dependency order

Item 1 → Item 2 → Item 3 → Item 4.

- Item 1 precedes all: the file, signal, injection shape, and 8 registered rows are every
  later item's RED precondition (a scaffolded class is what the later bodies land inside).
- Item 2 precedes item 3: the E1 decode walk reads `state.stringtable` — the harness needs
  `setstringtbl` (via dispatch) to place its fabricated table before `streamstr` runs.
- Item 3 precedes item 4: `streamstr` *is* item 3's decode machinery plus emission; the
  banner case rides the completed walk. `streamchar`/`streamnum`/`streamunichar` in item 4
  need only the item-2 mode state, but the daisy chain keeps one cycle per item.
- No cycles: no item's RED or GREEN depends on a later item.

## 5. Deferrals

- **D-1 — the string-on-string print chains** (string.c's `iosys_Filter` function
  printing, the E1 indirect-reference leaves 0x08–0x0B, funcs.c's `pop_callstub_string`
  port, and the `CallOps` string-restart desttype arms): not planned items (no spec SC
  observes them; their machinery edits `vm/CallOps.gd`, outside this spec's affected set).
  Route: a follow-up record — filed as a sub-issue of umbrella inform7-godot#17 at this
  cycle's completion report, carrying the delivered `CallOps` comment's expectation and
  the reference-ground line cites (string.c Filter arms; funcs.c `pop_callstub_string`,
  `.tools/ref-terp/src/glulxe/funcs.c`). Route owner: the umbrella's decomposition (this
  plan's recording of the gap is its input), not this cycle's implementation.
- **D-2 — the emission-seam-to-shim wiring:** the composition root's interim emission
  callables surface the pending-buffer fatal this cycle; the Integration record (#28)
  replaces them with the shim's real buffer methods (its spec R-1 names the surface).
  Owner: #28.
- **D-3 — the tree cache:** perf-only (landmine #3, spec KDD #1); owner: M7 (roadmap).
- **D-4 — the unichar no-Unicode shim fallback** ("?" mapping, string.c 121–127): below
  the seam; owner: #28's buffer layer (Godot emits Unicode by construction).
- No other deferred decisions.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| Item 1 | SC-1 |
| Item 2 | SC-4 |
| Item 3 | SC-2 |
| Item 4 | SC-3 |

Every spec SC (SC-1–SC-4) is covered by exactly one item; every item traces to exactly one
SC. The spec's R-1–R-4 map onto the SCs (spec §6 Traceability: R-1→SC-1, R-2→SC-2,
R-3→SC-3, R-4→SC-4); the items' deliverables carry the R-level content (class/methods
R-1; decode semantics R-2; stream emission R-3; get/set pairs R-4).

## 7. Verification summary

- **Authored tests:** `test/m1/string_ops_test.gd` — one `pr-validation` test with the
  per-spec tag `pr-validation-ig24`; all four items' sections share it. Run placement:
  per-cycle harness runs (red→green) via the parent rig; PR-check run
  (`scripts/godot.sh --headless --script …/test/m1/string_ops_test.gd`, zero exit, no FAIL
  lines). No heavy tier authored; scratch probes stay out of test files.
- **Fact checks (item-instrument class):** the operand-table rows and opcodes.h numbers
  (cited in the execution surface, verified this session), the `MachineState.stringtable`
  member, the router's multi-store value-list route (its values.size()==stores.size()
  arm), and the initial-iosys reading (vm.c:199) — each verified by the code/tooling read
  recorded in the plan, not prose recall.
- **Which runs at cycle time vs PR-check time:** the harness runs at both (cycle-time
  red→green evidence; PR-check rerun green).
- **Failure modes the instruments do not observe, with their routes:**
  - the iosys-Filter / subcall reference behavior (what the reference *does* when the
    chains run) — unobserved by design (D-1); the D-1 fatal assertions observe the
    guarded disposition (absence-observing), and the route's follow-up record owns the
    real behavior's future verification.
  - end-to-end banner→quit transcript parity — owned by #28's SC-3 (the M1 exit gate);
    a divergence there re-opens this spec (#28's edge-case row records the route).
  - the buffer's byte encoding below the seam (UTF-8 emission) — #28's surface; this
    cycle's instruments observe the character stream at the seam.
  - the tree cache's perf/behavior — M7's measurement-driven surface (D-3).

## 8. Status boundary

The plan body carries no STATUS fields, completion markers, or progress indicators;
implementation state lives in the pipeline, and the issue's validation record owns the
measured loop history.

## 9. Adoption posture

Authored under the current plan-structure standard (this artifact is new, not converted);
the layout rule is anti-imitation — structure follows the standard, prior store artifacts
were read for conventions only. The `.issues/24/audit/validation.yaml` spec entries stand;
plan-validation entries append per the spec card's canonical validation-record rule.
