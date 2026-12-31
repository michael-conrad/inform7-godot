# Spec — Evergreen consumer wiki for the inform7-godot plugin (opcode reference + AGENTS.md duty)

## 1. Intent and Executive Summary

**Problem Statement:** A Godot developer who drops the `inform7-godot` addon into a
project has no single, current, consumer-facing reference for what the port actually
implements. The 150 Glulx opcodes exist in-tree as `reference/upstream/opcodes.h`
(names + hex values only — no descriptions, no status), while implementation status is
scattered across the `vm/GlulxeVM.gd` family registry (which opcodes are wired) and
`docs/roadmap/` (milestone prose). A consumer cannot answer "is opcode X implemented
yet, and what does it do?" from any one surface, and no standing mechanism keeps any
such surface current as the port advances.

**Root Cause / Motivation:** Implementation state is expressed as dev-facing milestone
prose and code registrations, with no derived consumer-facing view, and no owner or
trigger for keeping a consumer surface fresh. The vendored `opcodes.h` carries no
descriptions and no status, so even its own surface cannot serve consumers. This
matters now because the port is mid-M1 — many opcodes are landing per-family — and the
gap between "what works" and "what a consumer can discover works" is widening.

**Approach Chosen:** A GitHub project wiki (`inform7-godot.wiki.git`) as an evergreen,
agent-managed, direct-commit, derived view. Its first concrete page is an opcode
reference — all 150 opcodes, each with name, hex, description, and implementation
status — derived from the in-tree source of truth (`reference/upstream/opcodes.h` for
names/hex, the `vm/GlulxeVM.gd` family registry for the implemented/not-implemented
status), plus agent-determined consumer-facing descriptions. The submodule's root
`AGENTS.md` gains the evergreen duty: the agent owns freshness and refreshes derived
wiki pages by direct commit whenever in-tree source changes. No in-tree source-of-truth
file is modified by this work.

**Alternatives Considered & Why Discarded:**
- *In-tree `docs/opcodes.md` (PR-gated).* Discarded: the developer explicitly chose
  "wikis" as the surface, and a second in-tree status table would duplicate the roadmap
  and drift from it under a PR gate the consumer never sees.
- *Wiki generated from code only, no descriptions.* Discarded: the developer's example
  names "descriptions," and `opcodes.h` has none — descriptions are an explicit
  requirement, so a code-only generation fails it.
