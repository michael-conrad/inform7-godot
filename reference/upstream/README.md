# reference/upstream — live reference sources

Vendored verbatim upstream sources this port's RNG work is measured against
(tracked per AGENTS.md's live-reference convention; not compiled by anything —
provenance and refresh only).

## operand.c / glulxe.h / opcodes.h (#18 — the operand-table ground)

- Upstream: glulxe master — `https://raw.githubusercontent.com/erkyrath/glulxe/master/operand.c`,
  `https://raw.githubusercontent.com/erkyrath/glulxe/master/glulxe.h`,
  `https://raw.githubusercontent.com/erkyrath/glulxe/master/opcodes.h`
  (erkyrath/glulxe; MIT — see NOTICE.md). `operand.c` also #includes the cheapglk
  `glk.h` (`https://github.com/erkyrath/cheapglk`); that header is not vendored —
  the pinned reference build tree carries it.
- Fetched: 2026-12-29 (the M0 reference-build shallow clone, `.tools/ref-terp/src/glulxe/`);
  vendored 2026-12-31, byte-identical (`cmp` clean against the pinned build tree).
- sha256: `operand.c` `73246073d2cb831f5ba354edc8070d806274c3d9e3ff59e18e4cc517ba9f157f`;
  `glulxe.h` `1a55bc051ded9fb14d1fb17970e79a9ad80c4cef8449388e44f4efa21dceeb2a`;
  `opcodes.h` `5bfb74adbfb421365e1724df45d77f2ff5c388ec4d6a0f52860f6ac9b4f9a0a3`.
- Applicability: `lookup_operandlist` (the 150-opcode operand table — count,
  storage, per-operand Load/Store modeform) is the verbatim source of the port in
  `vm/OperandTable.gd` and of the golden constants in
  `test/m1/operand_table_test.gd` (#18 SC-4). The golden rows were derived by a
  one-shot compiled C extraction (a scratch generator enumerating `opcodes.h`'s
  150 opcodes and calling `lookup_operandlist` on the pinned build, run once —
  float/double rows under operand.c's own `FLOAT_SUPPORT`/`DOUBLE_SUPPORT`
  guards; `#GLULX_EXTEND_OPERANDS` unset). The generator is not committed (the
  RNG-vector precedent); the constants and these hashes pin the derivation.
- NOT applicable here: `store_operand`/`store_operand_s`/`store_operand_b`
  (they are operand.c's own store side, ported into `vm/StoreTarget.gd` from the
  same file) and `parse_operands` — the store side ships with #18, the fetch
  side with the router unit; their behavior contracts live in those deliverables.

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
