# Plan — glulxe_gd#8 M0: `GlulxeVM.load_story()` header parse, image placement, checksum validation

## 1. Goal

Implement the M0 story loader in `vm/GlulxeVM.gd` per the approved spec (`.issues/8/spec.md`):
parse the nine 32-bit big-endian header fields through `GlulxMemory` accessors, place the
stored initial image with zero-fill to ENDMEM, validate with reference-load-path parity
(magic/version window, `perform_verify` checksum + file-length guards, `setup_vm` fatal
header guards), reject with unchanged state, and execute no story code. The deliverable
answers the spec's SC-1..SC-17 and is verified with a headless Godot dump/reject script
whose parsed-header lines diff against the reference `glulxdump`.

## 2. Execution surface

- Repository: `dev/addons/glulxe_gd` (the inform7-godot submodule); work lands on branch
  `feature/8-m0-load-story`, base `0bc8908` (the submodule `main` trunk tip, verified at-tip
  against its origin at branch time).
- Parent-repo dependency: the `glulxdump` oracle (spec §5, pending) — built on the parent
  branch `feature/glulxdump-oracle` by extending parent `scripts/build_reference.sh`; it is
  an input instrument for SC-2, not a deliverable of this plan's items.
- Environment facts the instruments rely on: the compiled sample
  `dev/builds/disenchantment-bay.ulx` exists in the parent; the headless runner is parent
  `scripts/godot.sh`; engine runs use the parent's provisioned Godot binary. Headless
  scripts live under `test/m0/` (this repo) and run through godot.sh with
  `--headless --script`.
- Boundary exclusions (each with ground):
  - `vm/GlulxMemory.gd`, `glk/GlkShim.gd`, `glk/Gestalt.gd` untouched — spec R-6.
  - No opcode execution, no string decoding, no Glk dispatch — M1/M2 scope (spec §2).
  - No Blorb handling — M4 scope (spec §2).
  - No `test/harness/turn_diff.gd` changes — out of scope (spec §2).
  - No reload contract — spec §2; `load_story` defines single-load semantics only.
  - Parent `scripts/build_reference.sh` changes ride the parent branch/PR, never this
    submodule's commits — the script is parent-owned.

## 3. Items (one SC set per item)

**Item 1 (SC-1)**
- **Deliverable:** named VM state members for the nine header fields on `GlulxeVM`
  (`magic`, `version`, `ramstart`, `extstart`, `endmem`, `stacksize` exists, `startfunc`,
  `decodingtbl`, `checksum`) populated by `load_story` via `GlulxMemory.read4` at their
  header addresses 0/4/8/12/16/20/24/28/32, plus member-level reset on failure paths.
- **RED:** static read of `vm/GlulxeVM.gd` shows no header-field extraction in
  `load_story` (stub only); the nine named members are absent or unpopulated.
- **GREEN:** add the members and the extraction block reading through `GlulxMemory`'s
  big-endian accessors.
- **Tier marks:** instrument class = fact check (static read); no authored test file.
- **Instrument:** grep/read of `vm/GlulxeVM.gd` asserting each of the nine extractions
  calls `GlulxMemory` (`.read4`) at the correct header address.
- **Guard:** existing `endmem`/`stacksize` members (M1 consumers) keep their semantics;
  the static read confirms no rename or type change.

**Item 2 (SC-2, SC-16)**
- **Deliverable:** the M0 dump script `test/m0/dump_header.gd` (headless SceneTree
  script): loads the sample through a counting GlkShim substitute, calls `load_story`,
  prints the nine parsed fields one per line, and asserts SC-16's invariants — pc/prevpc
  unchanged and zero GlkShim invocations during the call.
- **RED:** running the script on the current stub: `load_story` returns false, prints no
  header, and the SC-16 assert scaffold exits nonzero — diff against `glulxdump` output
  is maximal (fail).
