## 1. Intent and Executive Summary

**Problem Statement.** The M1 String delivery (inform7-godot#24) implemented string.c's
Glk/None-mode decode and emission, but string.c's remaining print-chain machinery is
pending: the `iosys_Filter` function-printing arm (characters routed through the filter
function via `enter_function(iosys_rock, ...)` with call stubs), the E1
compressed-string indirect-reference leaves (node types 0x08–0x0B — nested substrings and
function-call continuations, string.c 541–582), and funcs.c's `pop_callstub_string`
(the string-restart continuation for desttypes 0x10–0x14). The delivered `vm/CallOps.gd`
surfaces the pending-string fatal at the string-restart arms ("a divergence the string
family sub-spec replaces with the real restarts") and `vm/StringOps.gd` surfaces the
family fatal naming the pending machinery at these paths.

**Root Cause / Motivation.** The chains depend on stub machinery that no earlier M1
family delivered (`pop_callstub_string` was outside inform7-godot#21's delivered minimal
0/1-return surface), and the #24 spec's success criteria observe none of them; the plan's
D-1 deferral routes this surface here (plan inform7-godot#24, §5, recorded 2027-01-01).

**Approach Chosen.** Port funcs.c's `pop_callstub_string` verbatim (the string-continuation
stub reader), extend `CallOps`' delivered stub machinery with the string-restart arms the
reference's stub switch carries, replace the delivered pending-string fatals at those arms
with the real continuations, and complete `StringOps`' `stream_string`/`stream_num`
Filter-mode and indirect-reference paths to verbatim string.c semantics.

**Alternatives Considered & Why Discarded.**

- Leave the fatals permanently (no follow-up): discarded — the reference's full
  `stream_string`/`stream_num` behavior parity would stay unreachable for stories using
  filtered I/O, string-subfunction printing, or abbreviation subcalls, and the delivered
  classes' own pointers name this surface as theirs.

**Key Design Decisions.**

1. The continuation port rides `CallOps` (the funcs.c class home the umbrella's chart
   records) — the string-restart desttype arms are stub-machinery behavior; `StringOps`
   supplies the print side. Tradeoff: the umbrella's class map stays single-sourced.

**User Intent / Original Prompt** — the delivered classes' recorded pointers
(`CallOps` class doc informing7-godot#20/#21 delivery; `StringOps` class doc D-1) and
plan inform7-godot#24 §5 D-1 (validated PASS round 1, 2027-01-01).

Umbrella source (inform7-godot#17): the Call/frame row's funcs.c machinery; the String
row's `stream_string`/`stream_num` verbatim clauses (the reference semantics the #24
family landed for Glk/None only).

## 2. Not Included

- Save/restore of any of this surface — M3.
- Visual rendering (M2).
- The tree cache (M7, landmine #3).

## 3. Requirements

- **R-1 (SHALL):** `CallOps` (or the functions.c machinery's port surface it owns) SHALL
  port funcs.c's `pop_callstub_string` verbatim — the 16-byte stub pop, the string
  desttype arms (0x10/0x12/0x13/0x14), and the continuation semantics they drive —
  replacing the delivered pending-string fatals at exactly those arms. [.tools/ref-terp/src/glulxe/funcs.c; CallOps class doc]
- **R-2 (SHALL):** `StringOps`' `stream_string`/`stream_num` SHALL complete the Filter-mode
  paths (the `push_callstub(0x11, 0)` / `enter_function(iosys_rock, 1, &val)` print
  routing, string.c 108–119, 171–195, 292–411) and the E1 indirect-reference leaves
  (0x08–0x0B, incl. the 0x0A/0x0B argument-walking function-call forms, string.c
  541–582) to verbatim reference semantics. [string.c]
- **R-3 (SHALL):** The delivered Glk/None-mode behavior of inform7-godot#24 SHALL be
  preserved unchanged by this surface (the harness guards re-run; no delivered row's
  semantics change). [preservation]
- **R-4 (SHALL):** The string-on-string print chains SHALL terminate (the reference
  walk/stub interplay completing strings that the C completes, fatal-ing where the C
  fatals — e.g. "String-on-string call stub while printing number.," string.c 193). [string.c]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `pop_callstub_string`'s port exists on the delivered machinery surface and the delivered pending-string fatal at the string-restart arms is replaced by the real continuations. | structural | Read the delivered classes; dispatch the stub sequence; assert the continuation runs (no pending fatal) and the stub fields round-trip. |
| SC-2 | Filter-mode printing executes the filter function per char with the reference's stub sequence; the filter function's return resumes the string walk at the reference's continuation point. | behavioral | The harness (parent `scripts/godot.sh`) drives a fabricated filter function and asserts the emission and the continuation match the reference's semantics (cited string.c/funcs.c lines). |
| SC-3 | E1 indirect-reference leaves (0x08–0x0B) decode/continue at reference parity — the nested-substring and function-call forms, including the argument-walking 0x0A/0x0B leaves. | behavioral | The harness decodes fabricated trees carrying each 0x08–0x0B leaf and asserts the emission/continuation equals the reference semantics. |
| SC-4 | The Glk/None-mode surface of inform7-godot#24 is unchanged: the #24 harness (pr-validation-ig24) re-runs green — its Glk/None sections unmodified, and its D-1 pending-marker sections amended this cycle against the delivered chain behavior (R-2's own replacement — the cycle's test-contract currency; the harness's #37-amended sections rejoin the file's tag). | behavioral | Re-run `test/m1/string_ops_test.gd` via the parent rig; zero exit, no FAIL lines. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#24 (M1 String family) | the Glk/None floor this surface completes | delivered (the branch's work; PR at filing) |
| inform7-godot#21 / #20 (Call/frame) | the stub machinery R-1 extends | delivered — closed |
| funcs.c (`.tools/ref-terp/src/glulxe/`) | `pop_callstub_string` semantics source | present |
| string.c (`.tools/ref-terp/src/glulxe/`) | Filter/E1 semantics source | present |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1 |
| R-2 | SC-2, SC-3 |
| R-3 | SC-4 |
| R-4 | SC-2, SC-3 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| string.c Filter/E1/stream_num arms | code | `.tools/ref-terp/src/glulxe/string.c` | read this session (2027-01-01) |
| funcs.c stub machinery | code | `.tools/ref-terp/src/glulxe/funcs.c` | named at #20/#21 delivery; full read at this record's entry |
| The delivered classes' recorded pointers | repo doc | `vm/CallOps.gd`, `vm/StringOps.gd` class docs | read this session (2027-01-01) |
| Plan inform7-godot#24 §5 D-1 | repo doc | `dev/addons/glulxe_gd/.issues/24/plan.md` | read this session (2027-01-01) |

## 8. Cost Frame

- **SC-1** — acting costs one stub-machinery port; skipping it accepts a permanently
  pending print chain.
- **SC-2** — acting costs one Filter-mode harness; skipping it accepts filtered-I/O
  stories fataling where the reference prints.
- **SC-3** — acting costs one indirect-reference harness; skipping it accepts
  abbreviation-subcall stories fataling mid-decode.
- **SC-4** — acting costs one harness re-run; skipping it accepts a regression in the
  delivered Glk/None surface.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| String-on-string call stub while printing a number | The verbatim fatal (string.c 193). |
| Nested C-string/unicode leaves inside E1 trees | Reference expansion order. |
| Filter functions that print | The reference's recursion (the C chains stubs — parity). |

## 10. Completion gate

Every success criterion SC-1 through SC-4 passes before this deliverable is complete;
partial completion is not permitted.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
