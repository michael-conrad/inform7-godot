# Spec — M0: GlulxeVM.load_story() header parse, image placement, checksum validation

## 1. Intent and Executive Summary

**Problem Statement** — `GlulxeVM.load_story()` is a stub: it cannot verify or parse any
story file, so no Glulx image can enter the VM. Every downstream milestone (M1 opcode
execution, M2 text I/O, M3+ saves) needs a loaded, verified memory image, and M0's
exit gate — a memory-map dump of the compiled sample story matching the reference
`glulxdump` output — cannot run while the loader is a stub.

**Root Cause / Motivation** — The port began as a skeleton: `load_story()` was declared
with its M0 contract but left unimplemented ("implement in M0"). The loader is the
single entry point where header validation and image placement must be exact, because
M1–M6 acceptance gates all diff transcripts/resources against the reference
interpreter — a loader that mis-parses the header or accepts corrupt images silently
poisons every later gate.

**Approach Chosen** — Port the reference load path of upstream glulxe in GDScript
inside `GlulxeVM.load_story(bytes)`: magic/version validation per `files.c`
`is_gamefile_valid`, the nine header-field reads per `vm.c` `setup_vm`, and `serial.c`
`perform_verify` for the checksum sum and the file-length guards — all per Glulx Spec
3.1.3 §1.4/§1.2; parse the nine 32-bit header fields into named VM state members
through the existing `GlulxMemory` big-endian accessors; place the stored initial
image into memory with zero-fill to ENDMEM per §1.2; return true/false without
executing story code.

**Alternatives Considered & Why Discarded**

- Deferring checksum/version validation to M1 execution — discarded: the M0 exit gate
  names dump parity for the loaded image, and accepting a corrupt image at M0 shifts
  every later transcript-diff gate onto a suspect foundation.
- A bespoke header parse instead of the `GlulxMemory` accessors — discarded:
  `GlulxMemory` is the port's single big-endian memory surface; a second access path
  creates drift between the loader and the VM core.
- Loading via Blorb extraction — discarded: M0's input is a bare `.ulx`; Blorb is M4
  scope.
- Parsing header fields without placing the initial image — discarded: the M0 exit
  gate's dump parity requires the memory map, not the header alone.

**Key Design Decisions**

- Named VM state members for all nine header fields (magic, version, ramstart,
  extstart, endmem, stacksize, startfunc, decodingtbl, checksum), matching glulxe.h's
  globals where they exist and adding the rest.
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
- Alignment handling beyond the reference load path's behavior (Glulx Spec §1.2/§1.3
  256-byte constraints — a nonfatal warning in the reference's `setup_vm`, not a
  `perform_verify` check): the port carries no port-only policy; it matches the
  reference.

## 3. Requirements

- **R-1** — `GlulxeVM.load_story()` SHALL parse the game-file header per Glulx Spec
  3.1.3 §1.4: the nine 32-bit big-endian fields at addresses 0–35 — magic, version,
  RAMSTART, EXTSTART, ENDMEM, stack size, start function, decoding table, checksum —
  and SHALL store each in a named VM state member, reading through `GlulxMemory`'s
  big-endian accessors.
- **R-2** — `load_story()` SHALL place the game file's stored initial memory (EXTSTART
  bytes) into the VM's memory map and zero-fill the range from EXTSTART to ENDMEM per
  Glulx Spec §1.2 (the M0 exit gate's dump requires the memory map, not the header
  alone).
- **R-3** — `load_story()` SHALL verify the magic number ('Glul') and the version
  field, accepting game files from version 2.0.0 through 3.1.x inclusive per Glulx
  Spec §1.4, and SHALL NOT accept any other magic or version — returning false and
  leaving the VM's memory, pc, and stack state unchanged from before the call.
