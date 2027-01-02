# Implementation Plan — inform7-godot#28 (M1 Integration — minimal Glk slice + banner→quit transcript gate)

## 1. Goal

Implement `.issues/28/spec.md`: the M1 integration unit — a minimal headless Glk
slice in `glk/GlkShim.gd` (headless output buffer + `put_char` 0x0080,
`select` 0x00C0, `exit` 0x0001) reached via the `op_glk` (0x130) opcode row,
the composition wiring that replaces #24's interim emission fatal with the
shim's buffer methods, a library-free micro "banner + quit" story under
`test/games/`, and the integration gate harness that runs the story headless
on both the port and the reference interpreter (`.tools/ref-terp/bin/glulxe`)
and asserts a byte-identical transcript (SC-3, the M1 exit gate) plus the
select-resolves-to-quit outcome (SC-4). The 0x130 dispatch routes through
glulxe glkop.c's op_glk semantics (selector id, arg count, args-array read
from VM memory; the C store rule for the selector's return value). Answers
the umbrella `inform7-godot#17` dependency-order item 11.

## 2. Execution surface

- Repo: the `inform7-godot` submodule (session path `dev/addons/glulxe_gd`);
  branch `feature/28-m1-integration-glk` off the submodule trunk tip, created
  per the `git-workflow-branch` card (trunk freshness verified live at that
  step, before branching).
