# Spec — Roadmap M3 save-format decision: adopt the glulx-compatible save format

## 1. Intent and Executive Summary

**Problem Statement.** The porting roadmap (`docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml`) carries M3's save-file format as an open either/or — "format decision (**glulx-compatible** vs **native Godot format** — document once)". The decision is a design fork presented as still open; an implementer reaching M3 has no settled target, and sibling roadmap content (M7's "save-format interop tests vs Gargoyle") is written as if the answer could go either way.

**Root Cause / Motivation.** The roadmap was authored with the fork deliberately undecided — a deferral consistent with the original spec's own text, which listed "the save-format decision itself" among M3-adjacent items left open (glulxe_gd#3, Not Included). With the roadmap's acceptance gates being transcript/resource diffs against the reference interpreter, a native Godot save format is on a collision course with that discipline: restore determinism and cross-game save/restore parity with reference glulxe's `serial.c` format are directly observable, and the M7 interop-vs-Gargoyle item only makes sense if saves are in the reference format. The developer has now stated the decision.

**Approach Chosen.** A documentation-only amendment to the two roadmap files: M3 records the save-format decision as **the glulx-compatible save format** (the reference `serial.c` on-disk format, ported per the roadmap's parity discipline) and drops the either/or framing; the native-Godot-format option is no longer presented as a candidate. Milestone statuses, all other M3 content, and every other milestone stay untouched.

**Alternatives Considered & Why Discarded.**
- *Native Godot save format* — discarded by the developer's stated decision, and on the merits: gated transcripts require save/restore round-trips to behave with reference parity, and a native format would forfeit the M7 interop-vs-Gargoyle gate the roadmap already commits to. It appears in the artifact only as the option that was rejected, never as a live alternative.
- *Leave the decision open at M3 (no amendment)* — discarded: the developer directed the decision be recorded; an already-settled fork presented as open is the same defect the roadmap's RNG deferral amendment (glulxe_gd#3) fixed for that surface.
- *Amending M7 instead of (or in addition to) M3* — discarded: the decision's natural home is M3, where the fork is presented; M7's interop item needs no text change once M3 settles the format in its favor.
- *A hybrid (glulx-compatible plus a native Godot side-channel)* — discarded: nothing in the developer's statement licenses two formats, and the M3 exit criterion is a single round-trip; adding an unspecified second format is invention.

**Key Design Decisions.**
1. The glulx-compatible format is recorded as the decided M3 format, with the rationale (reference-parity gates + M7 interop) stated beside it so the "document once" instruction from the original roadmap item is satisfied. Tradeoff: one extra sentence of rationale in two docs — negligible.
2. Documentation-only change; no milestone status moves; no GDScript is written. Tradeoff: implementation detail (serialize opcode surface, `glk_stream_.*_record` interplay) stays with the future M3 plan, which works from the settled M3 text.
3. The native-Godot-format option is removed as a candidate rather than retained in a "rejected" list. Tradeoff: slightly less decision history in the artifact; the rejected alternative is recorded here in the spec instead, which is where alternatives live per this standard.

**User Intent / Original Prompt.** Developer statement, session 2026-12-29, quoted verbatim:
1. "Check the roadmap. We should plan on 'The save-format decision at M3 (glulx-compatible vs native Godot format).' to use the glulx-compatible format." — the quote inside the statement paraphrases (does not reproduce) the roadmap's M3 fork text, which §7 quotes verbatim from `docs/roadmap/README.md`; the directive is that the plan-of-record uses the glulx-compatible format.

Session-established facts the statement applies to: roadmap `README.md` M3 carries the either/or with a "document once" note; `roadmap.yaml` `m3-persistence` carries the same fork in its `description`; the M7 item ("save-format interop tests vs Gargoyle") presupposes a compatible format to interop against; glulxe_gd#3's Not-Included section explicitly left this decision open, so it belongs to a separate record.

## 2. Not Included

- Implementing save/restore — no `serial.c` port code is written by this change; M3's implementation duty stays listed and untouched.
- The RNG work — governed by glulxe_gd#3 and outside this record.
- Any parent-repo change — the post-merge pointer bump is separate work.
- Milestone status moves — all milestones keep their current statuses; M3 remains `proposed`.
- Changes to M0–M2 or M4–M7 milestone text — the decision's blast radius is M3's own text (M7 is unaffected in wording; the decision makes it meaningful).

## 3. Requirements

- R-1 (SHALL): the roadmap's M3 milestone records the save-file format decision as the **glulx-compatible save format** (the reference interpreter's `serial.c` on-disk format), with a one-sentence rationale naming the acceptance-gate parity discipline and the M7 interop gate as the grounds — in both `docs/roadmap/README.md` and `docs/roadmap/roadmap.yaml` (`m3-persistence`). [developer statement 1]
- R-2 (SHALL NOT): the either/or framing is removed from every roadmap doc that carries it — no roadmap text presents the native Godot save format as an open or live candidate for M3; where the decision text survives, the native format appears only, if at all, as the option that was not chosen. The sibling doc `docs/spec/glulxe-port-notes.md` is in this removal's scope for its own fork surface: landmine #6 (its save-format landmine, companion to the landmine #5 surface this change family already edits) SHALL state the settled glulx-compatible decision and SHALL NOT carry the "either port it exactly or define a native format ... M3 decision" fork phrasing. [developer statement 1; roadmap M3 text as of 2026-12-29; blocker re-evaluation 2026-12-29 — verify-reviewer finding]
- R-3 (SHALL NOT — preservation): every M3 element other than the format decision — the `serial.c` port duty (save/restore/undo), RNG detstate capture, the exit criterion (save → quit → restore → continue, transcript identical; undo chain works), and M3's `proposed` status — is unchanged by the amendment; no other milestone's text or status changes. [developer statement 1 — the directive names only the format decision as the change's subject; the either/or fork text (§1.6, observed roadmap state 2026-12-29) is the only passage carrying the undecided framing, so the preservation bound is the statement's subject-matter bound plus that observed state]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | `docs/roadmap/README.md`'s M3 section states the save format is glulx-compatible (the reference `serial.c` format) with the parity/interop rationale, and no longer carries the undecided either-or text. | structural | Read the M3 section (Markdown-normalized: strip `*` emphasis markers); assert presence of all four decision/rationale patterns — `glulx-compatible`, `serial.c`, `parity`, `interop` — and zero occurrences of the fork phrasing (`glulx-compatible vs native`, `vs native Godot format`, `document once`). |
| SC-2 | `docs/roadmap/roadmap.yaml`'s `m3-persistence` entry states the decided glulx-compatible format — with the rationale grounds per R-1 — and no longer carries the fork phrasing. | structural | Read the `m3-persistence` entry's `description` (+ `acceptance` + `files`); assert presence of all four decision/rationale patterns — `glulx-compatible`, `serial.c`, `parity`, `interop` — and zero matches within the entry's own text (normalized) for the fork patterns (`glulx-compatible vs`, `vs native`, `document once`). |
| SC-3 | The undecided framing is absent roadmap-wide. | structural | Grep `docs/roadmap/` for fork-pattern matches — against text normalized by stripping `*` emphasis markers — for the patterns (`glulx-compatible vs`, `vs native Godot`, `document once`); assert zero matches. |
| SC-4 | The M3 milestone's other content, the M7 item, and all milestone statuses are bit-identical to their pre-amendment state — only the format-decision passages changed. | structural | `git diff` of the amendment commit: assert only `docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml`, and the landmine #6 passage of `docs/spec/glulxe-port-notes.md` are touched; assert the touched hunks show changes only within the format-decision passages (M3 text, the yaml `description`, landmine #6), with `serial.c`/RNG-detstate lines, the M3 acceptance line, M7 text, and every `status:` line unchanged. |
| SC-5 | `docs/spec/glulxe-port-notes.md` landmine #6 states the settled glulx-compatible decision (reference format, ported exactly; M7 Gargoyle interop context) and carries no fork phrasing presenting the native format as a live M3 choice. | structural | Read landmine #6: assert presence of `glulx-compatible` and the decided framing (`Decided` + port-exactly/interop wording); assert zero matches for the fork patterns (`or define a native format`, `M3 decision`). |