- *Dev-managed wiki.* Discarded: the developer ruled the wikis agent-managed ("not
  directly managed by devs").
- *Wiki as the source of truth for status.* Discarded: the developer ruled it a
  "derived" view; status must trace to the tree, never fork from it.

**Key Design Decisions:**
- Wiki is a *derived view* of in-tree source of truth, never a second authority (drift
  is the failure mode the derivation eliminates).
- Direct-commit, no branches, no merge workflow (the developer's ruling; the wiki can
  never update atomically with a tree change, so evergreen-ness survives that gap via
  the AGENTS.md duty).
- Agent-managed: the agent owns what goes in and when; devs flag corrections.
- Stable structure for both agent and human readers (stable page names, headings, and a
  fixed opcode-table schema).
- AGENTS.md carries the standing evergreen duty — the mechanism that keeps it "truly
  current," not "current-enough."

**User Intent / Original Prompt (2026-12-31):**
- "we need to have evergreen wikis kept up-to-date for all work done for consumers of
  the two repos. for example, it would be good to have the opcodes listed with their
  descriptions and implementation status added to the inform7-godot submodule."
- "I presume this includes needed changes to each repo's root AGENTS.md files."
- "agent intelligence is needed for what goes into each wiki and when it gets updated.
  the wikis need to be both for agent consumption as well as human reference."
- "the wikis don't use branches and are direct commit only so this needs to be taken
  into consideration, and they are agent managed, not directly managed by devs (as a
  general rule of thumb)"
- "derived with extra add info for consumers as needed. agent determined."
- "agent determined generally, the devs if they see adjustments are needed will
  generally inform the agent"
- "there is no merge workflow" / "wikis do not have merge workflows, you can't file
  branches for wikis"
- "agent determination for the wikis and they must be kept up-to-date. EVERGREEN."

## 2. Not Included

- The parent `inform7-godot-dev` wiki — that is its own spec (sibling:
  `michael-conrad/inform7-godot-dev#19`).
- Any modification of the in-tree source-of-truth files (`reference/upstream/opcodes.h`,
  `docs/roadmap/*`, `vm/GlulxeVM.gd`) — the wiki derives from them; it never rewrites
  them.
- Any runtime/VM code change — this is a documentation deliverable.
- CI or automation that regenerates the wiki — there is no CI in these repos; freshness
  is the agent's standing duty, not a pipeline hook.
- Converting the wiki to a submodule or altering its hosting — it is operated as a
  plain `.wiki.git` checkout per the wiki-operations card.

## 3. Requirements

- **R-1.** The `inform7-godot` GitHub project wiki SHALL exist with a `Home` page and
  navigation (a `_Sidebar` or equivalent), populated as a consumer-facing surface.
- **R-2.** The wiki SHALL contain an opcode reference listing all 150 Glulx opcodes;
  each row SHALL carry a name, hex value, description, and implementation status.
- **R-3.** Opcode names and hex values SHALL derive from `reference/upstream/opcodes.h`
  (the vendored ground truth); the table SHALL NOT hand-author names or hex values.
- **R-4.** Each opcode's implementation status SHALL derive from the in-tree
  `vm/GlulxeVM.gd` family registry alone: an opcode with a `register(0x…)` call SHALL
  read "implemented", and an opcode without one SHALL read "not implemented". Status
  SHALL be current at delivery. The wiki SHALL NOT be an independently-edited second
  source of truth for status.
- **R-5.** Opcode descriptions SHALL be agent-determined consumer-facing prose, each
  carrying a cited basis (Glulx spec / glulxe source / a recorded derivation note);
  descriptions SHALL NOT be invented with no source. Any optional consumer-facing
  annotation beyond name/hex/description/status — such as a milestone disposition — is
  agent-determined and SHALL carry the same cited basis; it is never a verified field
  and never the status column.
- **R-6.** The wiki SHALL be direct-commit with a single branch and no merge workflow;
  the wiki SHALL NOT use branches or pull requests.
- **R-7.** The wiki structure SHALL be stable for both agent and human consumption:
  stable page names, stable headings, and a fixed, documented opcode-table column
  schema.
- **R-8.** The submodule root `AGENTS.md` SHALL encode the evergreen-wiki duty: the
  agent's ownership of wiki freshness, the derivation rule (derived from in-tree
  source + agent-determined consumer additions), the refresh-on-source-change
  obligation, and the direct-commit / agent-managed rule.
- **R-9.** The in-tree source-of-truth files (`reference/upstream/opcodes.h`,
  `docs/roadmap/*`, `vm/GlulxeVM.gd`) SHALL remain unmodified by this deliverable.

## 4. Success criteria

| ID | Criterion | Class | Instrument |
|---|---|---|---|
| SC-1 | The `inform7-godot` GitHub wiki exists and renders a consumer-facing Home page with navigation. | structural | `gh api repos/michael-conrad/inform7-godot --jq .has_wiki` returns `true`; a checkout of `inform7-godot.wiki.git` contains a `Home.*` page and a `_Sidebar.*` navigation file. |
| SC-2 | The opcode reference lists exactly 150 opcodes, each row carrying non-empty name, hex, description, and status; the (name, hex) set equals `reference/upstream/opcodes.h`'s 150 definitions. | structural | Read the wiki's opcode page; count rows = 150; every row has all four fields non-empty; compare the parsed (name, hex) multiset against the parsed `opcodes.h` `#define op_… (0x…)` set — zero differences. |
| SC-3 | Every opcode's status is derived from the registry: the set of opcodes reading "implemented" equals exactly the set of `register(0x…)` values in `vm/GlulxeVM.gd`, and every other opcode reads "not implemented". | structural | Extract the registered hex values from `vm/GlulxeVM.gd` `register(0x…)` lines; compare against the wiki's status column — the "implemented" set equals the registered set, and the remaining 150-minus-registered opcodes read "not implemented", zero mismatches at delivery. |
| SC-4 | Every opcode description carries a cited basis; no description is unsourced. | structural | Read the wiki's opcode page; each description row carries a source citation (Glulx spec / glulxe source / recorded derivation note); zero uncited descriptions. |
| SC-5 | The wiki checkout holds a single branch — direct-commit with no feature branches. | structural | `git -C <wiki-checkout> branch -a` lists only the default branch; no other branches exist. |
| SC-6 | Stable structure is documented and applied: the opcode-table column schema is fixed and stated on the page, page names and headings are stable, and the sidebar links the pages. | structural | Read the wiki's `_Sidebar.*` and the opcode page; the schema is documented (a fixed column order/heading), page names are stable, and navigation resolves. |
| SC-7 | The submodule root `AGENTS.md` contains the evergreen-wiki duty text — agent ownership, derivation rule, refresh-on-source-change, direct-commit/agent-managed rule. | structural | Read `dev/addons/glulxe_gd/AGENTS.md`; the duty section is present and states those four elements. |
| SC-8 | The in-tree source-of-truth files are unchanged by this work: the only tracked change in the submodule is the `AGENTS.md` edit. | structural | `git diff` against the base shows `AGENTS.md` changed and no change to `reference/upstream/opcodes.h`, `docs/roadmap/*`, or `vm/GlulxeVM.gd`. |