- Files touched: `glk/GlkShim.gd` (the minimal slice: buffer + 3 selectors,
  replacing the `select()` push_error stub), `vm/GlulxeVM.gd` (0x130
  registration + shim construction + the #24 interim callables' replacement),
  `test/m1/glk_shim_test.gd` (new), `test/games/m1_banner_quit/m1_banner_quit.inf`
  + `test/games/m1_banner_quit/README.md` (new), `test/harness/m1_gate.gd`
  (new).
- Environment: the parent rig `scripts/godot.sh --headless --script …`
  (the sanctioned build/test surface); the reference oracle
  `.tools/ref-terp/bin/glulxe`; the provisioned Inform 6 route
  `.tools/inform/bin/inform6 -G` for the story build (the glulxercise
  precedent — library-free assembler story, provenance README beside the data);
  the story build output lands in the parent's gitignored `dev/builds/` and
  is never committed; editor-generated `*.uid` files stay untracked (the
  existing convention).
- Boundary exclusions (each with its ground):
  - The full Glk selector surface, visual `RichTextLabel` rendering, and the
    line/char event loop stay M2 (spec §2) — only the headless slice lands;
    unknown selectors at op_glk dispatch surface the C-parity fatal, never an
    invented silent path.
  - The detrandom glulxercise transcript gate stays M2 (spec §2); M3 keeps
    save/restore/undo (spec §2).
  - No parent-repo surface is changed — `scripts/run_tests.sh` stays the
    turn-diff stub, the transcript gate rides this plan's harness through
    `scripts/godot.sh` (the #27-plan precedent: the parent's pointer capture
    happens in a parent-repo cycle).
  - No submodule pointer bump or parent-repo change rides this work.
  - No wiki refresh inside this cycle — the agent's evergreen consumer-wiki
    duty runs after the work lands (a post-merge surface, not a plan item).

## 3. Items

**Item 1 — SC-1 (the minimal Glk slice: buffer, put_char, select, exit, wired
into the 0x130 op_glk dispatch; the #24 seam wired).**

- **Deliverable**: `glk/GlkShim.gd` gains the headless output buffer (a
  `PackedByteArray` accumulator with a drain-to-transcript accessor) and the
  selector surfaces from cheapglk `gi_dispa.c` (the shim doc's ID source of
  truth) — **amended 2027-01-02 (the implementation-cycle re-evaluation pass;
  the R-1 amendment, oracle's current-stream semantics)**: the three named
  selectors plus the stream-context pair, `put_char` 0x0080 (the byte door —
  mask & 0xFF, append; no
  VM-memory write), `select`
  0x00C0 (on a no-input headless run resolves to the zero event —
  evtype_None 0, the C's gli_event_clearevent; glk.h carries no quit
  evtype, so the spec edge case's "quit" is the resolution-enabler: the
  wait resolves and the story's @quit lands — replacing the push_error
  stub), `exit` 0x0001 (lands the
  terminal stop; in C glk_exit never returns), plus `window_open` 0x0023
  and `set_window` 0x002F as headless buffer-context establishment
  (window_open registers the context — the headless shim carries no window
  objects beyond the buffer context; set_window selects it; glk_put_char
  with no established context is a silent no-op at cgstream.c 636–639
  parity, gli_currentstr NULL until set_window). Plus the unichar emission
  route into the buffer (UTF-8 bytes; glkio_unichar_han_ptr parity at the
  buffer layer, the GLK_MODULE_UNICODE "no-shim fallback" site #24 named
  D-4) — a buffer method, not a selector row. `vm/GlulxeVM.gd`: constructs
  the shim at composition, registers 0x130 routing glulxe's op_glk semantics
  verbatim (exec.c 650–661 + glkop.c: loads[0] selector id, loads[1] arg
  count, pop_arguments(count) off the VM stack; select writes the
  event-struct fields to the struct address —
  the full-dispatcher struct handling
  (gi_dispa.c 992–996: evtype, win, val1, val2); the store rule is
  unconditional: the Store operand receives the
  selector's return value on every dispatch, and that value is 0 for the
  void selectors put_char and select because perform_glk's retval is preset
  0 and those cases return without setting it; glk_exit 0x0001 precedes any
  store — the terminal stop, C's never-return; WrongArgNum parity at
  "Wrong number of arguments to Glk function." and unknown-selector parity
  at "Unknown Glk function.", glkop.c; the stream-context selectors
  0x0023/0x002F route through the shim's context surface), and replaces the
  #24
  interim fatal callables with the shim's buffer methods (the seam the #24
  class doc assigned this record). Harness file `test/m1/glk_shim_test.gd`
  (pr-validation, per-spec tag `pr-validation-ig28`): the fabricated-image
  decoded-route precedent — a start function driving @glk 0x0080 lands the
  byte in the buffer; the StringOps seam (with iosys set to Glk) lands
  streamchar output in the buffer; the selectors resolve on the shim
  object (select resolves with the zero event on the no-input run, never
  blocking; the silent no-op of put_char with no established context;
  terminal stop on exit; the context pair registers and selects).
- **RED**: the harness run fails — a decoded @glk 0x0080 aborts today: 0x130
  is unregistered (the composition fatal "Illegal or unimplemented opcode"),
  the shim has no buffer to land a byte in, and the #24 seam emits the
  interim fatal ("headless output buffer pending, inform7-godot#28").
- **GREEN**: the surfaces + wiring above; the harness run passes.
- **Tier marks**: `test/m1/glk_shim_test.gd` authored `pr-validation`, tag
  `pr-validation-ig28` (code-specific change test for this unit; runs at
  PR-check time only via `scripts/godot.sh --headless --script`).
- **Instrument**: the `glk_shim_test.gd` harness run + the structural read of
  `glk/GlkShim.gd`/`GlulxeVM.gd` (SC-1's four surfaces exist and are wired
  into the 0x130 dispatch).
- **Guard**: every existing `test/m1/*` suite stays green (the registry's
  other 0x-prefixed rows are untouched); the guard's instrument is the
  existing suites re-run after the item's GREEN.

**Item 2 — SC-2 (the micro banner+quit story, built by the provisioned
Inform 6 route).**

- **Deliverable**: `test/games/m1_banner_quit/m1_banner_quit.inf` — a
  library-free inform6 Glulx story (the glulxercise precedent): sets iosys to
  Glk (2) via @setiosys, establishes the headless output context —
  glk($0023) window_open on a TextBuffer
  window, glk($002F) set_window (the oracle's current-stream gate
  cgstream.c 1492/636–639: without it the oracle discards put_char
  silently) — prints a fixed
  banner (one byte via @streamchar —
  the StringOps seam exercised in the gate run — the remaining bytes via
  @glk 0x0080), calls @glk 0x00C0 (select) on a 4-word event struct, then
  executes @quit (0x120); no input is requested or handled (the no-input
  run the spec names). The story's arc under the port is the spec edge
  case's own: banner → select resolves (the zero event) → @quit. The
  oracle's post-banner behavior is its documented no-input-select
  wait-forever form (cheapglk cgmisc.c 93–96: with no pending input request
  glk_select never returns) — item 3's capture accounts for it; the story
  emits the banner fully before the select call, so both interpreters'
  stdout carry exactly the banner prefix. `test/games/m1_banner_quit/README.md` carries the
  provenance beside the data (repo convention). Built via
  `.tools/inform/bin/inform6 -G m1_banner_quit.inf` → parent
  `dev/builds/m1_banner_quit.ulx` (gitignored).
- **RED**: the build fails — no story source exists under `test/games/` for
  the gate story, so SC-3's input is absent.
- **GREEN**: the story source + README land; the build run produces the
  `.ulx`.
- **Tier marks**: the item authors no test file; the instrument class is a
  fact check (build-run artifact).
- **Instrument**: the provisioned route's build command on the authored
  source, asserting `dev/builds/m1_banner_quit.ulx` exists.
- **Guard**: none at risk — new file surface only; the item changes no
  runtime code. (Recorded as its own content: a no-risk surface.)

**Item 3 — SC-3 + SC-4 (the integration gate harness: two interpreter runs,
byte-identified transcript, select-resolves-to-quit).**

- **Deliverable**: `test/harness/m1_gate.gd` (SceneTree harness, the
  rng_test precedent; pr-validation, tag `pr-validation-ig28`), run via the
  parent rig with OS args (story path, reference binary path). It (a) runs
  the reference `.tools/ref-terp/bin/glulxe` on the story with a bounded
  capture: `/bin/sh -c "timeout 15 <ref> <story> < /dev/null"` — the oracle's
  no-input select never returns (cgmisc.c 93–96's documented wait-forever
  form, the source the round-2 review grounded), so the reference capture is
  the run's partial stdout under a stated kill bound; the story emits the
  banner fully before select, so the captured prefix is exactly the banner
  bytes, and the bounded-run disposition (timeout's kill exit) is recorded
  as part of the harness's evidence, not a pass condition — (b) loads the
  same `.ulx` in the composed GlulxeVM and runs it headless with the shim —
  the story-run
  entry path allocating the stack plane per setup_vm parity
  (`state.stack.resize(state.stacksize)`, the glulx_malloc(stacksize)
  analogue; the recorded #27-plan deferral assigning the run-path allocation
  to this record), then draining the buffer
  as the port transcript, (c) asserts the two transcripts byte-identical
  (SC-3 — zero divergence, the banner prefix both interpreters emit) and
  (d) asserts the select resolution: the run
  ended on op_quit (the composition's done state — the #27 plan's
  `done_executing` → stopped loop wiring is already delivered and
  unmodified) with no input event
  pending, the wait having resolved — not blocked (SC-4; port-side only —
  if the port's select blocked the way the oracle's does, SC-3's diff against
  the oracle's equal partial transcript would stay empty, and this
  completion assertion is what catches it). Transcript
  artifacts land in gitignored `dev/builds/` and are never committed.
- **RED**: the gate harness does not exist, so the composed two-run
  transcript diff cannot run at all — the SC-3/SC-4 assertions' instrument is
  absent (no port transcript capture exists today); the cycle's RED is the
  unrunnable gate (the instrument-absent state is the current behavior).
- **GREEN**: the harness lands; the run-entry composition this plan owns
  (the stack-plane allocation stated above, the record's assigned handoff)
  is part of the item; any further composition gap the run surfaces (fixed
  strictly within the 0x130/shim composition surfaces this item's run
  exercises — the op_glk struct-store, selector-return, and stream-context
  handling; never an
  unrelated opcode family) is remediated; the harness run exits 0 with both
  transcript artifacts recorded.
- **Tier marks**: `test/harness/m1_gate.gd` authored `pr-validation`, tag
  `pr-validation-ig28` (runs at PR-check time only; never a default run).
- **Instrument**: the gate harness run (both runs + the diff + the SC-4
  assertion in one executed pass) — the behavioral evidence for SC-3 and
  SC-4.
- **Guard**: `test/m1/glk_shim_test.gd` and the existing suites stay green
  after the item's composition fixes (re-run as the guard's instrument).

## 4. Dependency order

1 → 2 → 3. Item 1 lands the dispatch + surfaces the gate story's bytes and
select wait flow through (its RED/GREEN run independently of any story
source); item 2 needs no runtime surface (build only) but produces the
`.ulx` item 3's two runs consume; item 3 needs items 1 and 2 complete —
its two runs execute the story's 0x130 dispatch, the #24 seam wiring, and
the built story image against the composed VM. No item's RED or GREEN
depends on a later item; no cycles. The spec's stacking record states no
required order beyond this spec-set (all sibling sub-specs delivered — the
spec's dependency table records their PASS rounds).

## 5. Deferrals

- The full Glk selector surface (line/char events, windows, streams beyond
  the buffer layer), visual rendering — roadmap M2 (spec §2). Unknown
  selectors at 0x130 dispatch surface the C-parity fatal ("illegal or
  unimplemented"), the honest-absence behavior the shim doc states.
- The detrandom glulxercise transcript gate — roadmap M2 (spec §2).
- Save/restore/undo — roadmap M3 (spec §2).
- Items this plan owns rather than defers, from the #27-plan's recorded
  handoff (round-3 PASS record): the story-run entry path's stack-plane
  allocation (setup_vm parity) and the `done_executing` → stopped loop
  wiring. The loop wiring is already delivered on trunk (GlulxeVM's
  `_on_control_done` sets `stopped`; the #27 cycle landed it) and item 3
  leaves it unmodified; the stack-plane allocation is item 3's deliverable.
- GLK_MODULE_UNICODE presence reporting (gestalt_Diminish etc.) — the
  gestalt surface already landed records its honest answer; the unichar
  fallback's "present?" route stays below the seam's buffer layer here
  (the #24 record's D-4: #28 owns the buffer layer; Unicode module dispatch
  is M2's selector surface).
- The parent-repo pointer capture and any parent-surface change (e.g.
  `run_tests.sh`'s stub) — a parent-repo cycle outside this plan (the #27
  precedent).

No deferred decision lacks a stated route. The story's banner byte content
and emission order are resolved by the story source itself (item 2), not
deferred; the op_glk store rule's exact reading is pinned to exec.c
650–661 + glkop.c's perform_glk (stated in item 1's deliverable, the
verbatim-parity discipline — the #27 `perform_verify` precedent), not
deferred.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| Item 1 | SC-1 |
| Item 2 | SC-2 |
| Item 3 | SC-3, SC-4 |

Every SC (SC-1–SC-4) is covered by at least one item; no item lacks a trace.

## 7. Verification summary

- Item 1: `test/m1/glk_shim_test.gd` (authored, `pr-validation-ig28`) + the
  structural read (SC-1's stated instrument).
- Item 2: the build-run fact check (`.ulx` produced; no authored test).
- Item 3: `test/harness/m1_gate.gd` (authored, `pr-validation-ig28`) — the
  composed behavioral run producing SC-3's zero-divergence diff and SC-4's
  select-resolution fact in one executed pass.
- Cycle-time runs: items 1 and 3's harness runs + the item 2 build run (the
  RED→GREEN evidence). PR-check time: the two `pr-validation-ig28` harnesses
  run once for this PR only (their tier placement); the existing `test/m1/*`
  suites and `rng_test.gd` re-run as the guards. The two authored harness
  files are the plan's only test artifacts; no other test is authored.
- Closed-set account of unobserved failure modes: a story whose banner bytes
  drifted from the port's emission — observed by SC-3's diff; an op_glk
  struct-store or selector-return defect — observed by SC-3's composed run
  and SC-4's end-on-quit fact; a port whose select never resolves (the
  blocking failure mode) — SC-3's diff would stay empty against the
  oracle's equal partial transcript (the oracle's own wait-forever select,
  cgmisc.c 93–96), so SC-4's composed-run completion assertion (ends on
  op_quit, no input pending) is the observing instrument; a latent
  composition gap outside the three touched surfaces (e.g. a non-gate
  selector the story never invokes) —
  unobservable by these instruments by spec design, routed by the M2
  selector-surface work (the spec §2 boundary); harness-only assertion gaps
  (a claim the harness asserts but the code does not honor) — routed by
  reviewer judgment at this plan's validation dispatch and the `verify`
  card's fresh-context review.

## 8. Status boundary

No status, progress, or completion fields appear in this plan; implementation
state lives in the pipeline and the per-issue validation record.