## 5. Dependencies

| Reference | Relationship | Status |
|---|---|---|
| glulxe_gd#3 | Sibling roadmap amendment (RNG); its Not-Included section explicitly reserved the save-format decision as out of its scope — this record consumes that reservation. Merge-order awareness only (the two amendments touch the same yaml `description` line; they reconcile as they merge) | satisfied (as scope boundary, not as prerequisite) |
| `docs/roadmap/README.md`, `docs/roadmap/roadmap.yaml` | The deliverable's target files — the M3 decision passages R-1 and R-2 edit | pending |

## 6. Traceability

| Requirement | SCs |
|---|---|
| R-1 | SC-1, SC-2 |
| R-2 | SC-2, SC-3, SC-5 |
| R-3 | SC-4, SC-5 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| Roadmap README, M3 section | document (repos-side) | `dev/addons/glulxe_gd/docs/roadmap/README.md` M3 (decision text line 26) | Read 2026-12-29: "format decision (**glulx-compatible** vs **native Godot format** — document once)" |
| Roadmap YAML, m3-persistence | document (repos-side) | `dev/addons/glulxe_gd/docs/roadmap/roadmap.yaml` m3-persistence (description line 21) | Read 2026-12-29: "serial.c port (save/restore/undo) + RNG detstate; format decision glulx-compatible vs native" |
| Roadmap README, M7 | document (repos-side) | `dev/addons/glulxe_gd/docs/roadmap/README.md` M7 (line 45) | Read 2026-12-29: "save-format interop tests vs Gargoyle" |
| glulxe_gd#3 spec | artifact (this store) | `.issues/3/spec.md` §2 Not Included | Read 2026-12-29: "The save-format decision itself — remains open at M3 (glulx-compatible vs native Godot format)" |
| developer statement | session record | Session 2026-12-29 chat | Quoted verbatim in §1.6 |
| Port-notes landmine #6 | document (repos-side) | `docs/spec/glulxe-port-notes.md` landmine 6 | Read 2026-12-29: the surviving fork phrasing found by the verify reviewer (blocker re-evaluation 2026-12-29, R-2 scope extension) |

