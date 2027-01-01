# Plan — inform7-godot#23: M1 Heap family (`vm/HeapOps.gd` — mzero/mcopy/malloc/mfree + heap.c allocator)

## 1. Goal

This plan delivers the M1 Heap family for the pure-GDScript Glulx runtime: `vm/HeapOps.gd`
(4 opcodes, 0x170–0x179 — `mzero` 0x170, `mcopy` 0x171, `malloc` 0x178, `mfree` 0x179) plus
heap.c's dynamic-allocation machinery (`heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start`
/`heap_get_summary`, block list, and the heap's internal memory-resize path), registered in
`GlulxeVM.gd`'s dispatcher and verified by a per-spec harness (`test/m1/heap_ops_test.gd`).
It answers inform7-godot#23's spec (validated PASS, round 3, 2026-12-30, zero findings) and
completes the umbrella's Heap family row (inform7-godot#17, dependency-order item 6). The
foundation it builds on — `MachineState` (registers, incl. `endmem`/`origendmem`),
`GlulxMemory` (big-endian accessors over `PackedByteArray`, `mask32`), `StoreTarget`, the
router registry, and the operand table (rows 0x170/0x171/0x178/0x179 already present) — was
delivered by inform7-godot#18 (closed, completed 2026-12-31); families #19–#22 set the
delivery convention (class + wiring + rows + per-spec harness in one cycle).

## 2. Execution surface

- **Repository:** the plugin submodule `dev/addons/glulxe_gd` (its own git repo, remote
  `github.com/michael-conrad/inform7-godot`). Branch: `feature/23-m1-heap`, cut from the
  submodule trunk tip (verified live at branch time per the git-workflow-branch card; trunk
  tip at planning time: `937454c`). The parent repo records the pointer bump after the
  submodule PR merges (post-merge cleanup; no parent PR this cycle).
- **Build/test framework (exclusivity floor):** all engine calls run through the parent
  framework — `scripts/provision-godot.sh` first on a fresh session, then
  `scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/heap_ops_test.gd`.
  No submodule-local or ad-hoc engine invocation.
