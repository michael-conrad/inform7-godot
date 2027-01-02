# Plan — inform7-godot#37: M1 string-on-string print chains

## 1. Goal

This plan delivers the inform7-godot#37 spec (M1 string-on-string print chains — Filter
mode, E1 indirect refs, `pop_callstub_string`): the funcs.c `pop_callstub_string` port and
the `pop_callstub` string-restart arms on the call machinery (spec R-1), the Filter-mode
function print routing in `stream_string`/`stream_num` and in the character handlers (spec
R-2), the E1 indirect-reference leaves 0x08–0x0B (spec R-2), the chain-termination
semantics including the verbatim fatal (spec R-4), and the preservation of the delivered
Glk/None surface (spec R-3). Affected artifact surfaces: `vm/CallOps.gd`, `vm/StringOps.gd`,
the composition root's injection wiring in `vm/GlulxeVM.gd`, and the harness surface
`test/m1/string_chains_test.gd` (new).

## 2. Execution surface

- Repository: the `inform7-godot` submodule checkout (workspace
  `dev/addons/glulxe_gd/`); branch `feature/37-m1-string-chains`, created off trunk
  `main` by the `git-workflow-branch` card's procedure before item 1. Trunk tip at plan
  time: c9497d8 (origin/main, merge of PR #42).
- Reference ground read this session (2027-01-02): `.tools/ref-terp/src/glulxe/string.c`
  (1-893), `.tools/ref-terp/src/glulxe/funcs.c` (1-312), `.tools/ref-terp/src/glulxe/vm.c`
  `pop_arguments` (260-321); the delivered `vm/CallOps.gd`, `vm/StringOps.gd`,
  `vm/MachineState.gd`, `vm/GlulxeVM.gd` (composition wiring 60-300), and the #24 harness
  `test/m1/string_ops_test.gd`.
- Test runs: parent rig `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/…
  *.gd` (arg-passthrough wrapper over the vendored engine; verified this session).
- Boundary exclusions (each with ground):
  - **No tablecache port** — decode-on-demand stands (landmine #3; the cache is perf-only,
    M7); the reference's plain branch (string.c 423-592) is the whole port's landing path,
    so its arms are the ported forms.
  - **No save/restore of this surface** — M3 (spec §2).
  - **No visual rendering** — M2 (spec §2).
  - **No acceleration machinery** — the delivered `enter_function` always-interpreted
    posture stands (accel outside callstub/string scope; the reference's accel branch at
    funcs.c 25-32 is a delivered no-port).
  - **No emission-seam change** — the injected `emit_char`/`emit_char_uni` callables and
    the shim buffer wiring remain as #28 delivered; Filter-mode emission routes through
    `enter_function`, never a second output door.
  - **No opcode-row or router change** — the stream rows (0x70-0x73, 0x140-0x149) and the
    call rows keep their delivered registry shape; the print chains are family-internal.
  - **No roadmap YAML update in this cycle** — roadmap statuses move at phase acceptance
    gates (transcript/resource diff vs the reference interpreter), not per-family delivery.

## 3. Items

### Item 1 — `pop_callstub_string` port + the `pop_callstub` string-restart arms (SC-1)

- **Deliverable**: On `CallOps`:
  - `pop_callstub_string` — funcs.c 282-311 verbatim: the underflow guard ("Stack
    underflow in callstub."), the 16-byte pop, the pc restore (no frameptr restore, no
    valstackbase/localsbase recompute — verbatim), `0x11` → the pop returns the
    termination marker, `0x10` → the pop returns the restart address and the bitnum
    (destaddr), other desttypes → fatal "Function-terminator call stub at end of string."
    Port shape stated: GDScript has no out-parameters, so the pop returns one array value
    `[restart_addr, bitnum]` (`[0, 0]` on the 0x11 termination) — a stated single-return
    deviation, semantics verbatim.
  - The `pop_callstub` string arms replace the delivered pending-string fatal at exactly
    the four restart desttypes, funcs.c 243-279 verbatim: `0x10` → the string walk restarts
    `stream_string(pc, 0xE1, destaddr)`; `0x12` → `stream_num(pc, 1, destaddr)`; `0x13` →
    `stream_string(pc, 0xE0, destaddr)`; `0x14` → `stream_string(pc, 0xE2, destaddr)`. The
    delegation rides an injected post-construction reference: untyped `var strings` on
    `CallOps` (the delivered `control` precedent — no preload cycle), wired by the
    composition root (`calls.strings = string_ops`) and re-wired by every harness fixture
    that replaces `vm.string_ops`. The delivered `0x11` fatal arm and the default
    store-operand arm are unchanged.
- **RED**: `test/m1/string_chains_test.gd` SC-1 section — `pop_callstub_string` is absent
  on the delivered `CallOps` (the method/round-trip check fails today), and a pushed
  `0x10`-desttype stub popped through the restart arm reaches the pending-port fatal
  ("Call-stub stream restart not ported") instead of delegating to `strings`. Both
  assertions fail against the delivered state.
- **GREEN**: the port above plus the injection wiring (`vm/GlulxeVM.gd` one-line class-doc
  update and the `calls.strings` wiring; no other root change).
- **Tier marks**: `test/m1/string_chains_test.gd` SC-1 sections — tier `pr-validation`,
  per-spec tag `pr-validation-ig37` (code-specific change test; runs at PR-check time via
  the parent rig, never a default run).
- **Instrument**: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_chains_test.gd`
  — the SC-1 sections assert, with fabricated stubs written at the stack plane: the stub
  fields round-trip (desttype/destaddr/pc read back after the pop), the `0x11` pop returns
  the termination marker, the `0x10` pop returns the pc and the bitnum, a non-string
  desttype fatals with the verbatim message, and the restart arm delegates (a capture
  stand-in on the harness side records the restarted `stream_string`/`stream_num` call) —
  no pending fatal; zero exit, no FAIL lines.
- **Guard**: the delivered non-string `pop_callstub` arms (`0x11` fatal, default store),
  `enter_function`, and the stack-pop `pop_arguments` are unchanged —
  `test/m1/call_ops_test.gd` re-runs green at the item commit (its delivered
  `pr-validation-ig21` tag); the change-gate run re-established at each item
  commit. The amendment also updates the `CallOps` class doc's pending-machinery
  paragraph (the delivered lines 15-19 note naming the string-family divergence) — the
  doc becomes the delivered-restart record, amended in this item's diff.

### Item 2 — Filter-mode print routing (SC-2)

- **Deliverable**: On `StringOps`, verbatim string.c:
  - The filio handlers (108-119) as `streamchar`/`streamunichar`'s Filter route:
    `push_callstub(0, 0)` then `enter_function(iosys_rock, 1, [val])` (the return value is
    the no-destination call stub, funcs.c port shape unchanged).
  - `stream_num` carries the full `(val, inmiddle, charnum)` signature (129-195): the
    digit buffer as delivered; the Glk arm's `ix -= charnum` emission unchanged at the
    opcode-level entry; the Filter arm pushes the `0x11` termination stub when
    `inmiddle == 0`, and while digits remain emits `buf[(ix-1)-charnum]` through the
    filter (pc = val, `push_callstub(0x12, charnum+1)`, then `enter_function(...)` and
    return); at the tail (`inmiddle` set, no digits left — every mode) the
    `pop_callstub_string` run fatals "String-on-string call stub while printing number."
    when a string-restart stub surfaces (193). The opcode-level entry keeps the whole-
    number defaults (`inmiddle` 0, `charnum` 0).
  - `stream_string` accepts the restart entries (`inmiddle` 0xE0/0xE1/0xE2; the delivered
    nonzero-entry fatal replaced by the restart walk: type = inmiddle, bitnum as passed,
    substring true) and runs the reference's top-level loop (203-670): the E1 walk's
    Filter leaf arms (char/unichar leaves push the `0x11` stub once at the first leaf, set
    pc = addr, push the `0x10` stub with the current bitnum, and call the filter —
    plain-branch semantics, the cache-branch's landing-path equivalents; the C-string/
    Unicode leaves continue into the 0xE0/0xE2 walk, 495-539); the standalone E0 (594-620)
    and E2 (622-647) arms' Filter routes (the per-character `push_callstub(0x13/0x14, 0)`
    filter calls); and the loop bottom (656-669): `pop_callstub_string` — termination
    marker ends the walk, otherwise `inmiddle = 0xE1` restarts. The `None`/`Glk` arms are
    unchanged. The item-1 `pop_callstub_string` `[addr, bitnum]` return shape is consumed
    here.
- **RED**: the SC-2 harness sections: `setiosys(1, rock)` then dispatch `streamstr` over
  the fabricated strings — today the delivered "Filter print chain is pending" fatal
  surfaces at the character leaf; the assertion (the chain enters the filter function and
  the walk resumes) fails against the delivered state.
- **GREEN**: the port above; the delivered `_decode_compressed`'s restructure is confined
  to this item's Filter modes and the restart loop (the `Glk` arms' observable behavior is
  not changed — the guard runs it). The amendment also updates the `StringOps` class doc's
  pending-machinery paragraph (the delivered lines 31-35 D-1 note naming the pending
  print chains) — the doc becomes the delivered-chain record, amended in this item's diff.
- **Tier marks**: SC-2 sections of `test/m1/string_chains_test.gd` — `pr-validation`,
  `pr-validation-ig37`.
- **Instrument**: the parent rig runs the SC-2 sections: fabricated 0xC0 filter functions
  (both an emitting one — through the delivered `op_glk` put_char route — and a silent
  one), E0/E1/E2 fabricated strings; assert the emission sequence at the shim buffer and
  the continuation points (the walk resumes at the reference's restore (pc, bitnum)) match
  the reference semantics (string.c/funcs.c lines cited in the sections); the `0x12`
  number-print restart emits the digit sequence in order across the filter returns; the
  R-4 edge surfaces the verbatim fatal ("String-on-string call stub while printing
  number."); zero exit, no FAIL lines.
- **Guard**: the delivered Glk/None decode behavior — `test/m1/string_ops_test.gd`
  re-runs green at the item commit (the `pr-validation-ig24` file; its Glk/None
  sections unmodified, its D-1 pending-marker sections amended this cycle per the
  test-contract currency — the sections' assertions the delivered R-2 behavior replaces).

### Item 3 — E1 indirect-reference leaves 0x08–0x0B (SC-3)

- **Deliverable**: On `StringOps`' E1 walk, the indirect-reference arms verbatim string.c
  541-582 (the plain-branch form — the whole port's landing path): per leaf, the oaddr
  deref rules (`oaddr = Mem4(node)`; one further `Mem4` dereference for 0x09/0x0B); the
  `otype` split at `Mem1(oaddr)` — 0xE0..0xFF: the walk restarts as the referenced string
  (pc = addr, `push_callstub(0x10, bitnum)`, `inmiddle = 0`, walk continues at oaddr);
  0xC0..0xDF: the function chain (the 0x0A/0x0B forms read `argc = Mem4(node+4)` and
  `argv = pop_arguments(argc, node+8)`); `push_callstub(0x10, bitnum)` then
  `enter_function(...)` and return; any other otype fatals "Unknown object while decoding
  string indirect reference."; the `0x11` termination stub still pushes first when
  `substring` is false. On `CallOps`, `pop_arguments` gains the reference's `addr != 0`
  branch verbatim (vm.c 266-321): the count parameter stays caller-supplied (the leaf call
  site reads `argc = Mem4(node+4)` from main memory — the leaf arm above); with `addr`
  non-0 the branch takes the **arguments** forward from main memory (`array[ix] = Mem4(addr); addr += 4`
  per `ix` — vm.c 319-322) instead of popping the value stack; the delivered opcode-level
  stack-pop route (the default `addr == 0`) is unchanged. No tablecache is introduced (the cache's
  `cab->u.addr` indirection forms are out of scope with the cache itself).
- **RED**: the SC-3 harness section decodes a fabricated decoding table reaching a 0x08
  leaf — today the delivered pending-fatal surfaces at the 0x08-0x0B arm; the assertion
  (the walk follows the referenced string at reference parity) fails against the delivered
  state.
- **GREEN**: the port above.
- **Tier marks**: SC-3 sections of `test/m1/string_chains_test.gd` — `pr-validation`,
  `pr-validation-ig37`.
- **Instrument**: the parent rig runs the SC-3 sections: fabricated trees carrying each
  0x08/0x09/0x0A/0x0B leaf — the nested-string restart form and the function-call form,
  including the argument-walking 0x0A/0x0B leaves (fabricated argument tables) and an
  unknown-otype leaf — asserting the emission/continuation equals the reference semantics
  (the cited 541-582 behavior); zero exit, no FAIL lines.
- **Guard**: the delivered Glk-mode leaf emissions and the unchanged arms (0x00-0x05) of
  the walk — `test/m1/string_ops_test.gd` re-runs green unmodified.

### Item 4 — preservation gate (SC-4)

- **Deliverable**: the executed `pr-validation-ig24` run over the post-item-3 surface —
  `test/m1/string_ops_test.gd` re-runs green (its Glk/None sections unmodified; its D-1
  pending-marker sections amended alongside item 2, per the test-contract currency —
  the behavior the spec's R-2 replaces). No VM-source change beyond item 2's harness
  amendment; this item's artifact is the executed evidence line in the work record.
- **RED**: no authored red phase exists — the preserved surface must not change. The
  assertion (the ig24 run is green) can genuinely fail after items 1-3 only if a
  regression landed; its precondition for running is items 1-3's GREEN.
- **GREEN**: none (no code change).
- **Tier marks**: no new test; the instrument rides the existing `pr-validation-ig24`
  file (the Glk/None sections' byte-identity — the absence-instrument form over the
  preserved sections; the amended sections' comment records the #37 amendment).
- **Instrument**: `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/string_ops_test.gd`
  — zero exit, no FAIL lines, over the fully changed surface.
- **Guard**: this item IS the guard — the ig24 run's green over the composed surface,
  with the Glk/None sections byte-identical to the delivered ig24 state.

## 4. Dependency order

1 → 2 → 3 → 4, each strictly preceding its dependents:

- Item 2's `stream_string` restart loop (the walk bottom) and the `pop_callstub` restart
  arms' delegation both consume item 1's `pop_callstub_string` port and the injected
  `strings` reference; item 2's `stream_num` Filter arms ride the item-1 restart arm
  (`0x12`).
- Item 3's leaf arms land inside the item-2 walk shape (the restart/continue machinery the
  leaves' string-restart form drives is item 2's loop) and consume item 3's own
  `pop_arguments` memory branch — no later item's output is needed.
- Item 4 runs over the fully changed surface (items 1-3 all landed) — its observable is
  the composed state.

## 5. Deferrals

No deferred decisions. The one port-shape choice (`pop_callstub_string`'s
GDScript out-parameter replacement — the single `[restart_addr, bitnum]` array return) is
resolved in item 1's deliverable; `pop_arguments`' signature extension (defaulted `addr`)
is resolved in item 3's deliverable.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| 1 | SC-1 |
| 2 | SC-2, SC-3(R-4's chain-termination share: the walk/num restart loop) |
| 3 | SC-3 |
| 4 | SC-4 |

R-1 → item 1 (the verbatim port + the arm replacement); R-2 → items 2-3 (the Filter-mode
paths and the E1 leaves); R-3 → item 4 (the preservation gate); R-4 → items 2-3 (the
chains terminate; the verbatim fatal surfaces in item 2's instrument).

## 7. Verification summary

- Authored tests: `test/m1/string_chains_test.gd` (items 1-3's sections), tier
  `pr-validation`, tag `pr-validation-ig37` — one file, three sections joined by the tag;
  runs at cycle time during each item's RED/GREEN (the run-real-code pass) and at
  PR-check time; never a default run.
- Existing tests riding as guards: `test/m1/call_ops_test.gd` (item 1's guard), the
  `pr-validation-ig24` file (items 2-4's guard; item 4's instrument — its Glk/None
  sections byte-identical; its D-1 pending-marker sections amended with item 2, the
  test-contract currency).
- Cycle-time runs: the item's own `string_chains_test.gd` section(s) plus the guard file(s)
  re-run at each item's commit.
- PR-check-time runs: the ig37 tag's full file plus the ig24 file (both `pr-validation`).
- Structural checks: the Godot headless parse/load of the changed classes (the harness run
  exercises them — the script run loads every class; parse failures surface as engine
  errors in the run's output).
- Fact checks (no runtime instrument): the harness fixtures' reference-line citations are
  re-read against `.tools/ref-terp/src/glulxe/` at implementation (the verbatim-port
  discipline's own check; the classes' references cite the read lines).
- Non-code surfaces the change reaches: the store record (this plan, the validation
  record); the in-tree class-doc records the change falsifies — `vm/CallOps.gd`'s
  pending-machinery paragraph (items 1's amendment) and `vm/StringOps.gd`'s D-1 note
  (item 2's amendment); the consumer wiki's derived pages (`inform7-godot.wiki` — a
  derived view including `vm/GlulxeVM.gd`) re-checked for staleness after delivery per the
  submodule AGENTS.md evergreen duty; NOTICE.md unaffected (no vendored source is added —
  the reference sources ride the existing `.tools/` provision).
- Failure modes the instruments above do not observe, with catching routes:
  - **Deep-recursion stack behavior** on pathologically nested string-on-string chains
    (GDScript recursion limits far above any corpus-scale chain; a fabricated probe beyond
    corpus scale is itself the invented-requirement anti-pattern) — route: reviewer
    judgment at the verify dispatch.
  - **Whole-story filter I/O parity** (real Inform stories' filter sequences) — outside
    plan scope; route: the roadmap M1 acceptance gate (transcript/resource diff vs the
    reference interpreter), per the parent AGENTS.md floor.
  - **The tablecache build/drop path** — not ported (exclusion, §2); the plain branch is
    the whole landing path, so no mode the port can reach is unobserved; route: recorded
    preservation exclusion (M7's own spec).

## 8. Status boundary

No STATUS fields, completion markers, or progress indicators live in this plan;
implementation state lives in the pipeline and the issue's validation record
(`.issues/37/audit/validation.yaml`).

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
