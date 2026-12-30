# Plan — #11 scope extension: vendored live RNG reference sources

## 1. Goal

Vendor the two upstream reference sources the spec extension names (SC-X1..SC-X3): verbatim `xoshiro128starstar.c` (canonical xoshiro128**, PD) and `osdepend.c` (glulxe master, MIT) under `reference/upstream/` in the submodule, with a provenance README. Rides branch `feature/11-glulx-rng` (PR #12 scope extension).

## 2. Execution surface

- Repository: submodule `inform7-godot`, branch `feature/11-glulx-rng`; new files only under `reference/upstream/`; AGENTS.md already (commit `3dab909`) records the convention.
- Boundary exclusions: no engine/plugin file change; no docs change beyond the new README; NOTICE.md untouched (sources vendored under their own licenses with provenance beside; the NOTICE attribution rows govern the derivative work and are unchanged); parent repo untouched.
- Live-source authority: both files byte-fetched this session (filing-session `/tmp/opencode/xos` copies): `https://prng.di.unimi.it/xoshiro128starstar.c`, `https://raw.githubusercontent.com/erkyrath/glulxe/master/osdepend.c` (sha256 `5c53c9219e987806c3a43626213b18edcaa63f779a229308fbd2603fff5e037b`). The durable verification route is the live-URL re-fetch (Item 1's instrument), never the temp copies.

## 3. Items — one item per success criterion

- **Item 1 (SC-X1) — vendored verbatim sources.**
  **Deliverable** — `reference/upstream/xoshiro128starstar.c` and `reference/upstream/osdepend.c`, byte-verbatim copies of the session-fetched sources.
  **RED** — `reference/upstream/` does not exist in the tree.
  **GREEN** — copy both files verbatim from the session-fetched sources (filing-session `/tmp/opencode/xos/` copies or a fresh live re-fetch of the same URLs).
  **Tier marks** — no authored test; structural instruments only.
  **Instrument** — re-fetch both sources from their live URLs (`https://prng.di.unimi.it/xoshiro128starstar.c`, `https://raw.githubusercontent.com/erkyrath/glulxe/master/osdepend.c`), then `cmp` each vendored file against the fresh fetch and `sha256sum` over both — expected `2e3e540e15e1b1edf6144509ba3a71bc4611e3676d52e03d567a0f230a141a67` and `5c53c9219e987806c3a43626213b18edcaa63f779a229308fbd2603fff5e037b`. The filing session's `/tmp` copies are a convenience intermediate only — never the instrument's dependency.
  **Guard** — files land only under `reference/upstream/`; nothing else created (the Item-3 scope check closes this).

- **Item 2 (SC-X2) — provenance README.**
  **Deliverable** — `reference/upstream/README.md`: per-file provenance (URL, fetch date 2026-12-30, sha256, license), applicability (xoshiro128** core informs the port's scramble/step; osdepend.c is the live home of the ported RNG section and of SplitMix32 — `prng.di.unimi.it/splitmix32.c` 404s live; the file's tail jump machinery is non-applicable per R-7), refresh procedure (re-fetch each URL, cmp, record new sha256 + date).
  **RED** — the vendored sources carry no provenance surface in the tree.
  **GREEN** — write the README.
  **Tier marks** — no authored test; structural instrument only.
  **Instrument** — read the README; check each stated sha256 against Item 1's `sha256sum` output.
  **Guard** — README records fetched dates/hashes only as stated in spec §10; no engine-behavior claims (nothing is compiled).

- **Item 3 (SC-X3) — no-consumption-path closure.**
  **Deliverable** — none (absence-observation closure): confirmation that no build/scene/script/docs surface consumes the vendored files.
  **RED** — vacuously true before Item 1's copies exist; the check's subject is the post-Item-2 tree. It fails whenever scope bleeds beyond `reference/upstream/`.
  **GREEN** — no change; scope bleed is remediated before the next commit.
  **Tier marks** — no authored test; structural instruments only.
  **Instrument** — grep the tree for the vendored filenames outside `reference/upstream/`; `git diff --stat` against the branch base over the extension shows only the three reference-surface files.
  **Guard** — is itself SC-X3's guard; the main cycle's harness run stands for unchanged engine behavior.

## 4. Dependency order

Item 1 → Item 2 → Item 3. The README's recorded hashes verify against Item 1's `sha256sum` output; Item 3's scope closure requires the previous items' content to exist (its grep/diff subject is the post-Item-2 tree). No cycles.

## 5. Deferrals

- NOTICE.md row treatment for the PD file — deferred to attribution review at release time (route: `release-promoter` composition); vendoring keeps provenance self-contained.
- Submodule-vs-vendored mechanism — resolved: vendored snapshot (sources are single files, no submodule target).

## 6. Traceability

| Item | SC(s) |
|---|---|
| Item 1 | SC-X1 |
| Item 2 | SC-X2 |
| Item 3 | SC-X3 |

## 7. Verification summary

Structural only: cmp/sha256 at Item 1, README read + hash cross-check at Item 2, grep/scope at Item 3; no authored test; the single-run harness from the main cycle covers the unobserved failure mode "engine behavior changed" (it cannot: no consumption path — observed structurally by SC-X3's instrument).

## 8. Status boundary

No status fields; state lives in the pipeline.
