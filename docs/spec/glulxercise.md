# Glulxercise — known-good test suite & reference-baseline spec

Status: setup + operations spec. The known-good starting point for the full-VM port:
the Glulx unit-test suite, cited as definitive by the Glulx spec itself.

## 1. What it is

**Glulxercise** — Andrew Plotkin's Glulx interpreter unit-test suite. The Glulx-Spec.md
says (opcode-math section): "you should also consult the Glulxercise unit test (available
on the Glulx web site). Consider it definitive if this document is unclear." Public domain
(header of the .inf: "This unit test suite, and its functions, are in the public domain.")

| Artifact | URL | sha256 (fetched 2026-12-29) |
|---|---|---|
| Source (I6) | `https://eblong.com/zarf/glulx/glulxercise.inf` | `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9` |
| Prebuilt | `https://eblong.com/zarf/glulx/glulxercise.ulx` | `b732127fee4cb266a5330981c1111fdfaba237134525754e063e6dc5f449b348` |

Hashes are provenance records, not locks: upstream may update the suite. **Policy**: vendor
the `.inf` into `test/games/glulxercise/` (public domain ⇒ committable), with a provenance
`README.md` there (same pattern as `test/games/media_smoke/`). The `.ulx` stays gitignored
(build output, per file-spec). Prefer building from source; eblong's prebuilt `.ulx` is a
secondary oracle only (built with an unknown I6 version).

Why this is THE starting point: spec-cited, public domain, deterministic test classes,
exercises every opcode family (`arith`, `operand`, `compare`, `jump`, `call`, `stack`,
`strings`, `search`, `mzero`, `mcopy`, `undo`, `restore`, `heap`, `gestalt`, `random`,
`detrandom`, …). Milestone gates become "glulxercise classes X, Y, Z pass
transcript-identical against the reference VM" — no bespoke test stories needed.

## 2. Toolchain — all development flows through the root dev-repo

The root repo `inform7-godot-dev` is the development environment for this submodule (see
its AGENTS.md). Everything below runs from the root repo root; never create scratch Godot
projects, and never hand-edit parent-owned Godot files (gdmcp-primary rule).

| Component | Where it comes from | Verdict |
|---|---|---|
| Godot 4.8 engine | root repo `scripts/provision-godot.sh` (vendored, pinned) | ✅ the only engine used |
| Headless engine calls | root repo `scripts/godot.sh` (isolated home, `--path dev`) | ✅ |
| I6 compiler | apt `inform6-compiler` (+ `inform6-library`) | ✅ packaged (6.42 on this box). Primary path. |
| Reference VM (glulxe) | root repo `scripts/build_reference.sh` → `.tools/ref-terp/bin/glulxe` | ✅ scripted (clones glulxe + cheapglk, builds both) |
| Glulxdump oracle | same script → `.tools/ref-terp/bin/glulxdump` | ✅ |
| apt `godot3-server` | — | ⚠️ Godot **3** — never use (cannot run GDScript 4) |

### 2.1 Suite build (apt compiler)

```bash
sudo apt install inform6-compiler
inform6 -G glulxercise.inf glulxercise.ulx   # -G = Glulx format
```

glulxercise is library-free I6, so `inform6-library` is not required for it. Land the
`.ulx` under the root repo's gitignored `dev/builds/` (same place story builds land).
Record the compiler version in the baseline note (it can change compiled output between
versions). Fallback if apt is unavailable: build DavidKinder/Inform6 from source (GitHub
releases ship only win32 binaries).

### 2.2 Reference VM (already scripted; no package exists)

```bash
scripts/build_reference.sh      # clones erkyrath/glulxe + cheapglk, builds both, installs:
                                # .tools/ref-terp/bin/glulxe and .tools/ref-terp/bin/glulxdump
```

No apt package for glulxe/cheapglk exists; the script's source build is preferable anyway —
the oracle then matches the port target (glulxe master) exactly.

## 3. Reference-run mechanics

```
.tools/ref-terp/bin/glulxe [--undo N] [--rngseed N] [--autosave | --autorestore] [--autodir DIR] [--autoname NAME] gamefile
```

(Argument table: glulxe `unixstrt.c` `glkunix_arguments`.)

- **Input**: stdin line commands (cheapglk). Each test class responds to its name keywords
  (e.g. `arith`, `detrandom`, `all`); `quit`/`q`/`exit` exits.
- **Output**: `check()` prints the value on success; on failure prints
  `val (should be wanted FAIL)` and counts it. Each class ends with `Passed.` or
  `N tests failed.`; `all` ends with `All tests passed.` or `N tests failed overall: …`,
  plus the VM/game-format version banner.
- **Transcript**: cheapglk has no transcript flag — the transcript is captured stdout:
  `printf 'detrandom\nquit\n' | .tools/ref-terp/bin/glulxe glulxercise.ulx > detrandom.txt`
  (land transcripts under `dev/builds/`, gitignored).
- **`--rngseed N`**: fixes the initial RNG seed (nonzero ⇒ deterministic from startup).
  glulxe calls `glulx_setrandom(init_rng_seed)` at launch regardless.

## 4. RNG classes (first gates for the RNG path)

- **`detrandom`** (DRandomTest; keywords `detrandom`/`nonrandom`/`deterministic`) —
  fully deterministic: `@setrandom 1` → 16 full-range draws; reseed → identical; seed 100
  → different sequence. Stable transcript ⇒ **the first RNG milestone gate**:
  byte-diffable, exercises `op_random`/`op_setrandom` + compare/store/loop opcodes only.
- **`random`** (RandomTest; keyword `random`) — calls `@setrandom 0` itself ⇒
  time-seeded, nondeterministic. Its transcript is **never stable**, and `--rngseed` does
  NOT stabilize it (the class reseeds to 0 internally). **Harness rule: never byte-diff
  `random`**; assert `Passed.` and structural range output only (histogram ranges, sign-bit
  counts). The turn-diff harness must special-case it.

Unit-level RNG vectors (seed → 32-bit stream) come from the compiled C extraction, not
from glulxercise (whose determinism check is self-referential). See
`docs/spec/glulx-rng.md` §6.

## 5. Milestone integration

- **M0**: vendor the suite (`.inf` + provenance README), build it via apt, run `all` once
  on the scripted reference VM → "All tests passed." Baseline transcript under
  `dev/builds/` (gitignored). This is the known-good starting point: the reference passes
  100% before any porting.
- **M1**: opcode implementation order follows glulxercise class dependencies; each
  implemented opcode family unlocks its classes as headless scripted runs.
- **M2**: `detrandom` transcript-identical (first deterministic RNG gate), then the
  adopted sample story; `random` structural-only.
- **M6**: full-suite fuzz — `all` classes + adopted sample story + media smoke, zero
  divergence (roadmap already names glulxercise; this file is its spec).
