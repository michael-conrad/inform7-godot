# reference/upstream — live reference sources

Vendored verbatim upstream sources this port's RNG work is measured against
(tracked per AGENTS.md's live-reference convention; not compiled by anything —
provenance and refresh only).

## xoshiro128starstar.c

- Upstream: `https://prng.di.unimi.it/xoshiro128starstar.c` (David Blackman &
  Sebastiano Vigna; public domain).
- Fetched: 2026-12-30.
- sha256: `2e3e540e15e1b1edf6144509ba3a71bc4611e3676d52e03d567a0f230a141a67`
- Applicability: the generator core — `next()`, `rotl()`, the `s[4]` state
  layout, and its seeding note ("seeded so that it is not everywhere zero",
  which glulxe's SplitMix32 seeding satisfies) — is the algorithmic source the
  Glulx-spec-pinned port in `vm/GlulxRNG.gd` transcribes. The file's tail
  (jump machinery: `jump()`, `long_jump()`, the arbitrary-jump section and its
  `f2x.c` include) is NOT applicable: glulxe ports no jump functions and the
  port has no jump API (R-7).

## osdepend.c

- Upstream: glulxe master, `https://raw.githubusercontent.com/erkyrath/glulxe/master/osdepend.c`
  (erkyrath/glulxe; MIT).
- Fetched: 2026-12-30.
- sha256: `5c53c9219e987806c3a43626213b18edcaa63f779a229308fbd2603fff5e037b`
- Applicability: the live home of the ported RNG section (`glulx_setrandom` /
  `glulx_random` / detstate functions and the `xo_*` helpers — the verbatim
  source of the port) and, since `https://prng.di.unimi.it/splitmix32.c`
  returned 404 live-verified on the fetch date, the live home of SplitMix32
  itself (constants `0x9E3779B9`, `0x85EBCA6B`, `0xC2B2AE35`). Note the file
  predates the scaffold's dated record: upstream moved (time-seeding now sits
  inline in the `RAND_SET_SEED` macro; a `getrandom()` native variant exists),
  which the §6 golden vectors predate — the vectors' extracted C and this
  snapshot are both preserved here for that reason.

## Refresh procedure

1. Re-fetch both URLs above to a scratch copy.
2. `cmp` each against the vendored file. Identical: update only this README's
   fetch date (add a line, keep history). Divergent: read the upstream diff,
   update the vendored file, record the new sha256 and fetch date, and assess
   whether the port or the `docs/spec/glulx-rng.md` vectors need a review note
   (the vectors are pinned — never regenerated silently).
3. Run `sha256sum` on both and keep the dates/hashes in this file current.