- **GREEN:** header extraction from item 1 makes `load_story` return true on the sample
  and the script print the nine fields (validation guards from items 4–8 ride the same
  call once landed; item 2's GREEN is the true-return plus printed fields).
- **Tier marks:** instrument class = recorded headless dispatch execution (the SC-2
  evidence run); the script is an instrument, not a suite test file.
- **Instrument:** run `dump_header.gd` via `scripts/godot.sh`; diff its header lines
  against `glulxdump`'s header output for the same `.ulx` — zero divergence.
- **Guard:** the sample load must not regress across later items — the dump run re-runs
  at the closure item (item 11) and asserts true + zero divergence again.

**Item 3 (SC-3)**
- **Deliverable:** image placement in `load_story` — copy input bytes 0..EXTSTART into
  `GlulxMemory.mem` and zero-fill EXTSTART..ENDMEM; extend the dump script with both
  byte-range assertions (memory[0..EXTSTART) equals the input bytes; memory[EXTSTART..ENDMEM)
  all zeros) — one run asserts both legs.
- **RED:** the dump run's byte-range assertions fail while `load_story` places no image.
- **GREEN:** the placement copy + zero-fill in `load_story`.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the dump run's byte-range assertions, executed headless.
- **Guard:** byte-exactness asserted directly against the input file — no oracle needed
  (spec SC-3 instrument).

**Item 4 (SC-4)**
- **Deliverable:** magic/version validation: reject non-`'Glul'` magic and versions
  outside 0x00020000–0x00030200 inclusive window (2.0.0–3.1.x), returning false with VM
  state unchanged; plus the mutated-sample harness in the reject script: a magic-mutated
  copy with recomputed checksum, and two version-mutated copies, each isolated so only
  the targeted check can fire.
- **RED:** the reject-script runs on the three mutated copies fail while no magic/version
  rejection is implemented (a loader without these guards keeps load state mutated or
  accepts the copies).
- **GREEN:** magic/version guards in `load_story` before any state mutation.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** reject-script runs on the three mutated copies; assert false and
  pre/post state equality (mem size, pc, prevpc, stackptr).
- **Guard:** a valid file's load is unaffected — item 2's dump run re-checks true.

**Item 5 (SC-5)**
- **Deliverable:** checksum validation per §1.4 as the reference `perform_verify`
  computes it (big-endian 32-bit sum of the entire initial memory with the checksum
  field treated as zero) performed at load time.
- **RED:** reject run on the sample copy with one byte flipped at a pinned offset ≥ 36
  (stale stored checksum) — must return false with unchanged state; fails while no
  checksum check exists (the load would accept or mis-handle the corrupted image).
- **GREEN:** the checksum sum + comparison guard.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the pinned-flip reject run; assert false + unchanged state.
- **Guard:** the intact sample still loads true (item 2 re-run covers).

**Item 6 (SC-6, SC-7, SC-8)**
- **Deliverable:** `perform_verify`'s file-length guards: length ≥ 256, length
  multiple of 256, EXTSTART == actual file length.
- **RED:** reject runs on the three crafted files (sub-256 valid-ish file; length above
  256 non-multiple; non-matching EXTSTART with recomputed checksums) — each asserts
  false + unchanged state; fails while guards are absent (the loader would place an
  over-extending image or crash a short input).
- **GREEN:** the three file-length guards, ordered after parse and before/with the
  checksum so the loader never reads past the input.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the three reject-script runs.
- **Guard:** crafted files are mutated only on the targeted field with checksum
  recomputed — isolation is the harness's own construction (spec SC-7/SC-8 instrument).

**Item 7 (SC-9, SC-10, SC-11, SC-12)**
- **Deliverable:** `setup_vm`'s fatal header guards: RAMSTART ≥ 0x100, EXTSTART ≥
  RAMSTART, ENDMEM ≥ EXTSTART, stack size ≥ 0x100.
- **RED:** reject runs on four crafted files each violating one guard (checksums
  recomputed; assertions false + unchanged state) — fails while guards absent.
- **GREEN:** the four header-order/stack guards.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the four reject-script runs.
- **Guard:** a guard must not fire on files the reference accepts — item 10's crafted
  misaligned-ENDMEM file exercises the boundary.

**Item 8 (SC-13)**
- **Deliverable:** short-input guards: reject files < 36 bytes (including 0 bytes)
  before any header read, with no out-of-bounds read and no partial state; the 35-byte
  truncation and 0-byte inputs join the reject script.
- **RED:** reject runs on (a) 35-byte truncation, (b) 0-byte input — at this item's
  cycle the parse path (items 1–5) indexes out of bounds or partially mutates state on
  short input without the guard.
- **GREEN:** length check ≥ 36 before parsing (subsumes part of item 6's ordering).
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the two truncation reject runs; assert false, no script error,
  unchanged state.
- **Guard:** the guard order must keep `load_story` from reading past the input on
  every rejection path (asserted by the runs' clean exit).

**Item 9 (SC-14) — accept run, absence-observing**
- **Deliverable:** the reject-script accept case for a crafted valid file with
  decoding-table 0 and a correct checksum (assert true, `decodingtbl == 0`).
- **RED:** at this item's cycle the accept run fails if and only if the landed guard
  set (items 4–8) contains a guard that rejects decoding-table 0 or stores it
  non-zero; the item's RED is live as a guard-design defect against the full landed
  guard set, verified simultaneously by item 10's enumeration.
- **GREEN:** no code change expected; a failure routes to the guard design, not to a
  new guard.
- **Tier marks:** instrument class = recorded headless dispatch execution.
- **Instrument:** the accept run (with item 10's enumeration as its falsifiable
  cross-check).
- **Guard:** none beyond the run itself (new path).

**Item 10 (SC-15) — accept run, absence-observing, with enumeration**
- **Deliverable:** (a) the accept run on a crafted valid file whose ENDMEM is not
  256-aligned (ENDMEM = EXTSTART + 0x40), asserting true; (b) the static guard-set
  enumeration: read the landed `load_story` and list every rejection condition it
  contains, then diff that list against the spec's exhaustive R-3/R-4 set — any extra
  condition (an alignment check, or any port-only rejection) is a found defect.
- **RED:** the accept run fails if any alignment rejection exists; the enumeration
  diff fails if the landed guard set exceeds the R-3/R-4 set. Both are live at this
  item's cycle: the enumeration runs against the fully landed file, not an assumed
  state, and only passes when the actual code contains exactly the R-3/R-4 rejections.
- **GREEN:** no code change expected on the happy path; an enumeration defect routes
  to removing the extra guard.
- **Tier marks:** instrument class = recorded headless dispatch execution + fact check
  (enumeration).
- **Instrument:** the misaligned-ENDMEM accept run + the guard-set enumeration diff.
- **Guard:** the enumeration is the exhaustive backstop that no port-only rejection
  can hide outside the crafted-file coverage.

**Item 11 (SC-1 closure, SC-14/SC-15/SC-2 re-observers) — closure verification (fact-check item, no RED/GREEN cycle)**
- **Deliverable:** the cycle-end verification pass over the fully landed state, recorded
  as the implementation's closure evidence: (a) static read of `vm/GlulxeVM.gd` — the
  nine extractions with correct addresses and `GlulxMemory` accessor calls; (b) the
  final dump run on the sample (item 2's script) re-executed post-guard-landing: true
  return, zero `glulxdump` divergence, SC-16 invariants, and item 3's byte-range
  assertions; (c) items 9–10's accept runs re-executed post-guard-landing; (d) the
  guard-set enumeration re-run and diffed clean.
- **RED:** n/a — closure item; its content is the recorded pass/fail of (a)–(d), each
  carried by its live instrument, executed at this cycle.
- **GREEN:** none past items 1–10.
- **Tier marks:** instrument class = fact check + recorded dispatch evidence (the
  re-executed runs).
- **Instrument:** the four recorded results (a)–(d) at cycle end.
- **Guard:** this pass is the guard for the whole implementation's shape — the last
  evidence before PR prep.

**Item 12 (SC-17) — preservation check at PR boundary (structural, no RED/GREEN cycle)**
- **Deliverable:** verification that the three preserved files are byte-identical to
  their pre-change content, performed at PR-prep time.
- **RED:** n/a — preservation check; the R-6 preservation holds while items 1–10 commit
  only `vm/GlulxeVM.gd` and `test/m0/`.
- **GREEN:** none — the item is the boundary check itself.
- **Tier marks:** instrument class = fact check.
- **Instrument:** `git diff --exit-code` on `vm/GlulxMemory.gd`, `glk/GlkShim.gd`,
  `glk/Gestalt.gd` against the base tip `0bc8908` at PR-prep time.
- **Guard:** the diff itself is the guard (R-6).

## 4. Dependency order

1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 (closure) → 12 (PR-boundary).
Item 2's dump script is the shared instrument harness items 3–10 extend (the reject
script reuses the dump script's load + state-equality helpers); item 1's members are the
precondition for the parse; the validation guards (4–8) come after placement (3) so each
reject run also exercises a parse-capable loader; items 9–10 (accept runs + enumeration)
come after the full guard set lands because the acceptance and absence conditions are
verified against the complete landed guard set; item 11 re-observes the behavioral
evidence over the final landed state at cycle end; item 12 runs at PR-prep because
byte-identity is a property of the final tree, not of intermediate commits.

## 5. Deferrals

- `glulxdump` provisioning mechanics (parent script edit + build): owned by the spec §5
  dependency row; performed on the parent branch, reported in the PR Provenance.
- Parent-side issue filing for the glulxdump provisioning: none exists (spec records this
  status); rides without a parent issue per the branch card's no-issue provenance rule.
- Commit tier placement of the reject/dump scripts: they live in `test/m0/` as
  committed instrument scripts (light tier; no default-run coupling), per the
  test-discipline mark-on-creation vocabulary — final disposition stated in §7.

## 6. Traceability

| Item | SC(s) |
|------|-------|
| 1 | SC-1 |
| 2 | SC-2, SC-16 |
| 3 | SC-3 |
| 4 | SC-4 |
| 5 | SC-5 |
| 6 | SC-6, SC-7, SC-8 |
| 7 | SC-9, SC-10, SC-11, SC-12 |
| 8 | SC-13 |
| 9 | SC-14 |
| 10 | SC-15 |
| 11 | SC-1 (closure), SC-2, SC-3, SC-14, SC-15, SC-16 (re-observers) |
| 12 | SC-17 |

## 7. Verification summary

- Fact checks (static reads): items 1, 10 (enumeration), 11 (closure read), 12.
- Recorded dispatch evidence: headless dump run (SC-2/SC-3/SC-16) + the reject-script
  runs (SC-4..SC-15), executed through parent `scripts/godot.sh` with the parent's
  provisioned engine; outputs captured in the cycle record.
- Authored tests: none in a suite-test file; the instrument script `test/m0/dump_header.gd`
  (+ its mutated-copy helpers) is committed as a light-tier instrument and is not wired
  into any default run — it executes on demand via godot.sh.
- Unobserved failure modes and their routes: (a) a subtle checksum or endianness
  divergence invisible to the mutated-copy isolation — caught by SC-2's `glulxdump`
  diff and by the sample's genuine checksum round-trip; (b) a guard the reference
  rejects but the port misses, with no crafted file covering it — caught by item 10/11's
  exhaustive guard-set enumeration against R-3/R-4 (the instrument is a diff over the
  landed file, not recall); (c) preserved-file drift — caught by SC-17's `git diff`;
  (d) engine-run harness defects producing false greens — caught by the runs' explicit
  true/false and unchanged-state asserts (each run states its expected outcome and fails
  the cycle otherwise).

## 8. Status boundary

No status fields are carried in this body; implementation state lives in the pipeline
record and the validation record (`.issues/8/audit/validation.yaml`).
