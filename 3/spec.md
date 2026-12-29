# Spec — Roadmap RNG amendment: exact reference RNG port + M3 deferral resolution

## 1. Intent and Executive Summary

**Problem Statement.** The porting roadmap (`docs/roadmap/README.md` + `docs/roadmap/roadmap.yaml`) carries no implementation item for the VM's random-number surface — the `random`/`set_random` opcodes and the RNG algorithm behind them — and the port notes (`docs/spec/glulxe-port-notes.md`, landmine #5) defer the RNG algorithm choice to M3 as an either/or ("port their exact RNG; otherwise native Godot RNG + own state — decide at M3"). Every milestone's acceptance gate is a transcript/resource diff against the upstream reference interpreter, so any gated story that exercises randomness is transcript-identical only with the reference interpreter's exact RNG sequence. An implementer reaching M1 finds no RNG item to build; reaching M3 finds a decision the parity requirement has already forced, presented as still open.

**Root Cause / Motivation.** The original roadmap (authored before the behavior-parity requirement was stated in session) treated the RNG as a persistence concern only — detstate capture for save/restore determinism under M3 — and never enumerated the RNG's home file, `osdepend.c`, in the port-notes port table. The developer's stated requirement — the Godot port must closely match the reference VM so authored gamebooks behave the same — makes the RNG algorithm a behavior-parity duty at M1, not a persistence-time choice.

