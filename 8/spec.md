# Spec — M0: GlulxeVM.load_story() header parse, image placement, validation (reference-load-path parity)

## 1. Intent and Executive Summary

**Problem Statement** — `GlulxeVM.load_story()` is a stub: it cannot verify or parse any
story file, so no Glulx image can enter the VM. Every downstream milestone (M1 opcode
execution, M2 text I/O, M3+ saves) needs a loaded, verified memory image, and M0's
exit gate — dump parity with the reference `glulxdump` for the parsed header, plus
byte-exact verification of the loaded memory map — cannot run while the loader is a
stub.

**Root Cause / Motivation** — The port began as a skeleton: `load_story()` was declared
with its M0 contract but left unimplemented ("implement in M0"). The loader is the
single entry point where header validation and image placement must be exact, because
M1–M6 acceptance gates all diff transcripts/resources against the reference
interpreter — a loader that mis-parses the header or accepts images the reference
rejects silently poisons every later gate.

**Approach Chosen** — Implement the header/validation surface the M0 stub names, ported
from upstream glulxe in GDScript inside `GlulxeVM.load_story(bytes)`: magic/version
read and window validation per `files.c` `is_gamefile_valid`; the remaining seven
header-field reads (RAMSTART, EXTSTART, ENDMEM, stack size, start function, decoding
table, checksum) and the fatal header guards per `vm.c` `setup_vm`; checksum and
file-length validation per `serial.c` `perform_verify`'s algorithm, performed at load
time as the stub mandates (the reference itself runs `perform_verify` only at the
runtime `verify` opcode). Parse the nine 32-bit header fields into named VM state
members through the existing `GlulxMemory` big-endian accessors; place the stored
initial image into memory with zero-fill to ENDMEM per §1.2; return true/false
without executing story code.

**Alternatives Considered & Why Discarded**

- Deferring checksum/version validation to M1 execution — discarded: the M0 exit gate
  names dump parity for the loaded story, and accepting an image the reference rejects
  at M0 shifts every later transcript-diff gate onto a suspect foundation.
- A bespoke header parse instead of the `GlulxMemory` accessors — discarded:
  `GlulxMemory` is the port's single big-endian memory surface; a second access path
  creates drift between the loader and the VM core.
- Loading via Blorb extraction — discarded: M0's input is a bare `.ulx`; Blorb is M4
  scope.
- Parsing header fields without placing the initial image — discarded: the M0 exit
  gate's dump parity requires the loaded memory map, not the header alone.
- Treating `glulxdump` as a full memory oracle — discarded: `glulxdump.c` emits header
  fields and derived listings, not raw memory (verified 2026-12-29), so header parity
  diffs against its header lines and the memory map is verified byte-exactly instead.

**Key Design Decisions**

- Named VM state members for all nine header fields (magic, version, ramstart,
  extstart, endmem, stacksize, startfunc, decodingtbl, checksum), matching glulxe.h's
  globals where they exist and adding the rest.
- The load-time rejection set is the reference's own load-path guards (magic/version
  windows per `is_gamefile_valid`, fatal header guards per `setup_vm`) plus
  `perform_verify`'s checksum and file-length checks performed at load — the latter
  is the stub's explicit mandate; the reference itself runs `perform_verify` only at
  the runtime `verify` opcode. A file passing all of these is accepted even where the
  reference issues only a nonfatal alignment warning.
- The roadmap's exit-gate phrase "memory-map dump ... matches `glulxdump` output"
  resolves to two legs: (1) header-field parity against `glulxdump`'s header lines,
  and (2) byte-exact memory-map verification (image bytes on 0..EXTSTART, zeros from
  EXTSTART to ENDMEM) — because `glulxdump` prints no raw memory.
- Checksum computed with the field zeroed per §1.4 — parity with glulxe's
  `perform_verify`.
- `load_story` returns a boolean and performs no dispatch: execution stays M1; the
  loaded/not-loaded state is binary.

**User Intent / Original Prompt** — verbatim, dated:

