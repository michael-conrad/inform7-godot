# Plan — #11 scope extension: vendored live RNG reference sources

## 1. Goal

Vendor the two upstream reference sources the spec extension names (SC-X1..SC-X3): verbatim `xoshiro128starstar.c` (canonical xoshiro128**, PD) and `osdepend.c` (glulxe master, MIT) under `reference/upstream/` in the submodule, with a provenance README. Rides branch `feature/11-glulx-rng` (PR #12 scope extension).

## 2. Execution surface

- Repository: submodule `inform7-godot`, branch `feature/11-glulx-rng`; new files only under `reference/upstream/`; AGENTS.md already (commit `3dab909`) records the convention.
- Boundary exclusions: no engine/plugin file change; no docs change beyond the new README; NOTICE.md untouched (sources vendored under their own licenses with provenance beside; the NOTICE attribution rows govern the derivative work and are unchanged); parent repo untouched.
- Live-source authority: both files byte-fetched this session (`/tmp` copies): `https://prng.di.unimi.it/xoshiro128starstar.c`, `https://raw.githubusercontent.com/erkyrath/glulxe/master/osdepend.c` (sha256 `5c53c9219e987806c3a43626213b18edcaa63f779a229308fbd2603fff5e037b`).

## 3. Items

- **Item 1 (SC-X1, SC-X2, SC-X3).**
  **Deliverable** — `reference/upstream/xoshiro128starstar.c`, `reference/upstream/osdepend.c` (verbatim copies of the session-fetched sources), and `reference/upstream/README.md` (per-file provenance: URL, fetch date 2026-12-30, sha256, license; applicability incl. jump-section non-applicability and SplitMix32's live home in osdepend.c; refresh procedure: re-fetch URL, sha256 diff, record new hash and date).
  **RED** — `reference/upstream/` does not exist in the tree.
  **GREEN** — copy the fetched files verbatim from `/tmp/opencode/xos/`, write the README, record both hashes.
  **Tier marks** — no authored test; structural instruments only.
  **Instrument** — `diff`/`cmp` each vendored file against a fresh re-fetch; `sha256sum` matches README; grep for vendored filenames outside the directory; `git diff --stat` scope check.
  **Guard** — the harness run of this session guards no engine behavior change (files unread at runtime).

## 4. Dependency order

Single item; no ordering constraint beyond branch existence (holds).

## 5. Deferrals

- NOTICE.md row treatment for the PD file — deferred to attribution review at release time (route: `release-promoter` composition); vendoring keeps provenance self-contained.
- Submodule-vs-vendored mechanism — resolved: vendored snapshot (sources are single files, no submodule target).

## 6. Traceability

| Item | SC(s) |
|---|---|
| Item 1 | SC-X1, SC-X2, SC-X3 |

## 7. Verification summary

Structural only (cmp/sha256/grep/scope) at Item 1; no authored test; the single-run harness from the main cycle covers the unobserved failure mode "engine behavior changed" (it cannot: no consumption path — observed structurally by SC-X3's instrument).

## 8. Status boundary

No status fields; state lives in the pipeline.
