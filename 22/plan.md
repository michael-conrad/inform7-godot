# Plan — inform7-godot#22: M1 copy/load/store/stack family (`vm/OperandOps.gd`)

## 1. Goal

This plan delivers the M1 copy/load/store/stack family for the pure-GDScript Glulx
runtime: `vm/OperandOps.gd` (18 opcodes, 0x40–0x54 — `copy`…`stkcopy`), registered
in `GlulxeVM.gd`'s dispatcher, verified by a per-spec harness
(`test/m1/operand_ops_test.gd`). It answers inform7-godot#22's spec (validated
PASS, round 2, 2026-12-30) and completes one family row of the umbrella
(inform7-godot#17). The foundation it builds on — `GlulxMemory`, `MachineState`,
`StoreTarget` (including `store_operand_s`/`store_operand_b`), `OperandTable`
(rows 0x40–0x54 including the copys/copyb arg-size variants) — was delivered by
inform7-godot#18 (closed, completed 2026-12-31).

## 2. Execution surface

- **Repository:** the plugin submodule `dev/addons/glulxe_gd` (its own git repo,
  remote `github.com/michael-conrad/inform7-godot`). Branch:
  `feature/22-m1-operand-ops`, cut from the submodule trunk tip (verified live at
  branch time per the git-workflow-branch card). The parent repo records the
  pointer bump after the submodule PR merges.
- **Build/test framework (exclusivity floor):** all engine calls run through the
  parent framework — `scripts/provision-godot.sh` first on a fresh session,
  then `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/operand_ops_test.gd`.
  No submodule-local or ad-hoc engine invocation.
- **Reference ground (read-only):** `.tools/ref-terp/src/glulxe/exec.c`
  (opcode cases at lines 377–547) and `operand.c` (`store_operand_s` at 631,
  `store_operand_b` at 663) — never edited to make an assertion pass.
- **Pre-existing dirty working-tree state** (present before this cycle's branch,
  not part of this work, never staged into its commits): the modified
  `docs/spec/glulxe-port-notes.md`, the untracked Godot-generated `*.uid`
  sidecars (all previously committed files' sidecars are untracked by
  convention), and the untracked `test/scratch_probe.gd`.
- **Boundary exclusions** (each with ground):
  - `OperandTable.gd` — untouched: #18 delivered the rows this family dispatches
    (0x40–0x54, including arg-size 2/1 for copys/copyb), verified present at
    planning time.
  - `StoreTarget.gd`, `GlulxMemory.gd`, `MachineState.gd` — untouched: the
    store variant methods and memory primitives this family needs are #18
    deliverables.
  - The `GlulxeVM.gd` edit is purely additive (construction, signal connection,
    18 registration rows + wrappers); the dispatch loop, `_parse_arguments`, and
    the `register`/`register_store` machinery are untouched — #19/#20/#21 each
    landed the same additive shape without structural edits.
  - No stream, heap, or search opcode work — each owns its family sub-spec
    (spec §2).
  - The dirty working-tree files above.
- **Impact enumeration — non-code surfaces reached:** two evergreen consumer
  wikis, each a foreign clone of the workspace's gitignored `.tools/wikis/`:
  - **Submodule wiki** (`inform7-godot.wiki.git` → `.tools/wikis/inform7-godot.wiki/`,
    dev/addons/glulxe_gd/AGENTS.md's evergreen duty): its derived sources of
    truth include **`vm/GlulxeVM.gd` — a surface this plan edits** (item 1's
    registration rows, construction, signal connection) — plus `docs/roadmap/`.
    At implementation completion the wiki's GlulxeVM/opcode-coverage and M1
    status claims are checked against the delivered change and refreshed by
    direct commit to its single default branch on divergence (no feature
    branches, no PRs, no force-push; sync-before-edit, verify-before-push; the
    wiki-operations card governs any edit).
  - **Parent wiki** (`inform7-godot-dev.wiki.git` →
    `.tools/wikis/inform7-godot-dev.wiki/`, the parent AGENTS.md's evergreen
    duty): no in-tree source it derives from
    (`docs/godotengine-directory.md`, `docs/repo-setup.md`, the submodule's
    `docs/roadmap/`) is touched by this change, so at implementation
    completion the check is narrower — any parent-facing M1 opcode-coverage or
    status claim this change makes stale is refreshed by direct commit to its
    default branch on divergence (same card).
  The other non-code routes are named in their sections: the spec §1
  reconciliation (§5 below), the parent pointer bump (§2 above, post-merge),
  the test file (§7 below).

## 3. Items

### Item 1 — Scaffold `OperandOps.gd` + router registration (SC-1)

- **Deliverable:** new `vm/OperandOps.gd` — `RefCounted`; `_init(state: MachineState, p_store: StoreTarget)`; a `fatal(message: String)` signal (the `StoreTarget`/`ArithmeticOps`/`CallOps` forwarding precedent, connected in `GlulxeVM._init` to `_on_store_fatal`); the 18 named methods in the value/side-effect split — *value* (return the store value; 11: `copy`, `sexs`, `sexb`, `aload`, `aloads`, `aloadb`, `aloadbit`, `stkcount`, `stkpeek`, `copys`, `copyb`), *side-effect* (return nothing, mutate memory/stack; 7: `astore`, `astores`, `astoreb`, `astorebit`, `stkswap`, `stkcopy`, `stkroll`). The `copys`/`copyb` routing note: they are value opcodes per the spec's 11/7 split, but their stores are handler-owned — registered through the store-class registry (the `_op_call` precedent) and applied via `StoreTarget.store_operand_s`/`store_operand_b` themselves, because R-2 pins the clamped variants (desttype 1/2 write 2/1 bytes; the router's generic store step applies `store_operand` only). Scaffolded bodies raise the family fatal with an "unimplemented" message; memory/stack bodies are implemented in items 2–4. Router rows: wrappers in `GlulxeVM.gd` unpack the Load array onto the named methods (the `_op_add`/`_op_random` precedent); value rows registered via `register`, copys/copyb via `register_store`; all 18 rows land in this item.
- **RED:** the harness file authored in this item — written against current behavior — fails before GREEN because: (a) `preload("res://addons/glulxe_gd/vm/OperandOps.gd")` fails (the file does not exist); (b) the structural fact-check assertions — the class is `RefCounted`, and its `get_method_list()` carries exactly the 18 named methods — cannot pass; (c) executing any of the 18 opcodes in a fabricated machine hits the unregistered-opcode fatal ("Illegal or unimplemented opcode: …"), and the harness asserts each of the 18 opcodes reaches a handler instead — distinguished from the unregistered fatal by the message emitted.
- **GREEN:** create the class with the split, construct the instance once in `GlulxeVM._init` beside the sibling families, connect the `fatal` signal, and land the 18 registration rows.
- **Tier marks:** `test/m1/operand_ops_test.gd` — `pr-validation` tier, per-spec tag `pr-validation-ig22` (runs at PR-check time only via the parent rig; `m1` family tests, matching the #18/#19/#20/#21 placement). Sections carried forward by items 2–4 join the tag.
- **Instrument:** the parent-framework harness run (`scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/operand_ops_test.gd`) exiting zero with no FAIL lines; the RED run first (assertions fail), then the GREEN run (same file passes).
- **Guard:** the harness asserts a delivered family row still dispatches (0x10 `add` executes and stores its result) — the `GlulxeVM.gd` edit is additive registration, and the guard observes no existing row displaced.

### Item 2 — Copy + sign-extension + memory load/store arithmetic (SC-2)

- **Deliverable:** bodies for `copy`, `copys`, `copyb`, `sexs`, `sexb`, `aload`, `aloads`, `aloadb`, `astore`, `astores`, `astoreb`. Semantics per exec.c: `copy` returns its Load value (the router applies `store_operand`); `copys` masks `& 0xFFFF` and `copyb` masks `& 0xFF`, then stores through the StoreTarget clamped variants (desttype 1 → `MemW2`/`MemW1`, desttype 2 → `StkW2`/`StkW1` at localsbase, desttype 3 → four-byte push, desttype 0 → discard, unknown → fatal — operand.c lines 631–693); `sexs`/`sexb` sign-extend 16/8 bits before returning; `aload`/`aloads`/`aloadb` read via `GlulxMemory.read4/read2/read1` at `base + scale*index` (scale 4/2/1); `astore` family write via `write4/write2/write1` at the same arithmetic.
- **RED:** the harness's memory-family section, added to the tagged file in this item, fails against the scaffolded stubs: reference asserts fail because every body raises the "unimplemented" fatal. The section asserts, on a fabricated 256-byte big-endian memory: `aload` scale 4/2/1 reads reference values; `astore` family writes byte patterns back; `sexs`/`sexb` extend positive and negative inputs (`sexs` 0xFF80 → 0xFFFFFF80, `sexs` 0x007F → 0x0000007F, `sexb` 0x80 → 0xFFFFFF80, `sexb` 0x7F → 0x0000007F); `copy` round-trips; `copys`/`copyb` store the clamped width at desttype 1/2 and push four bytes at desttype 3.
- **GREEN:** implement the 11 bodies verbatim from exec.c; memory access exclusively through `GlulxMemory`; value wraps through `state.mem.mask32` where the reference wraps (`glui32` arithmetic).
- **Tier marks:** extends the `pr-validation-ig22` sections in `test/m1/operand_ops_test.gd` (no new test file; scratch probes stay out).
- **Instrument:** the parent-framework harness run; the RED run fails the new section only, then the GREEN run passes the full file (item 1's sections included).
- **Guard:** items already delivered above — the harness's item-1 sections re-run unmodified in the same file.

### Item 3 — Bit-indexed variants (`aloadbit`/`astorebit`) (SC-3)

- **Deliverable:** bodies for `aloadbit`/`astorebit` per exec.c lines 429–476: `val1 = vals0 & 7`; positive `vals0` → `value += (vals0 >> 3)`, negative → `value -= (1 + ((-1 - vals0) >> 3))`; `aloadbit` returns 1/0 by `(Mem1(value) & (1 << val1))`; `astorebit` sets/clears that bit in the existing byte (`val0 |= (1 << val1)` / `val0 &= ~((1 << val1))`) and writes back through `MemW1`. The bit-index operand `vals0` reads its decoded Load value through the signed-32 view — the reference declares it `glsi32` (exec.c line 32) against `inst[].value`'s `glui32` — so a decoded high-bit operand (e.g. 4-byte constant `0xFFFFFFF8`) reaches the negative branch; GDScript delivers that view with the `_op_random` reinterpretation precedent (`>= 0x80000000` → `- 0x100000000`).
- **RED:** the harness's bit-variant section, added in this item, fails against the stubs (fatals on first call). It asserts across all `(vals0 & 7)` bits 0–7 on a fabricated byte, plus the negative-offset case — e.g. `vals0 = -9` reads the byte at `base - 2`, bit 7 — including one decoded-path negative: a 4-byte constant `0xFFFFFFF8` load (the signed view −8 → `base - 1`, bit 0) so the negative branch is exercised through a decoded high-bit operand, not only direct calls; and `astorebit` set/clear/idempotence (set then clear restores the original byte).
- **GREEN:** implement the two bodies verbatim; note GDScript's arithmetic shift on negative values keeps `(vals0 >> 3)` floor-division parity, as in the reference.
- **Tier marks:** extends the `pr-validation-ig22` sections (no new tier, no new file).
- **Instrument:** the parent-framework harness run (RED fails the new section only; GREEN passes the full file).
- **Guard:** the harness's item-1 and item-2 sections re-run unmodified; `astorebit`'s read-modify-write asserts it never disturbs the sibling bits of its byte (the item's own negative-space assert).

### Item 4 — Stack operations (SC-4)

- **Deliverable:** bodies for `stkcount`, `stkpeek`, `stkswap`, `stkcopy`, `stkroll` per exec.c lines 478–547, guard ordering verbatim. The stack-op operands `vals0`/`vals1` read their decoded Load values through the **signed-32 view**: the reference declares them `glsi32` (exec.c line 32) while `inst[].value` is `glui32`, so a decoded operand with the high bit set (e.g. 4-byte constant `0xFFFFFFFF`) arrives negative wherever the glsi32 view applies — `stkcopy`'s and `stkroll`'s count operands, `stkroll`'s `vals1`, and `stkpeek`'s count (the same `vals0` view; exec.c 482–484: the `*4` product wraps through the glui32 arithmetic and its reinterpretation can be negative — the `.value * 4` wrap then the `vals0 < 0 ||` leg of the range guard fires the identical "Stkpeek outside current stack range." message; the arithmetic is ported verbatim with the sign view) — the "Negative operand" guards of `stkcopy`/`stkroll` are live, reachable paths. GDScript delivers the same view with the `_op_random` reinterpretation precedent (values `>= 0x80000000` become `- 0x100000000`), applied at exactly those points: the `stkcopy`/`stkroll` count operands, `stkroll`'s `vals1`, and `stkpeek`'s count operand. `stkcount` returns `(stackptr - valstackbase) / 4`; `stkpeek` computes `vals0*4` (32-bit wrap via `mask32`), fatals "Stkpeek outside current stack range." when out of `[0, stackptr - valstackbase)`, else returns the stack-plane word at `stackptr - (vals0 + 4)`; `stkswap` fatals "Stack underflow in stkswap." when `stackptr < valstackbase + 8`, else swaps the top two words; `stkcopy` guards negative operand → "Negative operand in stkcopy.", zero → no-op, then "Stack underflow in stkcopy." / "Stack overflow in stkcopy.", else copies the top `vals0` words and advances `stackptr`; `stkroll` guards negative → "Negative operand in stkroll." and underflow, no-ops on `vals0 == 0`, applies the reference's two-case `% vals0` arithmetic (`vals1 > 0`: `vals1 = vals1 % vals0; vals1 = vals0 - vals1`; else `vals1 = (-(glui32)vals1) % vals0` — not host `%`; the `-(glui32)vals1` cast means the magnitude is taken over the unsigned view, verbatim in GDScript via `mask32(-vals1)` then host `%` on non-negative operands), no-ops on 0, else rotates the block (the rotation loops, exec.c 538–546). Stack-plane words read/write big-endian through the family's own private helpers (the `CallOps` `_stk_read*`/`_stk_w*` precedent — the fit: stack-plane big-endian access is the requirement, and no existing public surface owns it).
- **RED:** the harness's stack section, added in this item, fails against the stubs. It asserts on a fabricated stack plane: `stkcount` counting a pushed-word stack; `stkpeek` at offsets 0 and depth-1 plus its out-of-range fatal, including the decoded wrap case (a 4-byte `0xFFFFFFFF` count fires the same "Stkpeek outside current stack range." message through the `vals0 < 0` leg); `stkswap` swapping a two-word stack and its underflow fatal; `stkcopy` duplicating the top two words (stackptr advances) plus its underflow and overflow fatals; `stkroll` rolling up 1 and rolling by a multiple of the block size (no-op), a negative `vals1` case, and its fatals; the negative-operand fatals fired by direct method calls with negative arguments **and** through the decoded path — a 4-byte constant `0xFFFFFFFF` load reaching `0x54` (`stkcopy`) fires its negative-operand fatal, and a decoded negative `stkroll` roll amount exercises its two-case arithmetic branch — so the guards are observed through the same instrumented route the reference reaches them, not only direct calls.
- **GREEN:** implement the five bodies verbatim from exec.c, including the fatal-message strings exactly.
- **Tier marks:** extends the `pr-validation-ig22` sections (no new tier, no new file).
- **Instrument:** the parent-framework harness run (RED fails the new section only; GREEN passes the full file). The fatal asserts observe the family `fatal` signal's emitted message via the harness's collected-fatal pattern (the #18 harness's `fatals` array precedent).
- **Guard:** the harness's item-1..item-3 sections re-run unmodified. Post-cycle, the turn-diff acceptance gate (roadmap M1 gate) exercises these opcodes inside decoded instruction streams against the reference interpreter — the cross-opcode decode interaction this direct-method harness does not observe.

## 4. Dependency order

1. Item 1 → items 2–4: the class, registration rows, and harness file exist only after item 1; every later item's RED (scaffolded stubs raising "unimplemented") is item 1's GREEN precondition, and the harness file accumulates sections in commit order.
2. Item 2 → items 3–4: the memory-access bodies (items 2) and stack bodies run against `GlulxMemory`/`MachineState` behavior that item 2's asserts pin first; `stkpeek`-family asserts reuse the harness's fabricated-machine fixtures introduced in item 2's section.
3. Item 3 → item 4: no code dependency (disjoint bodies); ordered only by harness-section accumulation — either tail order is valid, and this ordering is stated as the run order.

No cycles: no item's RED or GREEN depends on a later item.

## 5. Deferrals

No deferred decisions. Note recorded here: the spec §1's descriptive grouping places `copys`/`copyb` among the router-stored value opcodes, while R-2 pins `store_operand_s`/`store_operand_b` — the router's generic store step applies `store_operand` only, so these two rows route through the store-class registry (the `_op_call` precedent) and the family applies the clamped variants. This satisfies R-2/exec.c exactly; at implementation completion the operative-truth amendment duty (issues-card §7 staleness class) reconciles the spec §1 sentence in place, recording what the delivered work established — a record keeping, never a behavior decision (R-2 already decided it).

## 6. Traceability

| Item | SC(s) |
|------|-------|
| 1 | SC-1 |
| 2 | SC-2 |
| 3 | SC-3 |
| 4 | SC-4 |

Every spec SC (SC-1..SC-4) is covered by exactly one item; every item traces to exactly one SC. R-1..R-5 map to the SCs per the spec's §6 table.

## 7. Verification summary

- **Authored tests:** one file, `test/m1/operand_ops_test.gd` — `pr-validation` tier, per-spec tag `pr-validation-ig22`, runs at PR-check time only (PR-check command: the harness run above), dispositioned at merge per the test-discipline card. No smoke or regression additions are authored this cycle: the family's existing-behavior guards are the #18/#19/#20/#21 harness sections' reruns, not new general-regression files.
- **Cycle-time verification:** each item's RED run then GREEN run of the harness, output captured in the cycle record; the full-file pass at each item's GREEN is also the PR-check run for that stage.
- **Failure modes the instruments do not observe, closed by stated routes:**
  - Cross-opcode decode interactions and end-to-end stream behavior (the harness exercises direct method calls and single decoded opcodes on a fabricated machine, not composed programs) → closed at the roadmap M1 turn-diff acceptance gate (transcript/resource diff against the reference interpreter).
  - Test-file scope or classification defects (a code-specific test riding a default run, or vice versa) → closed by the fresh-context validation dispatch's judgment at plan validation and PR review.
  - Semantic divergence on input shapes the asserts do not sample (unusual masks, wrap edges) → closed by the verbatim-port review at PR review and by the M1 acceptance gate.
  - Reading-only errors (a mis-asserted expectation that matches a typo'd implementation) → closed by the fresh-context validation dispatch and PR review; the reference ground is the file, not the implementer's recall.

## 8. Status boundary

No status fields, completion markers, or progress indicators are carried in this plan; state lives in the pipeline and the issue's validation record.

## 9. Adoption posture

Authored new under the current standards (2027-01-01); no retired machinery (step-indicator annotations, phase tables, per-phase files, Z3 contracts) appears in this plan.