- 2026-12-29, developer: "create spec for next item (M0 item 3)".
- `docs/roadmap/README.md` (this repo), M0 item 3: "`GlulxeVM.load_story()`: parse
  Glulx header (magic/version/sizes/start/decoding table/checksum)."
- `docs/roadmap/README.md`, M0 exit: "memory-map dump of the compiled sample story
  build matches `glulxdump` output."
- `vm/GlulxeVM.gd` stub comment (current code): "M0: verify 'Glul' magic; capture
  start-func address, mem/stack sizes, decoding-table addrs per the Glulx file-format
  spec; validate checksum (perform_verify parity with C)."

## 2. Not Included

- Story execution and opcode dispatch — M1 scope.
- String decoding — M1 scope.
- Glk window/stream/event I/O — M2 scope.
- Save/restore/undo — M3 scope; graphics — M4; sound — M5; soak/fuzz harness — M6;
  accel/float ports — M7.
- Blorb (`.gblorb`) container handling — M4 scope; M0's input is a bare `.ulx`.
- The `turn_diff.gd` transcript harness (M1 stub) — out of scope; the M0 dump check is
  a separate headless script.
- Alignment validation for the §1.2/§1.3 256-byte constraints — a nonfatal warning in
  the reference's `setup_vm`, not a fatal rejection: the port does not reject
  misaligned fields (SC-15) and does not require the warning's observability.
- Reload semantics — a second `load_story()` call on an already-loaded VM: not named
  by the M0 item, and upstream glulxe has no reload path (one game per process). The
  port defines no reload contract in M0.

## 3. Requirements

- **R-1** — `GlulxeVM.load_story()` SHALL parse the game-file header per Glulx Spec
  3.1.3 §1.4: the nine 32-bit big-endian fields at addresses 0–35 — magic, version,
  RAMSTART, EXTSTART, ENDMEM, stack size, start function, decoding table, checksum —
  and SHALL store each in a named VM state member, reading through `GlulxMemory`'s
  big-endian accessors. A decoding-table value of zero is a valid value per §1.4 and
  is stored as-is.
- **R-2** — `load_story()` SHALL place the game file's stored initial memory (EXTSTART
  bytes) into the VM's memory map and zero-fill the range from EXTSTART to ENDMEM per
  Glulx Spec §1.2 (the M0 exit gate requires the memory map, not the header alone).
- **R-3** — `load_story()` SHALL verify the magic number ('Glul') and the version
  field, accepting game files from version 2.0.0 through 3.1.x inclusive per Glulx
  Spec §1.4, and SHALL NOT accept any other magic or version — returning false and
  leaving the VM's memory, pc, and stack state unchanged from before the call.
- **R-4** — `load_story()` SHALL validate the file with reference-load-path parity and
  SHALL NOT accept a file failing any of these checks — returning false with the same
  unchanged-state rejection as R-3: (a) the checksum — the sum of the entire initial
  memory contents considered as big-endian 32-bit integers with the checksum field
  itself treated as zero (Glulx Spec §1.4); (b) `perform_verify`'s file-length guards
  — file length at least 256 bytes, file length a multiple of 256, and the EXTSTART
  field equal to the actual file length; (c) `setup_vm`'s fatal header guards —
  RAMSTART at least 0x100, EXTSTART at least RAMSTART, ENDMEM at least EXTSTART, stack
  size at least 0x100, and the file long enough to contain the header (at least 36
  bytes); and SHALL NOT reject a file the reference load path accepts — a file
  passing all of (a)–(c) is accepted even where the reference issues only a nonfatal
  alignment warning.
- **R-5** — `load_story()` SHALL NOT execute story code: no opcode dispatch, no
  function-call setup, no Glk invocation, and no pc advancement during the load call
  (execution begins in the M1 execute loop, not in this deliverable).
- **R-6** — the deliverable SHALL NOT modify `vm/GlulxMemory.gd`, `glk/GlkShim.gd`, or
  `glk/Gestalt.gd`: the loader consumes their existing accessor, shim, and gestalt
  behavior unchanged, and the change puts those behaviors at risk.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | The load path in `vm/GlulxeVM.gd` extracts all nine header fields (magic, version, RAMSTART, EXTSTART, ENDMEM, stack size, start function, decoding table, checksum) into named VM state members via `GlulxMemory` big-endian reads. | structural | Static read of `vm/GlulxeVM.gd` asserting each of the nine extractions exists and calls the `GlulxMemory` accessors — no execution. |