- **Reference ground (read-only):** `.tools/ref-terp/src/glulxe/heap.c` (full file —
  block list, `heap_alloc` merge-at-alloc walk, extension loop, carve/split,
  `heap_free` mark-and-clear, `heap_get_summary` on-demand array) and
  `.tools/ref-terp/src/glulxe/exec.c` lines 769–805 (`op_mzero`/`op_mcopy` byte loops,
  `op_malloc`/`op_mfree` delegations), `vm.c` lines 212–258 (`change_memsize` — the
  heap's `internal=TRUE` resize constraints) — never edited to make an assertion pass.
- **Pre-existing working-tree state, this cycle's content and excluded noise:**
  - `docs/spec/glulxe-port-notes.md` carries an uncommitted correction (landmine #4 — the
    heap free-block chain is host-side metadata, not VM-memory bytes). This correction is
    THIS spec's own audit round-1 remediation, made in the spec workflow (2026-12-30) and
    left uncommitted: it RIDES this cycle — item 1 stages it with the family's first commit.
    (Ground: spec §7 Documentation Sources row 3; audit validation.yaml round 1 remediation.)
  - Untracked Godot-generated `*.gd.uid` sidecars and `test/scratch_probe.gd` — not part of
    this work, never staged into its commits (in-tree convention: no `.uid` file is committed
    in the submodule repo; scratch probes stay out of test files).
  - The `.issues/` issue-store mount appearing untracked from the `main` worktree — the
    store lives on its own `issues-data` worktree; never staged.
- **Boundary exclusions** (each with ground):
  - `OperandTable.gd`, `GlulxMemory.gd`, `MachineState.gd`, `StoreTarget.gd` — untouched:
    the heap's operand rows are present (planning-time verified), and the memory/state
    primitives the family reads (`state.mem` accessors, `state.endmem`, `state.origendmem`,
    `mask32`) are #18 deliverables; the plan adds no method to them.
  - `heap_apply_summary` (heap.c 302–383) — not delivered: save/restore serialization is M3
    (spec §2 Not Included).
  - `op_gestalt`'s `MAllocHeap`/`MAlloc` selectors — Gestalt sub-spec (spec §2; they only
    read `heap_get_start()`).
  - The general (`internal=FALSE`) `change_memsize` path and `op_growmem` — a different
    future family; this plan implements only the heap's `internal=TRUE` resize route
    (vm.c 212–258), as heap.c calls it.
  - VM restart/startup wiring of `heap_clear` — the quit/verify/restart unit owns it
    (umbrella dependency item 10); this plan delivers `heap_clear` as the API the spec
    requires (R-1), not its call sites.
  - `origendmem` commit in `load_story`/restart — not touched: `state.origendmem` exists
    (MachineState, #18) and is read by the ported resize guards, but its commit currently
    lives nowhere in the port (restart wiring above will own it); under its `0` default the
    `< origendmem` guard is inert, exactly as the reference constraint is unreachable for
    heap-internal growth calls.
  - The dirty/noise working-tree items above.
- **Impact enumeration — non-code surfaces reached:** the submodule consumer wiki
  (`inform7-godot.wiki.git` → workspace `.tools/wikis/inform7-godot.wiki/`, foreign clone,
  the submodule AGENTS.md's evergreen duty): its derived sources of truth include
  `vm/GlulxeVM.gd` and `docs/roadmap/` — at implementation completion its GlulxeVM/opcode
  coverage and M1-status claims are checked against the delivered change and refreshed by
  direct commit to its single default branch on divergence (no feature branches, no PRs, no
  force-push; sync-before-edit, verify-before-push; the wiki-operations card governs any
  edit). `docs/spec/glulxe-port-notes.md` is staged as riding content (above), not a wiki
  source change. The parent wiki (`inform7-godot-dev.wiki.git` → workspace
  `.tools/wikis/inform7-godot-dev.wiki/`, the parent AGENTS.md's evergreen duty) derives
  from `docs/godotengine-directory.md`, `docs/repo-setup.md`, and the submodule's
  `docs/roadmap/` — none of these sources is touched by this change, so the parent wiki
  is not reached this cycle.

## 3. Items

### Item 1 — Scaffold `HeapOps.gd` + router registration + riding doc correction (SC-1)

- **Deliverable:** new `vm/HeapOps.gd` — `RefCounted`; `_init(state: MachineState)` (the
  composition-root injection shape: no `GlulxeVM` back-reference — umbrella R-4); a
  `fatal(message: String)` signal (the `StoreTarget`/`ArithmeticOps`/`CallOps`/`OperandOps`
  forwarding precedent, connected in `GlulxeVM._init` to the shared fatal surface); the 9
  named methods present with scaffolded bodies raising the family fatal with an
  "unimplemented" message (`mzero`, `mcopy`, `malloc`, `mfree`, `heap_alloc`, `heap_free`,
  `heap_clear`, `heap_get_start`, `heap_get_summary`); private block-list state declared
  (host-side, address-ordered, per spec KDD #1). No `heap_is_active` public method — the
  spec's function set is exactly 9 and `heap_start == 0` is the inactive check the reference
  itself uses. Router wiring in `GlulxeVM.gd`: `heap_ops = HeapOps.new(state)` construction
  beside the sibling families, `fatal` connection, and the 4 registration rows via wrappers
  unpacking the Load array onto the named methods (the `_op_add`/`_op_random` precedent) —
  all four in this item: `register(0x170, _op_mzero)` (side effect; loads [count, addr] →
  nothing), `register(0x171, _op_mcopy)` (side effect; [count, addrsrc, addrdest] →
  nothing), `register(0x178, _op_malloc)` (returns the address — the router applies the
  Store operand; [len] → value), `register(0x179, _op_mfree)` (side effect; [addr] →
  nothing). `register`, not `register_store` (malloc's Store operand is router-applied per
  the value/side-effect split — executive: R-3 "malloc SHALL return heap_alloc(len)'s
  address"). The stale GlulxeVM.gd file-map comment line ("heap.c 481 → VM-internal
  allocator (block chain lives IN VM memory)") is corrected in the same edit to the
  host-side-chain premise (ground: the spec's round-1 audit finding 1 and the port-notes
  correction riding this cycle). Riding content: the uncommitted
  `docs/spec/glulxe-port-notes.md` correction is staged into this item's commit.
- **RED:** the harness file `test/m1/heap_ops_test.gd`, authored in this item, fails before
  GREEN because: (a) `preload("res://addons/glulxe_gd/vm/HeapOps.gd")` fails — the file
  does not exist; (b) the structural assertions — the class is `RefCounted`, and its
  `get_method_list()` carries the 9 named methods — cannot pass; (c) dispatching each of
  the 4 opcodes (0x170/0x171/0x178/0x179) in a fabricated machine hits the unregistered-
  opcode fatal, and the harness asserts each reaches a family handler instead —
  distinguished from the unregistered fatal by the message emitted.
- **GREEN:** create the class with the scaffolded split, wire construction/signal, land the
  4 rows + wrappers, correct the file-map comment, stage the riding port-notes correction.
- **Tier marks:** `test/m1/heap_ops_test.gd` — `pr-validation` tier, per-spec tag
  `pr-validation-ig23` (the in-tree tag-normalization precedent: `ig<N>`; runs at PR-check
  time only via the parent rig; `m1` family placement matching #18–#22). Sections carried
  forward by items 2–3 join the same tag.
- **Instrument:** the parent-framework harness run
  (`scripts/godot.sh --headless --script res://addons/glulxe_gd/test/m1/heap_ops_test.gd`)
  exiting zero with no FAIL lines; the RED run first (assertions fail), then the GREEN run.
- **Guard:** the harness asserts a delivered family row still dispatches (0x10 `add`
  executes and stores its result — the #22 guard kept) and the harness asserts 0x110
  `random` still dispatches to the delivered RNG wiring: the `GlulxeVM.gd` edit is additive
  construction/registration, and the guards observe no existing row displaced.

### Item 2 — `mzero`/`mcopy` byte-machine semantics (SC-2)

- **Deliverable:** bodies for `mzero`/`mcopy` per exec.c 769–797: `mzero(count, addr)`
  writes `count` zero bytes byte-wise (`MemW1` loop — via `GlulxMemory.write1`);
  `mcopy(count, addrsrc, addrdest)` copies byte-wise with the direction flip — `addrdest <
  addrsrc` → forward (`lx` ascends, read+write low-to-high); else backward (both pointers
  pre-advanced by `count-1`, loop descends) — the overlap-safe pairs. `count == 0` writes
  nothing in either (the loop body never runs — verbatim). All values are `glui32` in exec.c
  here (no signed-32 view exists in this opcode's C — the pointer compare `addrdest <
  addrsrc` is unsigned); the port keeps the unsigned values the decode delivers.
- **RED:** the harness's memory-machine section, added in this item, fails against the
  scaffolded stubs: reference asserts fail because every body raises the "unimplemented"
  fatal. The section asserts, on the fabricated machine's memory: `mzero` zeroes a filled
  region (and a count-0 call leaves it unchanged); `mcopy` copies byte patterns
  non-overlapping; the overlapping cases in both directions — forward when `dest < src`
  (e.g. copy 4 bytes from 0x12 to 0x10) and backward when `dest > src` (e.g. copy 4 bytes
  from 0x10 to 0x12, count 4) — produce the reference's byte results, not the naive
  loop-order corruption; a decoded-path call (`mcopy` at 0x171 with constant operands in the
  instruction stream) exercises the same body through the router.
- **GREEN:** implement the two bodies verbatim from exec.c.
- **Tier marks:** extends the `pr-validation-ig23` sections in `test/m1/heap_ops_test.gd`
  (no new test file; scratch probes stay out).
- **Instrument:** the parent-framework harness run; the RED run fails the new section only,
  then the GREEN run passes the full file (item 1's sections included).
- **Guard:** the harness's item-1 sections re-run unmodified.

### Item 3 — the heap allocator: `heap_alloc`/`heap_free`/`heap_clear`/`heap_get_start`/`heap_get_summary` + `malloc`/`mfree` (SC-3)

- **Deliverable:** bodies for the allocator machinery per heap.c (read in full at
  planning time), verbatim in observable semantics:
  - Private block list: a host-side, address-ordered collection of block records
    `{addr, len, isfree}` (heap.c's `heapblock_t` list; the doubly-linked prev/next
    pointers are C bookkeeping — the observable contract is address order + `isfree`
    flags + the merge-at-alloc behavior, which the collection reproduces; spec KDD #1).
    `heap_start` (0 = inactive) and `alloc_count` as class state.
  - `heap_alloc(len)`: `len <= 0` → family fatal ("Heap allocation length must be
    positive."); the merge-at-alloc walk over the block list — a free block with `len`
    enough is taken; a free block followed by another free block is merged in place
    (merge-advance, never step-past); when no free block suffices, the extension loop:
    extension = max(`endmem - heap_start` when active, `len`, 256) rounded up to a
    multiple of 256; the internal resize (`change_memsize(endmem + extension, TRUE)`
    parity — see below); on resize success: fresh-heap note `heap_start = oldendmem`
    (the pre-extension `endmem`); tail-block append when the last block is free, else a
    new free block at `oldendmem`; then the carve: exact fit → `isfree = FALSE`; else
    split — remainder block (`isfree = TRUE` at `blo->addr + len`, len remainder) inserted
    after; `alloc_count++`; return `blo->addr`. The impossible-state return 0 kept verbatim.
  - Internal resize (`_resize_memory(newlen: int) -> int` private method — the
    `change_memsize(newlen, internal=TRUE)` route heap.c uses, over
    `state.mem.mem`/`state.endmem`): `newlen == state.endmem` → 0 (no-op success);
    `newlen < state.origendmem` → family fatal ("Cannot resize Glulx memory space smaller
    than it started." — vm.c parity; inert under the current `0` default, see boundary
    exclusions); `newlen & 0xFF` → family fatal (256-bound parity); size change →
    `state.mem.mem.resize(newlen)` (PackedByteArray resize preserves existing bytes and
    zero-fills grown bytes — the in-tree resize comment cites the spec) — a returned
    engine error models the reference's realloc failure: return 1 (failure); else
    `state.endmem = newlen`, return 0 (success). `heap_alloc` maps 1 → 0-return (the
    reference's out-of-space signal, heap.c 150–151); `heap_clear` maps 1 → the
    "Unable to revert memory size when deactivating heap." family fatal (heap.c 54–58).
  - `heap_free(addr)`: linear walk for the block at `addr`; not found or already free →
    family fatal ("Attempt to free unallocated address from heap." — the addr carried in
    the rendered message, the reference's `fatal_error_i` number parity); `isfree = TRUE`,
    `alloc_count--`; `alloc_count <= 0` → `heap_clear()` (no merging at free time — the
    adjacent merge happens at the next `heap_alloc`, heap.c's comment + the spec's
    corrected edge case).
  - `heap_clear()`: the block list emptied (`heap_head`/`heap_tail` = null parity), the
    deactivate revert (`_resize_memory(heap_start)` when `heap_start != 0`), `heap_start`
    = 0, `alloc_count` = 0.
  - `heap_get_start()`: returns `heap_start` (0 when inactive).
  - `heap_get_summary()`: inactive (`heap_start == 0`) → success with nothing (the
    reference's NULL-summary parity — an empty `PackedInt32Array`); active →
    `[heap_start, alloc_count, addr, len, ...]` for every allocated block in address
    order, computed on demand from the block list (the `pos != len` internal-invariant
    fatal kept as the family fatal for parity). Return type `PackedInt32Array` — the
    VM serialization word array (M3's consumer); the reference's
    `glulx_malloc`-failure → return 1 route has no GDScript analogue and is not modeled.
  - `malloc(len)` → `heap_alloc(len)`; `mfree(addr)` → `heap_free(addr)`.
  - GDScript arithmetic parity: addresses/lengths pass through `state.mem.mask32` where
    the reference truncates to `glui32` (the resize argument `endmem + extension` —
    vm.c's glui32 parameter wraps — and the carve's `blo->addr + len`).
- **RED:** the harness's allocator section, added in this item, fails against the
  scaffolded stubs (fatals on first call). It asserts on a fabricated machine
  (256-byte memory, `state.origendmem = 0x100`, empty heap): a fixed alloc/free
  sequence's `heap_get_summary` output matches the reference algorithm's arrays, asserted
  as literals — e.g. `heap_alloc(4)` then `heap_alloc(8)` → `[0x100, 2, 0x100, 4, 0x104,
  8]` (first allocation seeds heap_start = oldendmem and the 256-byte extension; the
  second carves the seed block's free remainder); freeing an allocated block excludes it
  while the count persists; the adjacent-free merge exercised while at least one
  allocation stays live (the reference's `heap_free` auto-deactivates on
  `alloc_count <= 0`, so the merge-at-alloc walk is only reachable with a live
  count — freeing the *entire* set is the separate deactivate assert below, never
  the merge exercise): e.g. three `heap_alloc(64)` calls (blocks 0x100/64,
  0x140/64, 0x180/64 allocated, tail remainder 0x1C0/64 free), then freeing the
  first two (count 1 → heap still active: a merged-run state `[0x100/64 free,
  0x140/64 free, 0x180/64 allocated, 0x1C0/64 free]`), then `heap_alloc(80)` —
  neither free run fits alone (64 < 80), so the reference's walk merges the two
  adjacent free blocks in place (0x100, len 128 ≥ 80) and takes the merged run,
  carving 0x100/80 + a 0x150/48 remainder; the resulting summary asserts
  `[0x100, 2, 0x100, 80, 0x180, 64]` — **the merged allocation's
  address 0x100 is the discriminating observable** (a walk missing only the
  merge clause but otherwise porting heap.c finds no free block fitting 80
  bytes and reaches the extension path, where heap.c's tail-append clause
  extends the free tail block — 0x1C0/64 → 0x1C0/320 — carving the allocation
  at **0x1C0** — with the pre-existing `0x180/64` still allocated (the take
  comes from the extended tail, not the merged run): `[0x100, 2, 0x180, 64,
  0x1C0, 80]`), so a broken or absent
  merge fails the assert (0x100 vs 0x1C0), satisfying R-3's merge-at-alloc
  clause and the spec's corrected edge-case row to the full extent their
  observable content reaches — with the merge-timing boundary stated here
  honestly: merge-at-free and merge-at-alloc are behaviorally equivalent
  through the 9-function public surface for every input sequence (both scan
  in address order and take at the first run whose prefix achieves `len`,
  carving from the same start; `heap_free`'s fatal path keys on allocated
  block starts, which merging free pairs never moves in either); the asserts
  pin the merge's *result parity* with heap.c — the merged-run take and the
  remainder boundary the subsequent asserts observe — while the *timing*
  prohibition (merged at alloc time, never at free time) rides the
  verbatim-port review route (the deliverable ports heap.c's walk verbatim;
  §5's failure-mode closure carries it), not the harness;
  `heap_free` of an unallocated or already free address raises the family fatal
  with its message; freeing every allocation
  deactivates the heap (`heap_clear` route): `heap_get_summary` empty, `heap_get_start`
  0, and the memory reverted to `heap_start` (`state.endmem` back at 0x100); a
  `heap_alloc` on an inactive heap reactivates it; `malloc`/`mfree` reach the same
  machinery through their opcode rows (decoded-path assert on 0x178 storing the address
  through the router's Store operand, 0x179 freeing through the family fatal route).
  The too-large `heap_alloc` — the out-of-space path — asserts heap_alloc returns 0
  with no fatal signal; the route's instrument, resolved by the round-4
  implementation-cycle re-evaluation (grounds recorded in the validation record): the
  scratch probe's executed result (2027-01-01) is that this engine refuses no size at
  or below 4 GB (every candidate resize succeeded, 4 GB inclusive; beyond the
  safe-probing territory a probe would exercise only virtual-memory laziness or would
  attempt gigabyte-scale real allocations — the engine-time OOM-abort class this
  instrument never relies on); and `heap_alloc`'s glui32 length caps the reference's
  `change_memsize` newlen at ~4 GB, so the reference's out-of-space route is equally
  machine-dependent — an environment the harness cannot deterministically invoke in
  either engine. What the port owns deterministically is the *mapping* — resize
  failure → 1 → heap_alloc returns 0 (heap.c 149–151, `change_memsize`'s failure
  return) — and that is what the instrument observes: a harness-side fake
  collaborator (the DI test pattern — a test subclass overriding the private
  `_resize_memory` to return 1; HeapOps itself is unchanged, no behavior added)
  asserting `heap_alloc(0x100)` returns 0 with no fatal and the heap state unchanged.
  The mechanism under the mapping is real: `_resize_memory` maps a failed
  `PackedByteArray.resize()` (the documented `ERR_OUT_OF_MEMORY` /
  `ERR_INVALID_PARAMETER` Error contract — 4.8 stable docs, fetched 2027-01-01) to
  its failure return; no successful gigabyte-scale allocation is performed and no
  engine-time OOM abort is relied on.
- **GREEN:** implement the five bodies verbatim from heap.c (operator semantics, merge
  behavior, extension arithmetic, message strings exactly).
- **Tier marks:** extends the `pr-validation-ig23` sections (no new tier, no new file).
- **Instrument:** the parent-framework harness run (RED fails the new section only; GREEN
  passes the full file). The too-large route's mechanism and bound are pinned in this RED.
- **Guard:** the harness's item-1 and item-2 sections re-run unmodified; the
  memory-resize asserts observe grown memory's existing bytes preserved (the resize
  content-preservation assert is the guard for `GlulxMemory`'s byte array staying intact).

## 4. Dependency order

1. Item 1 → items 2–3: the class, registration rows, and harness file exist only after
   item 1; every later item's RED (scaffolded stubs raising "unimplemented") is item 1's
   GREEN precondition, and the harness file accumulates sections in commit order.
2. Item 2 → item 3: the memory-machine bodies (item 2) run on the fabricated machine
   whose fixtures item 2's section introduces; item 3's allocator asserts reuse them
   (`mzero` seeds regions the allocator's content-preservation guard reads; the extend
   path's preserve-existing-bytes assert builds on the item-2 copy asserts). Also: the
   allocator's memory-growth route is observably independent of `mcopy`, so the ordering
   is stated as the run order per harness-section accumulation.
3. No cycles: no item's RED or GREEN depends on a later item.

## 5. Deferrals

1. **The out-of-space instrument — resolved by the implementation-cycle
   re-evaluation (2027-01-01, recorded in the validation record).** The original
   route (a refusal-bound probe pinning the harness's too-large size) found no
   bound: the probe's executed output shows every size through 4 GB succeeding,
   and beyond it the probe exercises virtual-memory laziness or the forbidden
   OOM-abort class — while `heap_alloc`'s glui32 length caps the reference's
   `change_memsize` newlen at ~4 GB, making the reference's out-of-space route
   equally machine-dependent. The amended instrument (item 3's RED) asserts the
   port's deterministic mapping — resize failure → 1 → `heap_alloc` returns 0 —
   through a harness-side fake collaborator (a test subclass overriding the
   private `_resize_memory`; HeapOps unchanged). The mechanism under the mapping
   is the documented `PackedByteArray.resize()` Error contract (4.8 docs,
   fetched 2027-01-01). Owner route retired: the resolution is the amendment
   itself; no developer-direction round-trip was needed (the agent-authored
   artifact's amend-and-continue default).
2. No other deferred decisions: the block-list representation, the summary return type
   (`PackedInt32Array`, empty when inactive), the wrapper/row split (`register`,
   router-applied Store for 0x178), the riding port-notes correction, and the
   `heap_is_active` omission are decided in this plan (each with its ground in the item
   or exclusion that owns it).

## 6. Traceability

| Item | SC(s) |
|------|-------|
| 1 | SC-1 |
| 2 | SC-2 |
| 3 | SC-3 |

Every spec SC (SC-1…SC-3) is covered by exactly one item; every item traces to exactly one
SC. R-1→SC-1, R-2→SC-2, R-3→SC-3 per the spec's §6 table. Item 1's router registration
rows additionally implement the umbrella's router contract the spec cites (inform7-godot#17
R-3/R-5 + the Heap family row — the spec's §5 source the family assignment comes from).

## 7. Verification summary

- **Authored tests:** one file, `test/m1/heap_ops_test.gd` — `pr-validation` tier, per-spec
  tag `pr-validation-ig23`, runs at PR-check time only (PR-check command: the harness run
  in §2), dispositioned at merge per the test-discipline card. No smoke or regression
  additions are authored this cycle: the family's existing-behavior guards are the
  #18–#22 harness sections' reruns, not new general-regression files.
- **Cycle-time verification:** each item's RED run then GREEN run of the harness, output
  captured in the cycle record; the full-file pass at each item's GREEN is also the
  PR-check run for that stage.
- **Failure modes the instruments do not observe, closed by stated routes:**
  - Cross-opcode decode interactions and end-to-end stream behavior (the harness
    exercises direct method calls and single decoded opcodes on a fabricated machine, not
    composed programs) → closed at the roadmap M1 turn-diff acceptance gate (transcript
    diff against the reference interpreter).
  - Test-file scope or classification defects → closed by the fresh-context plan
    validation dispatch's judgment and by PR review.
  - Semantic divergence on input shapes the asserts do not sample (unusual masks,
    wrap edges, block-list shape after interleaved sequences) → closed by the verbatim-port
    review at PR review and by the M1 acceptance gate.
  - Reading-only errors (a mis-asserted expectation matching a typo'd implementation) →
    closed by the fresh-context plan validation dispatch and PR review; the reference
    ground is the C file, not the implementer's recall.
  - The merge-timing nuance (merge-at-free vs merge-at-alloc is behaviorally equivalent
    through the 9-function public surface — the harness cannot observe the timing,
    only the merged result parity; item 3's RED states the boundary) → closed by the
    verbatim-port review at PR review (the deliverable ports heap.c's walk verbatim)
    and by the M1 acceptance gate.
  - The out-of-space route's mechanism (the engine's real `resize()` Error contract)
    → observed deterministically through the harness-side fake collaborator (item 3's
    RED; the real out-of-space environment is machine-dependent in the reference too —
    noted, out of harness reach by design); the determinism question is closed by the
    round-4 amendment (§5 / validation record).

## 8. Status boundary

No status fields, completion markers, or progress indicators are carried in this plan;
state lives in the pipeline and the issue's validation record.

## 9. Adoption posture

Authored new under the current standards (2027-01-01); no retired machinery
(step-indicator annotations, phase tables, per-phase files, Z3 contracts) appears in this
plan.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