## 8. Cost Frame

- SC-1/SC-2/SC-3: acting — one grep/read pass over two small docs at the commit, minutes; skipping — the roadmap re-presents a settled fork as open, and an M3 implementer re-litigates the decision or, worse, implements the native format against the developer's stated plan of record.
- SC-4: acting — one `git diff` read of the doc commit; skipping — a documentation amendment that silently rewrites milestone scope (the preservation risk) escapes notice; docs-only changes make accidental scope creep the cheapest defect class to let past, and the most misleading once it enters the plan-of-record.

## 9. Edge Cases

- **Condition:** the RNG amendment (glulxe_gd#3) merges first and rewrites M3's yaml `description` line — the line where the fork phrasing R-2 removes happens to live. **Expected behavior:** this amendment's delta applies to M3's post-RNG text — however the entry reads post-merge, the fork phrase (if it survives there) is removed and the decision text lands, with no other M3 content disturbed (SC instruments read the entry's content, not its line coordinates). **Resolution:** the yaml amendment is authored against the entry's content, not its coordinates.
- **Condition:** a future grep matches the phrase "vs native" outside M3 (for example M7's "interop tests vs Gargoyle"). **Expected behavior:** M7's text is a different comparison (target of an interop test, not an undelivered format fork) and stays worded as-is; the instrument pattern in SC-3 does not flag it. **Resolution:** stated here so the SC-3 pattern is not widened to hit M7's legitimate phrasing.
- **Condition:** a reader interprets the decided M3 text as constraining the *implementation* of save (chunk layout, streams). **Expected behavior:** the decision constrains the on-disk format only — it is the reference `serial.c` format; implementation detail stays with the future M3 plan. **Resolution:** R-1's parenthetical names the reference format as the decision's subject.

## 10. Completion gate

Every success criterion (SC-1 through SC-5) passes before this deliverable is complete. Partial implementation — for example, updating one of the two roadmap files, or updating M3 M-text but leaving the fork phrasing behind — is not permitted; the amendment is complete only when the full criterion set passes on the amendment commit.

🤖 Co-authored with AI: GLM-5.3-Flash (glm-5.3-flash)
