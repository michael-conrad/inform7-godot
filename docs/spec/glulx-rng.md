# GlulxRNG — scaffold & test spec

Status: specification for a lesser-model implementor. This file specifies WHAT to build and
HOW it will be verified; it does not provide the implementation or the test script.

## 1. Deliverables (implementor writes both)

1. `vm/GlulxRNG.gd` — the RNG class (repo root = plugin directory, per file-spec).
2. `test/harness/rng_test.gd` — the test harness (SceneTree script, same convention as
   `test/harness/turn_diff.gd`).

Docs rows for both files already exist in `docs/spec/file-spec.md` — do not remove them.

## 2. Source of truth (what is being ported)

glulxe `osdepend.c` (MIT), master @ 2026-12-29, lines 230–326 (RNG section), with the
POSIX native-RNG macro path (fallback block, lines 221–224). The Windows `rand_s` path is
NOT ported. Port these functions **verbatim** — no algorithmic changes:

| C function (osdepend.c line) | GDScript method (required name) | Notes |
|---|---|---|
| `glulx_setrandom` (230) | `set_seed(seed: int) -> void` | `seed == 0` → native branch (time-seeded, same engine) |
| `glulx_random` (243) | `next_u32() -> int` | both C branches call `xo_random` on the POSIX path |
| `glulx_random_get_detstate` (262) | `get_detstate() -> Dictionary` | flag + 4-word table (copy) |
| `glulx_random_set_detstate` (269) | `set_detstate(flag: bool, table: Array) -> void` | flag always set; table loaded only if size == 4 |
| `xo_seed_random_4` (277) | private helper | raw 4-word state load |
| `xo_seed_random` (287) | private helper | SplitMix32 expansion |
| `xo_random` (305) | private helper | xoshiro128\*\* step |

The algorithm is the Glulx-spec-pinned **xoshiro128\*\***: 4×32-bit state, output
`rotl(s1*5, 7) * 9`, seeded by SplitMix32. This is the canonical generator from
prng.di.unimi.it, transcribed by glulxe; port it **verbatim** — no "improvements".

## 3. Algorithm spec

**xoshiro128\*\***. State: 4 words `s0..s3`, each an unsigned 32-bit value stored in a
non-negative GDScript int.

Step (`next_u32()`), in this exact order — all arithmetic mod 2³²:

1. `t1x5 = s1 * 5`
2. `result = rotl(t1x5, 7) * 9` where `rotl(x, k) = ((x << k) | (x >> (32 - k))) & 0xFFFFFFFF`
3. `t1s9 = s1 << 9` (computed from the ORIGINAL `s1`, before step 4)
4. `s2 ^= s0`; `s3 ^= s1`; `s1 ^= s2`; `s0 ^= s3` (in this order)
5. `s2 ^= t1s9`
6. `s3 = rotl(s3, 11)`
7. return `result`

**SplitMix32 seeding** (`set_seed(seed != 0)`): run this loop 4 times, writing `s0..s3`
in order; `seed` starts as the masked 32-bit seed and carries across iterations:

```
seed = (seed + 0x9E3779B9) & 0xFFFFFFFF
s = seed
s = (s ^ (s >> 15)) & 0xFFFFFFFF
s = (s * 0x85EBCA6B) & 0xFFFFFFFF
s = (s ^ (s >> 13)) & 0xFFFFFFFF
s = (s * 0xC2B2AE35) & 0xFFFFFFFF
s = (s ^ (s >> 16)) & 0xFFFFFFFF
```

## 4. Behavioral contract (exact semantics)

- **Class shape**: `class_name GlulxRNG`, `extends RefCounted`. No Node, no `_process`, no
  engine/scene dependencies — must run in a headless `--script` context. Header comment in
  the repo convention (see `vm/GlulxMemory.gd`), naming the upstream file/line range.
- **State**: `xo_table` (Array[int], 4 entries, each `0..0xFFFFFFFF`, non-negative) plus
  `use_native: bool`. Initial values (C statics): table all zeros, `use_native == true`.
- **`set_seed(seed)`**: `seed == 0` → `use_native = true`, then seed the engine with the
  low 32 bits of unix seconds (`int(Time.get_unix_time_from_system()) & 0xFFFFFFFF`; C's
  `time(NULL)` truncates to `glui32`). `seed != 0` → `use_native = false`, seed via
  SplitMix32 with `seed & 0xFFFFFFFF`. **The native branch uses the SAME engine** — do not
  use Godot's RNG (`RandomNumberGenerator`, `randi()`, `randf()`) anywhere.
- **`next_u32()`**: one step; returns `0..0xFFFFFFFF`. `use_native` does not select a
  different engine (both C branches are `xo_random()` on the ported path).
- **`get_detstate()`**: returns `{"use_native": bool, "table": Array[int]}` with exactly 4
  entries. Must return a **copy** of the table (`duplicate()`), so callers cannot mutate
  state through it.
- **`set_detstate(flag, table)`**: set `use_native = flag` unconditionally, even when the
  table size is wrong (C does this). If `table.size() == 4`, load the 4 words (each masked
  `& 0xFFFFFFFF`); if not 4, leave `xo_table` unchanged. Extra entries ignored. No
  push_error/push_warning (C is silent).