- **R-4** — `load_story()` SHALL validate the file with `perform_verify` parity: (a)
  the checksum — the sum of the entire initial memory contents considered as big-endian
  32-bit integers with the checksum field itself treated as zero (Glulx Spec §1.4);
  and (b) the reference's file-length guards — file length at least 256 bytes, file
  length a multiple of 256, and the EXTSTART field equal to the actual file length;
  and SHALL NOT accept a file failing any of these — returning false with the same
  unchanged-state rejection as R-3.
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
| SC-2 | Loading the compiled sample story (parent `dev/builds/disenchantment-bay.ulx`) returns true and produces a memory-map dump whose header fields and initial memory contents match `glulxdump`'s output for the same file. | behavioral | Headless Godot run (parent `scripts/godot.sh`) of the M0 dump script calling `load_story` and printing the memory map; diff against `glulxdump` on the same `.ulx`; zero divergence. This is the roadmap M0 exit gate. |
| SC-3 | A file with a non-Glulx magic number, or a Glulx file whose version field is outside 2.0.0–3.1.x, is rejected: `load_story` returns false and the VM's memory, pc, and stack state are unchanged from before the call. | behavioral | Headless run feeding a crafted bad-magic file (junk bytes) and a version-mutated copy of the sample with its checksum recomputed (so only the version check can fire); assert false and pre/post state equality. |
| SC-4 | A corrupted story file — one byte flipped in the initial image outside the magic and version fields (bytes 0–7) — is rejected by checksum validation with the same unchanged-state rejection as SC-3. | behavioral | Headless run on a copy of the sample with a single byte flipped at a pinned offset beyond the version field (so only the checksum check can fire); assert false and unchanged state. |
| SC-4b | A file shorter than 256 bytes is rejected by the reference's file-length guard. | behavioral | Headless run on a crafted file with valid magic/version, length below 256, EXTSTART set to its length, and its checksum recomputed — so only the length guard can fire; assert false and unchanged state. |
| SC-4c | A file whose length is not a multiple of 256 is rejected by the reference's file-length guard. | behavioral | Headless run on a crafted file with valid magic/version, length above 256 but not a multiple of 256, EXTSTART set to its length, checksum recomputed; assert false and unchanged state. |
| SC-4d | A file whose EXTSTART field does not equal its actual file length is rejected by the reference's file-length guard. | behavioral | Headless run on a crafted file with valid magic/version, length a multiple of 256, EXTSTART set to a different value, checksum recomputed; assert false and unchanged state. |
| SC-5 | During a successful load, no story code runs: pc and prevpc remain at their pre-load values and no GlkShim method is invoked during the call. | behavioral | The SC-2 headless run additionally asserts pc/prevpc unchanged across the call and observes zero GlkShim invocations during it (a counting shim substitute injected by the dump script). |
| SC-6 | `vm/GlulxMemory.gd`, `glk/GlkShim.gd`, and `glk/Gestalt.gd` are byte-identical to their committed pre-change content. | structural | `git diff --exit-code` on the three paths at PR boundary; byte-identity is the preservation check R-6 names. |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| Glulx VM Specification 3.1.3 §1.4 — https://eblong.com/zarf/glulx/Glulx-Spec.html | Authoritative header layout, version window, and checksum rule the requirements cite. | satisfied — fetched live 2026-12-29 by bounded dispatch |
| Compiled sample story `dev/builds/disenchantment-bay.ulx` (parent repo; product of parent `scripts/build_story.sh` from `dev/test/games/disenchantment-bay`, the inform7-godot-dev#10 adopted sample) | Input to SC-2, SC-3, and SC-4. | satisfied — artifact exists (checked 2026-12-29) |
| `glulxdump` oracle — extend parent `scripts/build_reference.sh` to also install `glulxdump` into `.tools/ref-terp/bin` (the upstream glulxe tree it clones ships `glulxdump.c`) | SC-2's reference-side dump. Provisioning work in the parent repo; no parent-side issue yet. | pending |
| `vm/GlulxMemory.gd` (implemented big-endian accessors) | Consumed by the loader; R-6 preserves it. | satisfied |
| Parent `scripts/godot.sh` headless runner | Instrument execution surface. | satisfied |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1, SC-2 |
| R-2 | SC-2 |
| R-3 | SC-3 |
| R-4 | SC-4, SC-4b, SC-4c, SC-4d |
| R-5 | SC-5 |
| R-6 | SC-6 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Roadmap README (M0 item 3, M0 exit gate) | repo doc | `docs/roadmap/README.md` (this repo) | read 2026-12-29 |
| `GlulxeVM.gd` stub + docstring | source | `vm/GlulxeVM.gd` (this repo) | read 2026-12-29 |
| glulxe port notes | repo doc | `docs/spec/glulxe-port-notes.md` (this repo) | read 2026-12-29 |
| file spec (repo layout, harness entry) | repo doc | `docs/spec/file-spec.md` (this repo) | read 2026-12-29 |
| Glulx VM Specification 3.1.3, §1.4 The Header | external spec | https://eblong.com/zarf/glulx/Glulx-Spec.html | fetched live 2026-12-29 by bounded dispatch (report in session) |
| Upstream glulxe load path — `files.c` `is_gamefile_valid` (magic/version), `vm.c` `setup_vm` (header reads, nonfatal alignment warning), `serial.c` `perform_verify` (checksum sum + file-length guards) | source | https://github.com/erkyrath/glulxe | fetched live 2026-12-29 by the validation dispatch (findings F1/F3 grounds) |

## 8. Cost Frame

- **SC-1** — acting costs one static read; skipping it accepts a header parse that
  never materialized into field extraction.
- **SC-2** — acting costs one headless Godot run plus one `glulxdump` run; skipping it
  lets a wrong layout or image placement into M1, where every later transcript diff
  inherits the error.
- **SC-3/SC-4** — acting costs two headless runs on mutated copies; skipping them
  leaves acceptance of corrupt or wrong-generation files silent, poisoning all
  downstream gates.
- **SC-4b/SC-4c/SC-4d** — acting costs three headless runs on crafted files with
  recomputed checksums; skipping them leaves the reference's file-length guards
  unimplemented while the parity bar claims them, and lets the loader read past short
  or mismatched images.
- **SC-5** — acting costs the assertions already inside the SC-2 run; skipping it
  risks execution semantics bleeding into M0.
- **SC-6** — acting costs one `git diff`; skipping it risks silent drift in the
  memory/Glk surfaces the whole port depends on.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| File shorter than 36 bytes (truncated header) | Returns false; no out-of-bounds read, no partial state. |
| Empty input (0 bytes) | Returns false; no state change. |
| Magic correct, version outside 2.0.0–3.1.x | Rejected per R-3 (SC-3). |
| Decoding-table address zero | Accepted per §1.4 (may be zero) and stored; no string-table dereference at load time. |
| Checksum-field rule | The checksum word participates as zero during computation (§1.4), never as its stored value. |
| Memory beyond EXTSTART | Zero-filled to ENDMEM per §1.2; the dump reflects that. |
| EXTSTART/ENDMEM not 256-byte aligned (§1.2/§1.3) | The reference's `setup_vm` treats misalignment as a nonfatal warning, not a rejection; the port matches the reference — no port-only rejection. |
| File length below 256 bytes, not a multiple of 256, or EXTSTART ≠ actual file length | Rejected by R-4's file-length guards (SC-4b/SC-4c/SC-4d); the loader never reads past the input on these paths. |
| Header complete but stored image shorter than EXTSTART | The EXTSTART ≠ actual-length guard case — rejected before any read past the input (SC-4d). |
| `load_story` called twice on the same VM | The second call replaces the image and resets VM state from the new image; no leakage from the prior load. |

## 10. Completion gate

Every success criterion SC-1 through SC-6 — including SC-4b, SC-4c, and SC-4d —
passes before this deliverable is complete;
partial implementation is not permitted. A loader that parses but does not validate,
or validates but does not place the image, does not satisfy this spec. For this M0
item the milestone's acceptance gate — the transcript/resource diff against the
reference interpreter — takes the form of SC-2's dump parity with `glulxdump`.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