## 5. Dependencies

| Reference | Relationship | Status |
|---|---|---|
| `reference/upstream/opcodes.h` | Name/hex ground truth for SC-2 | satisfied (vendored, sha256-pinned) |
| `vm/GlulxeVM.gd` (family registry) | Implemented-opcode set for SC-3 | satisfied |
| `michael-conrad/inform7-godot-dev#19` (sibling spec) | The parent-repo wiki spec; named for the cross-repo evergreen-wiki initiative | filed (open) |

## 6. Traceability

| Requirement | Success criteria |
|---|---|
| R-1 | SC-1 |
| R-2 | SC-2 |
| R-3 | SC-2 |
| R-4 | SC-3 |
| R-5 | SC-4 |
| R-6 | SC-5 |
| R-7 | SC-6 |
| R-8 | SC-7 |
| R-9 | SC-8 |

## 7. Documentation Sources

| Source | Type | Location | Verification |
|---|---|---|---|
| `opcodes.h` (150-opcode name/hex ground truth) | corpus | `reference/upstream/opcodes.h` | Read 2026-12-31 (bounded read); 150 `#define op_… (0x…)` entries |
| family registry (implemented opcodes) | corpus | `vm/GlulxeVM.gd` (`register(0x…)` calls) | Read 2026-12-31 (bounded read); 15 `register()` calls (0x110/0x111 + 0x10–0x1E); the router raises "Illegal or unimplemented opcode" for unregistered opcodes |
| opcodes.h provenance + sha256 | corpus | `reference/upstream/README.md` | Read 2026-12-31 (bounded read) |
| submodule conventions + attribution rule | corpus | `dev/addons/glulxe_gd/AGENTS.md` | Read 2026-12-31 (bounded read) |
| glulxe/Glulx upstream (description basis) | online | erkyrath/glulxe, eblong.com/zarf/glulx/ | Named as the description source; fetched at implementation time, not at write time (recorded as the source the implementer cites) |

## 8. Cost Frame

- SC-1–SC-7: acting costs one bounded read each of the wiki checkout or a named in-tree
  file plus one comparison; skipping any of them ships a wiki that is missing (SC-1),
  incomplete or wrong (SC-2/SC-3), unsourced (SC-4), branched (SC-5), unstructured
  (SC-6), or whose evergreen duty is unencoded (SC-7) — each a consumer-facing defect
  that survives until a dev flags it.
- SC-8: acting is one `git diff`; skipping it risks an unnoticed in-tree edit to the
  source of truth while "only adding documentation."
- These economics anchor reasoning; no numeric threshold is a pass condition.

## 9. Edge Cases

- **Condition:** An opcode is `register(0x…)`-wired in `vm/GlulxeVM.gd`.
  **Expected behavior:** Status reads "implemented".
- **Condition:** An opcode is absent from the `register(0x…)` registry (the router
  raises "Illegal or unimplemented opcode" for it).
  **Expected behavior:** Status reads "not implemented".
- **Condition:** An opcode is registered but its handler is, at some later date, not
  yet ported (a family lands its wiring ahead of its semantics).
  **Expected behavior:** The derivation stays mechanical — status follows the registry
  only; a "wired but not yet complete" distinction, if ever needed, is a spec revision
  (a changed requirement), never a silent status edit.
- **Condition:** In-tree source changes after delivery (a later milestone merges, and
  the registry gains or loses `register(0x…)` calls).
  **Expected behavior:** The wiki does not self-update; the AGENTS.md duty (R-8)
  obligates the agent to refresh the derived page by direct commit. **Resolution:** the
  evergreen mechanism is the encoded duty, re-verifiable at any later time by re-running
  SC-3's comparison.
- **Condition:** A consumer-side agent parses the opcode table.
  **Expected behavior:** The fixed schema (SC-6) survives re-render and reordering.

## 10. Completion gate

Every success criterion (SC-1 through SC-8) passes before this deliverable is complete;
partial implementation is not permitted.
