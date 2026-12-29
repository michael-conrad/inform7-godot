## Spec — Remove the stale 2007 cloak.ni sample from the submodule's test games

**Intent.** The submodule `dev/addons/glulxe_gd` is the interpreter/plugin; the sample game has never belonged there. Developer architecture ruling (2026-12-29): "why are you placing the game file inside the submodule which is only the interpreter?" — the harness's sample game moves to the parent repository's test tree, adopted as a game already known to compile under the current Inform generation per the parent route spec michael-conrad/inform7-godot-dev#10. This record's remaining scope is the removal side only.

**Requirements.**
- R-1 (SHALL NOT / deletion): the submodule's `test/games/cloak_of_darkness/` tree (the March-2007 canonical I7 text, which current Inform cannot compile — 5 translation problems, executed reproduction 2026-12-29) is deleted; plugin source files change in no other way.
- R-2: if any submodule-side text references the sample (roadmap notes, README), the reference is corrected to name the parent-side adopted sample's home, or removed; no new verbatim-2007 provenance claim remains.

**Success criteria.**

| ID | Class | Instrument |
|---|---|---|
| SC-1 | structural | `git diff --stat` at the commit touches only `test/games/cloak_of_darkness/` (plus referenced-text corrections under R-2, if any); the tree no longer exists at HEAD |
| SC-2 | structural | a submodule text sweep (roadmap/docs) has zero references to the 2007 verbatim sample as the test story |

**Dependencies.** Governing parent spec: michael-conrad/inform7-godot-dev#10 (consumes this merge via its R-5 pointer bump; its SC-3 reads this commit's state).

**Cost frame.** One deletion commit; one sweep. Skipping leaves a dead game file pretending to be the harness's test story — the bitrot class the developer rejected.

*History note (recorded 2026-12-29): this record was originally filed as the sample-adoption spec ("adopt a sample game known to compile under current Inform"); the developer's architecture ruling moved the adoption to the parent repository — that requirement routes into inform7-godot-dev#10 in place, and this record re-scopes to the removal the split still needs.*