- **Reproducibility**: same seed → same sequence; reseeding restarts from the beginning;
  `set_detstate` restores a mid-stream position exactly.
- **No extra API**: no `jump()`/`long_jump()`, no floats, no range helpers, no zero-state
  rejection (glulxe accepts an all-zero table; do not copy the GodotXoshiro256++ asset's
  behavior here). Glulx surface is `@random`/`@setrandom` only.

## 5. Masking rules (required, not style)

GDScript ints are signed 64-bit and wrap mod 2⁶⁴. C arithmetic here is mod 2³², so mask
**every** arithmetic result with `& 0xFFFFFFFF`:

- `seed + 0x9E3779B9` (sum exceeds 2³² — wraps in C)
- both SplitMix32 multiplies (`(2³²-1) * 0x85EBCA6B` > 2⁶³ — goes negative without the mask;
  this is the #1 divergence bug)
- `s1 * 5`, the rotate, and `* 9` in the step
- `s1 << 9`, `s3 << 11` and both rotates

Shifts are safe only because every operand is non-negative after masking; `>>` on
non-negative GDScript ints is logical, matching C's `uint32_t`.

## 6. Golden test vectors

Generated 2026-12-29 from a verbatim compiled extraction of glulxe `osdepend.c` lines
230–326 (`gcc -O2 -Wall -Wextra`, Linux x86-64). The test harness MUST assert these
exactly; a mismatch is a bug in the port, not the vectors.

16 consecutive `next_u32()` values per seed (draw order), hex:

| Seed | First 16 outputs |
|---|---|
| `1` | `443636e7 4ce753de d9a8ad4a 2550aade d5910424 05f46eb6 7db5cafa 28bf8c15 ef7f9583 3dbb643c 35cf826b f3bf9030 b5b27aae 9085e8d7 fb797a74 e23f5105` |
| `2` | `58234d59 38326fab a869b277 dc1da3e0 c642d569 d84ea08a a8a516c5 9732649c 3002bd7a eb3a1636 ef8fe1de 3199ab55 9fbd35b0 672b0c34 395ba9ad 677e680d` |
| `42` | `d1801309 900e347e 6cbee4c2 e9ee8a5b 709909a5 4a88ebbb 4f033f3d c96647ec 61663901 e86453e7 66646cae 4e95b112 098ade71 fa23108f a71f62a8 ce36672d` |
| `12345` | `7ae3a926 9b13cc03 24852372 f3170055 f1d3131f e54e9f02 c91ef642 3c30036b 401c8200 e1a3d5ae 39814d4c e3f530b6 30586393 82a8bd8e 412f2fef 46b47bd9` |
| `0xDEADBEEF` | `4e30a7be 28469351 a81c23fb 474e6bff ad78f0bd da2c056b 04e8afa7 5e27e093 e45a0bf8 c58557e2 4110b22c 4e4fa505 6065eba7 32bc1aed 660f9773 abb25a2a` |
| `0xFFFFFFFF` | `96cc60bc 08367171 74a85ef8 18494b04 76738da0 fda11098 befd5939 8bcc9c27 78fff5a4 b6766501 cca46d81 aeda7744 66a3a35f 575dccf4 19c9f63b d7a18088` |
| `0x7FFFFFFF` | `ead663b6 a8d3619a f5f24173 3a094e55 e5661231 a97fa0ec 27a89bd3 b7c26412 d6c98568 889c9db7 4640f2f4 b1656c68 5b92fad3 0189b36d e8361c90 99dc0a0d` |

Additional reference values:

- State table of seed `42` after 10 draws: `4d80db0a e5f92c49 cf1dc369 fc7d2fe8`
  (`use_native == false`).
- Detstate of seed `7` at 0 draws: `use_native == false`, table
  `43c86665 419df187 54c1e0f0 aceebb58`.
- `set_detstate(false, [0x01234567, 0x89ABCDEF, 0xFEDCBA98, 0x76543210])`, next 8 draws:
  `99998498 6666695f cce4f862 c6698edf 95259c18 d659c6f7 e0450a43 ddef3452`.
- Seed `9`, then `set_detstate(true, [0x11111111, 0x22222222, 0x33333333])` (size 3), next
  4 draws: `198b5699 5b68c045 bf49dbaf 24221a6f`.
- Seed `5`, first 3 draws: `9eec3204 e169c216 07877a4b`.

### 6.1 Upstream test assets (what exists, what to adapt)

- **The glulxe repo ships NO tests** (verified 2026-12-29: no test directory, no Makefile
  test/check target, README silent). Do not look for RNG vectors there.
- **Glulxercise** — the Glulx unit-test suite (public domain; the Glulx spec cites it as
  definitive): `https://eblong.com/zarf/glulx/glulxercise.inf` (I6 source) and
  `https://eblong.com/zarf/glulx/glulxercise.ulx` (compiled). Setup, hashes, build and run
  mechanics: `docs/spec/glulxercise.md`.
  - `RandomTest` — `@random` opcode semantics (ranges 4 / −5 / 0, local vs global
    operands). VM-level; relevant once `op_random` is wired in `GlulxeVM` (M1).
  - `DRandomTest` — determinism pattern: `@setrandom 1` → 16 draws; reseed → identical
    sequence; `@setrandom 100` → different sequence. **Adaptation note**: DRandomTest is
    self-referential (interpreter vs itself), so a wrong-but-deterministic algorithm
    passes it. The §6 golden vectors (from compiled upstream C) remain the authoritative
    check; the harness mirrors DRandomTest's reseed pattern (assertions 2 and 11).
- The normative `@random`/`@setrandom` text is Glulx-Spec.md (iftechfoundation/
  ifarchive-if-specs), which also states the RNG is not part of saved-game state — see
  `glulxe-port-notes.md` landmine 5 for how that interacts with glulxe's detstate.
- Suite rule from `glulxercise.md` §4: `random` is time-seeded by design and must never be
  transcript-diffed; `detrandom` is the stable byte-diff gate.

## 7. Test harness requirements (`test/harness/rng_test.gd`)

The implementor writes the script; it must satisfy all of the following:

- `extends SceneTree`; `_initialize()` runs the checks (same pattern as `turn_diff.gd`).
- Preloads `res://addons/glulxe_gd/vm/GlulxRNG.gd`.
- Runs headless via the parent rig: `scripts/godot.sh --headless --script
  res://addons/glulxe_gd/test/harness/rng_test.gd` (see §8).
- Each failed assertion prints a `FAIL: <label> (got <g>, want <w>)` line.
- Final line, exactly one of: `RngTest: <N> checks passed` (all green) or
  `RngTest: <f>/<N> checks FAILED`. Exit code `quit(0)` on pass, `quit(1)` on any failure.

Mandatory assertions (23 total):

1. **Golden streams** — for each of the 7 seeds in §6: `set_seed(seed)`, draw 16, assert
   the full sequence equals the §6 row. (7 checks.)
2. **Reseed reproducibility** — seed 5, draw 3; reseed 5, draw 3; assert both triples
   equal and equal `9eec3204 e169c216 07877a4b`. (2 checks.)
3. **State after 10 draws** — seed 42, draw 10; `get_detstate()` returns
   `use_native == false` and the table `4d80db0a e5f92c49 cf1dc369 fc7d2fe8`. (2 checks.)
4. **Detstate at 0 draws** — seed 7; `get_detstate()` returns `use_native == false` and
   table `43c86665 419df187 54c1e0f0 aceebb58`. (2 checks.)
5. **Raw 4-word restore** — `set_detstate(false, [0x01234567, 0x89ABCDEF, 0xFEDCBA98,
   0x76543210])`, draw 8, assert the §6 sequence. (1 check.)
6. **Wrong-size detstate** — seed 9; `set_detstate(true, [0x11111111, 0x22222222,
   0x33333333])`; assert `use_native == true` (flag flipped) and next 4 draws equal
   `198b5699 5b68c045 bf49dbaf 24221a6f` (table untouched). (2 checks.)
7. **Seed 0** — `set_seed(0)`; assert `use_native == true` and one `next_u32()` value in
   `0..0xFFFFFFFF`. (2 checks; value is nondeterministic — assert range only.)
8. **Range discipline** — seed 123, 1000 draws, all in `0..0xFFFFFFFF`. (1 check.)
9. **Fresh instance** — a new instance reports `use_native == true` and table
   `[0, 0, 0, 0]` (C statics). (2 checks.)
10. **Copy semantics** — `get_detstate()` twice; mutate the first result's table; assert
    the second call is unaffected. (1 check.)
11. **Distinct streams** — the seed-1 row and the seed-2 row from §6 differ; mirrors
    Glulxercise `DRandomTest`'s "Sequences different" check. (1 check.)

## 8. Running the test (root-repo Godot rig — no scratch projects)

Development and all harness runs go through the root dev-repo `inform7-godot-dev`, which
owns `project.godot` and mounts this submodule at `dev/addons/glulxe_gd/`. From the root
repo, after the submodule pointer includes the new files:

```bash
scripts/godot.sh --headless --script res://addons/glulxe_gd/test/harness/rng_test.gd
```

`scripts/godot.sh` wraps the vendored engine (`provision-godot.sh` installs it) with an
isolated editor home and `--path dev`. Expected: `RngTest: 23 checks passed`, exit 0. Do
NOT create /tmp scratch Godot projects and do NOT use apt's `godot3-server` (Godot 3 —
cannot run this GDScript 4 harness).

## 9. Acceptance criteria

- `rng_test.gd` passes all 23 assertions via the parent rig, exit 0. A single golden
  mismatch fails; do not edit the vectors — they come from the compiled upstream C.
- The class ports §2 verbatim (same state layout, same operation order, same constants);
  no Godot RNG usage; no extra public methods; no zero-state rejection; no `push_error`.
- All §5 masking rules applied; every state word stays in `0..0xFFFFFFFF`.
- Docs rows in `docs/spec/file-spec.md` remain; landmine 5 in `glulxe-port-notes.md` still
  points here.