| SC-2 | Loading the compiled sample story (parent `dev/builds/disenchantment-bay.ulx`) returns true, and the port's parsed-header dump matches `glulxdump`'s header lines for the same file. | behavioral | Headless Godot run (parent `scripts/godot.sh`) of the M0 dump script calling `load_story` and printing the parsed header fields; diff those lines against `glulxdump`'s header output on the same `.ulx`; zero divergence. This is the first leg of the roadmap M0 exit gate. |
| SC-3 | The loaded memory map is byte-exact: memory[0..EXTSTART) equals the input file's bytes, and memory[EXTSTART..ENDMEM) is all zeros. | behavioral | The SC-2 headless run additionally asserts the two byte ranges directly against the input file and zero fill — no oracle needed. This is the second leg of the roadmap M0 exit gate. |
| SC-4 | A file with a non-Glulx magic number, or a Glulx file whose version field is outside 2.0.0–3.1.x, is rejected: `load_story` returns false and the VM's memory, pc, and stack state are unchanged from before the call. | behavioral | Headless run feeding a magic-mutated copy of the sample (bytes 0–3 replaced) with its checksum recomputed, plus two version-mutated copies of the sample — one below the window (e.g. 0x0001FFFF) and one above it (e.g. 0x00030200) — each with its checksum recomputed; each isolated so only the targeted check can fire; assert false and pre/post state equality. |
| SC-5 | A corrupted story file — one byte flipped in the initial image outside the 36-byte header — is rejected by checksum validation with the same unchanged-state rejection as SC-4. | behavioral | Headless run on a copy of the sample with a single byte flipped at a pinned offset ≥ 36 (outside the header, so magic, version, and header-guard fields are untouched — only the checksum can fire); assert false and unchanged state. |
| SC-6 | A file shorter than 256 bytes is rejected. | behavioral | Headless run on a crafted sub-256-byte file (valid magic/version, EXTSTART set to its length, checksum recomputed); assert false and unchanged state. Such a file necessarily also violates the R-4(c) header guards, so this criterion verifies the rejection outcome — it does not attribute which guard fires. |
| SC-7 | A file whose length is not a multiple of 256 is rejected by the file-length guard. | behavioral | Headless run on a crafted file with valid magic/version, length above 256 but not a multiple of 256, EXTSTART set to its length, checksum recomputed; assert false and unchanged state. |
| SC-8 | A file whose EXTSTART field does not equal its actual file length is rejected by the file-length guard. | behavioral | Headless run on a crafted file with valid magic/version, length a multiple of 256, EXTSTART set to a different value, checksum recomputed; assert false and unchanged state. |
| SC-9 | A file whose RAMSTART field is below 0x100 is rejected by the header-order guard. | behavioral | Headless run on a crafted valid-format file with RAMSTART set below 0x100 and checksum recomputed; assert false and unchanged state. |
| SC-10 | A file whose EXTSTART field is below RAMSTART is rejected by the header-order guard. | behavioral | Headless run on a crafted valid-format file with EXTSTART set below RAMSTART and checksum recomputed; assert false and unchanged state. |
| SC-11 | A file whose ENDMEM field is below EXTSTART is rejected by the header-order guard. | behavioral | Headless run on a crafted valid-format file with ENDMEM set below EXTSTART and checksum recomputed; assert false and unchanged state. |
| SC-12 | A file whose stack-size field is below 0x100 is rejected by the stack-size guard. | behavioral | Headless run on a crafted valid-format file with stack size set below 0x100 and checksum recomputed; assert false and unchanged state. |
| SC-13 | A file shorter than 36 bytes — including empty input — is rejected with no out-of-bounds read and no partial state. | behavioral | Headless run feeding (a) a 35-byte truncation of the sample — valid magic and version still in bytes 0–7, so the magic/version checks pass and the loader must reject via its length/header guards before reading past the input — and (b) a 0-byte input; assert false, no out-of-bounds read or error, and VM state unchanged from before each call. |
| SC-14 | A valid file whose decoding-table field is zero is accepted, and the decoding-table member holds zero. | behavioral | Headless run on a crafted valid-format file with decoding table zero and a correct checksum; assert true and the stored member equals zero. |
| SC-15 | A file the reference load path accepts with only the nonfatal §1.2/§1.3 alignment warning is accepted by the port: `load_story` returns true. | behavioral | Headless run on a crafted valid-format file whose ENDMEM field is not 256-byte aligned (e.g. ENDMEM = EXTSTART + 0x40) while every R-4(a)–(c) check passes and the checksum is correct; assert true. This verifies the accept side of the parity bar — no port-only rejection of the reference's warn-and-load class. |
| SC-16 | During a successful load, no story code runs: pc and prevpc remain at their pre-load values and no GlkShim method is invoked during the call. | behavioral | The SC-2 headless run additionally asserts pc/prevpc unchanged across the call and observes zero GlkShim invocations during it (a counting shim substitute injected by the dump script). |
| SC-17 | `vm/GlulxMemory.gd`, `glk/GlkShim.gd`, and `glk/Gestalt.gd` are byte-identical to their committed pre-change content. | structural | `git diff --exit-code` on the three paths at PR boundary; byte-identity is the preservation check R-6 names. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| Glulx VM Specification 3.1.3 §1.4 (and §1.2/§1.3 for zero-fill and alignment) — https://eblong.com/zarf/glulx/Glulx-Spec.html | Authoritative header layout, version window, checksum rule, and memory-map semantics the requirements cite. | satisfied — fetched live 2026-12-29 by a bounded dispatch |
| Compiled sample story `dev/builds/disenchantment-bay.ulx` (parent repo; product of parent `scripts/build_story.sh` from `dev/test/games/disenchantment-bay`, the inform7-godot-dev#10 adopted sample) | Input to SC-2, SC-3, SC-4, SC-5, and SC-15. | satisfied — artifact exists (checked 2026-12-29) |
| `glulxdump` oracle — extend parent `scripts/build_reference.sh` to also install `glulxdump` into `.tools/ref-terp/bin` (the upstream glulxe tree it clones ships `glulxdump.c`) | SC-2's reference-side header dump. Provisioning work in the parent repo; no parent-side issue yet. | pending |
| `vm/GlulxMemory.gd` (implemented big-endian accessors) | Consumed by the loader; R-6 preserves it. | satisfied |
| Parent `scripts/godot.sh` headless runner | Instrument execution surface. | satisfied |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1, SC-2, SC-14 |
| R-2 | SC-3 |
| R-3 | SC-4 |
| R-4 | SC-5, SC-6, SC-7, SC-8, SC-9, SC-10, SC-11, SC-12, SC-13, SC-15 |
| R-5 | SC-16 |
| R-6 | SC-17 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Roadmap README (M0 item 3, M0 exit gate) | repo doc | `docs/roadmap/README.md` (this repo) | read 2026-12-29 |
| `GlulxeVM.gd` stub + docstring | source | `vm/GlulxeVM.gd` (this repo) | read 2026-12-29 |
| glulxe port notes | repo doc | `docs/spec/glulxe-port-notes.md` (this repo) | read 2026-12-29 |
| file spec (repo layout, harness entry) | repo doc | `docs/spec/file-spec.md` (this repo) | read 2026-12-29 |
| Glulx VM Specification 3.1.3, §1.4 The Header (and §1.2/§1.3) | external spec | https://eblong.com/zarf/glulx/Glulx-Spec.html | fetched live 2026-12-29 by a bounded dispatch |
| Upstream glulxe load path — `files.c` `is_gamefile_valid` (magic/version read + two window guards), `vm.c` `setup_vm` (seven header-field reads, fatal header guards, nonfatal alignment warning), `serial.c` `perform_verify` (checksum sum + file-length guards; the reference invokes it at the runtime `verify` opcode, not at load) | source | https://github.com/erkyrath/glulxe | read live 2026-12-29 by a bounded dispatch |
| Upstream `glulxdump.c` (emits header fields and derived listings, not raw memory) | source | https://github.com/erkyrath/glulxe | read live 2026-12-29 by a bounded dispatch |

## 8. Cost Frame

- **SC-1** — acting costs one static read; skipping it accepts a header parse that
  never materialized into field extraction.
- **SC-2** — acting costs one headless Godot run plus one `glulxdump` run; skipping it
  lets a wrong header layout into M1, where every later transcript diff inherits the
  error.
- **SC-3** — acting costs the byte-range assertions inside the SC-2 run; skipping it
  leaves image placement and zero-fill unverified — a misplaced image corrupts every
  later memory access.
- **SC-4** — acting costs three headless runs on mutated copies (one magic, two
  version-window); skipping it leaves wrong-generation files silently accepted.
- **SC-5** — acting costs one headless run on a pinned-flip copy; skipping it leaves
  checksum validation unverified.
- **SC-6/SC-7/SC-8** — acting costs three headless runs on crafted files; skipping them
  leaves the file-length guards unimplemented while the parity bar claims them.
- **SC-9/SC-10/SC-11/SC-12** — acting costs four headless runs on crafted files;
  skipping them leaves the fatal header guards unimplemented and files the reference
  rejects accepted by the port.
- **SC-13** — acting costs two headless runs on truncations; skipping it risks
  out-of-bounds reads on short input.
- **SC-14** — acting costs one headless run on the crafted zero-decoding-table file;
  skipping it leaves a legitimate §1.4 value unverified.
- **SC-15** — acting costs one headless run on the crafted misaligned-ENDMEM file;
  skipping it leaves the accept side of the parity bar unverified and risks a
  port-only rejection the reference does not make.
- **SC-16** — acting costs the assertions already inside the SC-2 run; skipping it
  risks execution semantics bleeding into M0.
- **SC-17** — acting costs one `git diff`; skipping it risks silent drift in the
  memory/Glk surfaces the whole port depends on.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| File shorter than 36 bytes (truncated header) | Rejected (SC-13); no out-of-bounds read, no partial state. |
| Empty input (0 bytes) | Rejected (SC-13); no state change. |
| Magic correct, version outside 2.0.0–3.1.x | Rejected per R-3 (SC-4). |
| Decoding-table address zero | Accepted per §1.4 (may be zero) and stored as zero (SC-14); no string-table dereference at load time. |
| Checksum-field rule | The checksum word participates as zero during computation (§1.4), never as its stored value. Crafted inputs that must pass every check except the targeted one recompute under this rule (SC-4, SC-6 through SC-15); SC-5 deliberately leaves the stored checksum stale — that staleness is what makes the checksum guard fire. |
| Memory beyond EXTSTART | Zero-filled to ENDMEM per §1.2 (SC-3). |
| File length below 256, not a multiple of 256, or EXTSTART ≠ actual file length | Rejected by R-4's file-length guards (SC-6/SC-7/SC-8); the loader never reads past the input on these paths. |
| RAMSTART below 0x100, EXTSTART below RAMSTART, ENDMEM below EXTSTART, or stack size below 0x100 | Rejected by R-4's fatal header guards (SC-9/SC-10/SC-11/SC-12). |
| EXTSTART/ENDMEM not 256-byte aligned (§1.2/§1.3) | The reference's `setup_vm` treats misalignment as a nonfatal warning, not a rejection; the port accepts the file (SC-15) — no port-only rejection. |
| `load_story` called twice on the same VM | No M0 contract — excluded (§2, reload semantics); upstream glulxe has no reload path. |

## 10. Completion gate

Every success criterion SC-1 through SC-17 passes before this deliverable is complete;
partial implementation is not permitted. A loader that parses but does not validate,
or validates but does not place the image, does not satisfy this spec. For this M0
item the milestone's acceptance gate — the transcript/resource diff against the
reference interpreter — takes the form of SC-2's header parity with `glulxdump`
combined with SC-3's byte-exact memory-map verification.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