**Approach Chosen.** Amend the three docs in one small change: M1 gains one granular item (`random`/`set_random` opcodes + exact port of `osdepend.c`'s seeded xoshiro128** RNG; the seed-0 path keeps its spec-mandated native-entropy behavior); M3's RNG text reduces to detstate capture beside the still-open save-format decision; the port-notes port table gains `osdepend.c` (373 lines) and landmine #5 is rewritten to the settled decision.

**Alternatives Considered & Why Discarded.**
- *Native Godot RNG for the deterministic path* — discarded: cannot produce sequence-identical transcripts against reference glulxe; violates the stated parity requirement.
- *Leave the deferral in place (no amendment)* — discarded: the roadmap would keep an already-forced decision open, and the developer directed the revision.
- *A "close enough" RNG approximation* — discarded: the gates are transcript diffs, which require exact sequence parity; the seeded algorithm (xoshiro128**) is small and exactly portable, so approximation buys nothing and costs parity.
- *RNG item placed in M3 only* — discarded: `random`/`set_random` are core VM opcodes (M1's surface), and detstate capture presupposes the RNG exists.

**Key Design Decisions.**
1. Exact xoshiro128** port with sequence-parity against the reference interpreter. Tradeoff: none for correctness — the alternative (native RNG) fails the transcript-diff gates by construction.
2. M1 owns opcodes + algorithm; M3 owns only detstate serialization. Tradeoff: M1 grows by one small item; the split keeps each item single-concern per the developer's step-size instruction.
3. The seed-0 path stays native entropy. The Glulx reference behavior for `set_random(0)` is platform native non-determinism; the item documents this as the spec-mandated exception, never "fixes" it toward determinism.
4. Documentation-only change; milestone statuses (all "proposed") do not move; no GDScript is written by this change.

**User Intent / Original Prompt.** Developer statements, session 2026-12-29, quoted verbatim:
1. "we want the new VM in Godot to closely match the reference VM in behavior so that the gamebooks work the same."
2. "revise roadmap as needed, be sure to keep things broken down into multiple steps to prevent agent overload"
Session discussion (the exploration record) established the facts these statements apply to: the roadmap mentions RNG only as M3's "RNG detstate capture"; `osdepend.c` (glulxe's RNG + memory-allocation home) is absent from the port table; the reference source's own comment names the seeded algorithm xoshiro128** chosen "to aid cross-platform testing and debugging" (parent repo (inform7-godot-dev) provisioned oracle, `.tools/ref-terp/src/glulxe/osdepend.c` lines 14–26, `glulx_setrandom`/`glulx_random`/`glulx_random_get/set_detstate` at lines 230–269); the two currently gated stories contain no randomness usage (grep over `Disenchantment Bay.i7` and `media_smoke.ni`: zero matches), which is why the deferral has not bitten yet.

## 2. Not Included

- Implementing the RNG — no GDScript changes in this change.
- Milestone status moves — M1 and M3 remain `proposed`.
- The save-format decision itself — remains open at M3 (glulx-compatible vs native Godot format).
- Any parent-repo change — the post-merge pointer bump is separate work.
- M6 fuzz-harness changes.

## 3. Requirements

- R-1 (SHALL): the roadmap gains an explicit RNG implementation item covering the `random` and `set_random` opcodes and the RNG algorithm as an exact port of reference glulxe's seeded algorithm — xoshiro128**, from `osdepend.c` — such that seeded runs are sequence-identical to the reference interpreter. [developer statements 1 and 2]
- R-2 (SHALL NOT): no native-Godot-RNG alternative is presented for the deterministic (seeded) path; where the item mentions the seed-0 path, it SHALL state the spec-mandated native-entropy behavior as the exception, never as an alternative algorithm choice. [statement 1]
- R-3 (SHALL NOT): the roadmap leaves no RNG-algorithm decision deferred to M3; the M3 milestone text SHALL retain only the RNG detstate-capture serialization duty and the save-file format decision (glulx-compatible vs native Godot format); the "port their exact RNG vs native Godot RNG — decide at M3" framing SHALL be removed from every doc that carries it. [statement 2]
- R-4 (SHALL): the RNG work enters the roadmap as individually checkable, single-concern checklist items — one M1 item for opcodes + algorithm, detstate capture remaining its own M3 item — preserving the roadmap's per-item granularity; no monolithic multi-concern mega-item SHALL be introduced. [statement 2]
- R-5 (SHALL): the sibling doc `docs/spec/glulxe-port-notes.md` reflects the same settled decision — the port table SHALL include `osdepend.c` with its measured line count (373) and its aggregate SHALL read 8,043 (7,670 + 373), and landmine #5 SHALL state the exact-port decision (xoshiro128**, seed-0 entropy carve-out, M3 keeps detstate capture). [statement 2, "revise roadmap as needed": the amendment as discussed in session, which named the port-notes changes; consistency with R-1/R-3]
- R-6 (SHALL NOT / preservation): no other milestone's items or acceptance gates (M0, M2, M4–M7 and their exit lines), no status vocabulary, no other landmine, and no other port-table entry changes. [statement 2 — minimal, step-wise revision]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | `roadmap.yaml`'s m1 item names `random`/`set_random` and the exact `osdepend.c` xoshiro128** port with sequence parity | structural | grep the m1 item block of `docs/roadmap/roadmap.yaml` for `random`, `set_random`, `xoshiro128`, `osdepend` **and** the parity wording (`exact` or `sequence-identical`) in the item's own text; file parses clean under Python `yaml.safe_load` |
| SC-2 | README's M1 section carries one checkbox stating the RNG port — seeded = sequence-identical to the reference interpreter; seed 0 = native entropy | structural | grep the M1 section of `docs/roadmap/README.md` for the checkbox line containing `xoshiro128`, the seed carve-out, **and** the sequence-parity wording (`sequence-identical` or `exact`) |
| SC-3 | Neither roadmap file's M3 text carries the old RNG-algorithm either/or; M3 retains detstate capture and the save-format decision | structural | grep the M3 passages in both files: `detstate` and save-format language present; RNG-algorithm decision phrasing absent |
| SC-4 | `glulxe-port-notes.md` port table includes `osdepend.c` with count 373 and its aggregate reads 8,043; landmine #5 states the exact-port decision, the seed-0 carve-out, and that M3 keeps detstate capture, and carries no leftover RNG-algorithm decision phrasing | structural | grep the port table for `osdepend` + `373` and the header for `8,043`; grep landmine #5 for `xoshiro128` + the carve-out + the M3-detstate arrangement; no "decide at M3"-style RNG-algorithm phrasing remains anywhere in the doc |
| SC-5 | The added M1 item is one single-concern checkbox; the detstate duty remains an M3 item only | structural | read the M1 section of README **and** the m1 item of `roadmap.yaml` — each carries one single-concern item covering opcodes + algorithm; `detstate` appears in neither M1 item text (M3-only in both files) |
| SC-6 | The diff touches only the M1/M3 passages of the two roadmap files and the named port-notes passages | structural | git diff scope inspection at verify — no hunks in M0/M2/M4–M7 sections, statuses, or other landmines/table entries |
| SC-7 | No RNG-item text in either roadmap file presents a native-Godot-RNG alternative for the seeded path; "native" appears only as the seed-0 entropy exception | structural | grep the RNG-context passages of both files for alternative-presenting phrasing (`Godot RNG`, `native RNG`, an either/or construct); zero such hits; every `native` occurrence names the seed-0 entropy exception |
| SC-8 | Within the touched M1/M3 passages, the unchanged content stays byte-identical: the README M1 Exit and Test story lines, the README M3 Exit line, the m1/m3 `acceptance` fields, and the non-RNG serial.c save/restore/undo text | structural | git diff inspection at verify — the hunks inside the M1/M3 passages touch only the RNG-related wording (the added item, the revised M3 RNG phrasing); the enumerated lines/fields show no changes |

## 5. Dependencies

| Reference | Relationship | Status |
|---|---|---|
| `docs/roadmap/README.md` | file the change edits | satisfied |
| `docs/roadmap/roadmap.yaml` | file the change edits | satisfied |
| `docs/spec/glulxe-port-notes.md` | file the change edits | satisfied |
| parent repo (inform7-godot-dev) provisioned oracle: `.tools/ref-terp/src/glulxe/osdepend.c` | source for the algorithm name and the measured line count | satisfied (measured 2026-12-29) |
| GitHub repo `michael-conrad/inform7-godot` | tracker + issue store hosting the record | satisfied |

## 6. Traceability

| Requirement | Success criteria |
|---|---|
| R-1 | SC-1, SC-2 |
| R-2 | SC-2, SC-7 |
| R-3 | SC-3, SC-4 |
| R-4 | SC-5 |
| R-5 | SC-4 |
| R-6 | SC-6, SC-8 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| Roadmap (human) | document | `docs/roadmap/README.md` | bounded read, 2026-12-29 — current M1/M3 text |
| Roadmap (machine) | document | `docs/roadmap/roadmap.yaml` | bounded read, 2026-12-29 — current m1/m3 entries |
| Port notes | document | `docs/spec/glulxe-port-notes.md` | bounded read, 2026-12-29 — port table, landmine #5 |
| glulxe upstream source | code | parent repo (inform7-godot-dev), provisioned: `.tools/ref-terp/src/glulxe/osdepend.c` | bounded read, 2026-12-29 — xoshiro128** comment (lines 14–26), RNG API (lines 230–269), length 373 (`wc -l`) |
| Developer statements | session record | session transcript 2026-12-29 | quoted verbatim in the intent preamble |

## 8. Cost Frame

Per-SC: the greps and reads are local file checks costing seconds at verify; the YAML parse check re-verifies the machine-readable twin stays valid; SC-6's diff inspection is one git command. Skipping verification costs: the twin docs can diverge (README vs YAML), and the removed deferral can creep back into M3 — the exact defect this change removes.

## 9. Edge Cases

- `roadmap.yaml` must remain parseable after the edit (SC-1's parse check) — a malformed twin breaks the machine-readable contract the README declares.
- The README/YAML twins are edited in lockstep — SC-2 and SC-3's instruments span both files, so a one-sided edit fails.
- The seed-0 path must not be presented as deterministic — SC-2's instrument requires the carve-out named in the added item.
- The "glulx-compatible vs native" phrasing legitimately remains for the save format in M3 — SC-3's instrument must not over-match and demand its removal from the save-format context.
- The port-table aggregate is a within-passage consumer of the `osdepend.c` addition — SC-4's instrument checks the updated sum (8,043), so the table never ships with a total that contradicts its listed entries.
- SC-7's absence check must not over-match the word "native" itself — "native" legitimately appears in the seed-0 entropy carve-out; the instrument targets alternative-presenting phrasing (an either/or naming a Godot RNG as the seeded-path algorithm), not the exception's wording.

## 10. Completion gate

All of SC-1 through SC-8 pass before this deliverable is complete; partial completion is not permitted.

🤖 Co-authored with AI: deepseek-v4-pro (deepseek-v4-pro)
