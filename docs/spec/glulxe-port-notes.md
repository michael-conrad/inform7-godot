# glulxe port notes (mechanics, landmines)

Upstream: erkyrath/glulxe (MIT), version analyzed 2026-12-27 by shallow clone + line counts.

## Global state → one class

`glulxe.h` VM state is ~20 scalar globals + two byte arrays (`memmap`, `stack`):
`pc, prevpc, stackptr, frameptr, valstackbase, localsbase, endmem, ramstart, endgamefile,
stacksize, stringtable, protectstart/end, origendmem`. In GDScript these become members of
`GlulxeVM`; memory access goes through `GlulxMemory` (big-endian `read4/write4`, `mask32`).

## Port table (core = 8,043 lines C)

main.c 212 · exec.c 1,373 · operand.c 693 · vm.c 418 · glkop.c 1,526 · funcs.c 312 ·
heap.c 481 · string.c 893 · serial.c 1,399 · search.c 266 · gestalt.c 97 · osdepend.c 373
(RNG part only → vm/GlulxRNG.gd).
Deferred: accel.c 692, float.c 300. Skipped: debugger.c 1,770, profile.c 454, glulxdump.c 974
(keep as oracle), unixstrt/apple/mac glue, osdepend.c platform glue (malloc/free/qsort).

## Landmines (where the port actually bites)

1. **32-bit semantics** — GDScript ints are 64-bit; mask every result (`& 0xFFFFFFFF`).
   Signed/unsigned split: `op_jlt*` vs `op_jltu`, `op_div/mod` negative semantics, `op_neg`.
2. **Big-endian byte access** — glulxe.h Read4/Write4 macros are all byte-wise; port them
   literally (GlulxMemory).
3. **String decoder + cache** (string.c) — compressed type-2/3 strings decode through a
   tree cache (`cacheblock_t`); type-5 tables are cached too. Decode-on-demand without the
   cache is simpler and correct; the cache is a perf optimization, not semantics.
4. **Heap allocator** (heap.c) — the free-block chain is host-side metadata (an address-ordered
   doubly-linked list of `heapblock_t` nodes, `addr`/`len`/`isfree`/`next`/`prev`); only the heap's
   *data* bytes live in VM memory. `heap_get_summary()` (heap_start + alloc_count + each *allocated*
   block's addr/len — free blocks excluded) is the save-format surface; summaries feed save files.
   Port faithfully or document a save-format divergence.
5. **RNG algorithm (osdepend.c)** — port the exact reference RNG (`glulx_random`/`glulx_setrandom`, seeded xoshiro128**), M1 duty: seeded runs are sequence-identical to the reference interpreter, which the transcript-diff gates require. Seed 0 = native platform entropy, the spec-mandated exception — never "fixed" toward determinism (on the ported POSIX path the native branch is the SAME engine, seeded from system time). Own class file `vm/GlulxRNG.gd` (RefCounted, zero VM deps — vector-testable without a full VM); golden vectors + harness spec: `docs/spec/glulx-rng.md`, `test/harness/rng_test.gd`. M3 keeps only RNG detstate capture (`glulx_random_get/set_detstate`) for save/restore determinism. Spec nuance: the Glulx spec says the RNG is NOT part of saved-game state — glulxe's detstate pair exists for its own autosave/autorestore (unixautosave.c), not Quetzal saves. Rejected reference: GodotXoshiro256++ asset (store.godotengine.org; reviewed 2026-12) — xoshiro256++/SplitMix64, a different family member whose sequences diverge from glulxe.
6. **Save format** (serial.c) — spec-defined (memory diff + stack + call stubs). Decided at M3: the **glulx-compatible** reference format — port it exactly (interop with other interpreters, including the M7 Gargoyle interop gate); a native Godot format is not adopted.
7. **Stack addressing** — C relies on pointer casts/alignment for Stk4; GDScript reads
   bytes manually; alignment becomes a non-issue.
8. **op_glk** — arg list pops from VM stack, then one shim call; `store_operand` dest modes
   (discard/direct/stack/memory) must be exact in operand.c.

## The event-loop translation

C: `execute_loop()` blocks on `glk_select()` inside the Glk library.
GDScript: `_execute_loop()` awaits `GlkShim.select()`; signals carry events back.
Scripted event feeds (not UI input) make runs deterministic → transcript_diff harness.

## Oracle

The reference interpreter is built by the root dev-repo's `scripts/build_reference.sh`
(→ `.tools/ref-terp/bin/glulxe` + `glulxdump`); it is the M0–M4 reference for transcript
diffs (`test/harness/turn_diff.gd`). Known-good baseline: glulxercise `all` → "All tests
passed." (see docs/spec/glulxercise.md).
