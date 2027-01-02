## 1. Intent and Executive Summary

**Problem Statement.** The M1 milestone has no integration spec owning its exit gate — "a no-input story (banner → `op_quit`) runs headless; transcript == reference" — nor the minimal Glk surface that gate needs (the headless output buffer and `put_char`/`select`/`exit` selectors). This is the unit that proves the whole M1 composition works end-to-end.

**Root Cause / Motivation.** The umbrella (inform7-godot#17) R-8(a) resolved the M1/M2 boundary: M1 includes the headless stream-output slice + minimal Glk surface, while visual `RichTextLabel` rendering and the full selector surface stay M2. R-9 records the M1 gate as a behavioral criterion on the integration sub-spec. This spec realizes both.

**Approach Chosen.** Extend `glk/GlkShim.gd` with the minimal selector subset (a headless output buffer, `put_char`, `select` → quit, `exit`) reached via `op_glk`; author a micro "banner + quit" story under `test/games/`; run it headless on both the port and the reference interpreter and diff the transcripts (zero divergence).

**Alternatives Considered & Why Discarded.**

- Skip the banner output and diff only VM state — discarded: the umbrella's M1 exit gate is a *transcript* diff, which requires emitting the banner.
- Pull the full Glk surface into M1 — discarded: visual windows and the line/char event loop are M2; only the headless slice is needed here.

**Key Design Decisions.**

1. The minimal Glk slice is a headless output buffer (bytes accumulate in a `PackedByteArray`/string), not a visual `RichTextLabel`. Tradeoff: M1 can run deterministically headless; visual rendering lands in M2.
2. The gate is a transcript diff against the reference interpreter (`.tools/ref-terp/bin/glulxe`), not a self-consistency check. Tradeoff: the oracle is the authority.

**User Intent / Original Prompt** — verbatim, dated (2026-12-30, this session): "item 4; the road map needs adjustment - do so as a part of the spec set"; "proceed to spec".

Umbrella source (inform7-godot#17): R-8(a) (minimal Glk slice), R-9 (the banner → quit gate), the Integration dependency-order item (11).

## 2. Not Included

- The full Glk selector surface, visual `RichTextLabel` rendering, and the line/char event loop — M2.
- The `detrandom` glulxercise transcript gate — M2.
- Save/restore/undo — M3.

## 3. Requirements

- **R-1 (SHALL):** `glk/GlkShim.gd` SHALL expose the minimal selector subset reached via `op_glk`: a headless output buffer plus `put_char`, `select` (returning quit on a no-input run), and `exit`. [umbrella R-8(a)] — **amended 2027-01-02, implementation-cycle re-evaluation (the re-evaluation pass per the implement card's rule 4, dated ground read 2027-01-02):** the oracle's current-stream semantics (cheapglk cgstream.c 1492: `glk_put_char` → `gli_put_char(gli_currentstr)`; NULL current stream → silent no-op, cgstream.c 636–639; `gli_currentstr` NULL until `set_window`, cgstream.c 18/519) require two additional *stream-context* selectors in the dispatched subset — `window_open` 0x0023 and `set_window` 0x002F (gi_dispa.c 195/207) — as headless buffer-context establishment only (the headless shim registers the current-window context and selects it; no UI, no window objects beyond the context the buffer already is). Without them no story output reaches the oracle's stdout and SC-3 is unrealizable; the amendment adds context establishment, never the M2 window/stream surface.
- **R-2 (SHALL):** A micro "banner + quit" story SHALL be authored under `test/games/` (built by the provisioned Inform toolchain), whose run prints a banner then executes `op_quit`. [umbrella R-9; roadmap M1 "Test story" note]
- **R-3 (SHALL):** The port SHALL run the story headless (banner → `op_quit`) and produce a transcript byte-identical to the reference interpreter's transcript for the same story — the M1 exit gate. [umbrella R-9; roadmap M1 exit]

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|----|-----------|-------|------------|
| SC-1 | `glk/GlkShim.gd` exposes the minimal subset structurally: a headless output buffer, `put_char`, `select`, and `exit`, each reachable from `op_glk` dispatch — plus the amended 2027-01-02 stream-context pair (`window_open` 0x0023, `set_window` 0x002F) as headless buffer-context establishment (R-1's amendment; the oracle's current-stream semantics make the pair required for any story output). | structural | Read `glk/GlkShim.gd`; assert the six surfaces exist and are wired into the `op_glk` dispatch. |
| SC-2 | The micro banner+quit story builds with the provisioned Inform toolchain. | structural | Build `test/games/<story>` via the parent's provisioned `inform6`/`inform7` route; assert the `.ulx` is produced. |
| SC-3 | The port's banner → quit transcript is byte-identical to the reference interpreter's transcript (zero divergence). | behavioral | Run the story headless on both `.tools/ref-terp/bin/glulxe` and the port (parent `scripts/godot.sh`); `diff` the two transcripts; assert empty. |
| SC-4 | On the no-input headless run, `select` (reached via `op_glk`) returns quit — the banner → quit path completes without blocking. | behavioral | The composed VM runs the micro story headless (parent `scripts/godot.sh`); the harness asserts `op_glk`'s select dispatch resolves to the quit outcome (the run ends on `op_quit` with no input event pending). |

## 5. Dependencies

| Reference | Relationship | Status |
|-----------|--------------|--------|
| inform7-godot#17 (umbrella) — R-8(a), R-9 | the boundary + gate this unit realizes | satisfied — validated PASS |
| inform7-godot#18 (Seams/foundation) — router, `MachineState`, operand table | the execution substrate | satisfied — validated PASS (round 4) |
| All M1 family sub-specs (this spec set) — Arithmetic…Quit/verify/restart | the families the story exercises end-to-end | pending — all filed (#19–#27); PASS records held per each issue's validation record |
| Parent `scripts/godot.sh`, `scripts/build_reference.sh`, provisioned Inform | the build + run + oracle surface | satisfied — parent rig (M0) |

## 6. Traceability

| Requirement | Success criteria |
|-------------|------------------|
| R-1 | SC-1, SC-4 |
| R-2 | SC-2 |
| R-3 | SC-3 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|--------|------|----------|--------------|
| Umbrella spec (R-8(a), R-9, Integration item) | repo doc | `dev/addons/glulxe_gd/.issues/17/spec.md` | read 2026-12-30 |
| Roadmap M1 exit + "Test story" note | repo doc | `docs/roadmap/README.md` (this repo) | read 2026-12-30 |
| GlkShim scaffold | code | `glk/GlkShim.gd` (this repo) | read 2026-12-30 |

## 8. Cost Frame

- **SC-1** — acting costs reading one file; skipping it accepts a missing headless output surface, so the transcript cannot be captured.
- **SC-2** — acting costs one story build; skipping it leaves the gate with no test target.
- **SC-3** — acting costs two headless runs + one diff; skipping it leaves the M1 exit gate — the whole milestone's completion — asserted rather than demonstrated.
- **SC-4** — acting costs the same headless run as SC-3; skipping it accepts a `select` dispatch that never resolves to quit — the no-input gate would hang or block, passing every static read.

## 9. Edge Cases

| Condition | Expected behavior |
|-----------|-------------------|
| No input on `select` (headless) | Returns quit — the banner → quit path runs to completion without blocking. |
| Transcript capture | The port's output buffer is drained to a transcript file; cheapglk's stdout is the reference transcript source — both diffed. |
| A family diverges from the reference | The transcript diff is non-empty — the gate fails and the divergent family's spec is re-opened. |

## 10. Completion gate

Every success criterion SC-1 through SC-4 passes before this deliverable is complete; partial completion is not permitted. SC-3 (the zero-divergence transcript diff) is the M1 milestone's own acceptance gate — it passes only when every family's work is integrated and correct.

🤖 Co-authored with AI: Build/Plan Agent (deepseek-v4-pro)
