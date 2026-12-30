# test/games/glulxercise — known-good unit-test suite

Vendored verbatim upstream test data for roadmap M0's known-good baseline
(item 4; spec issue #15 of this repo, scaffold `docs/spec/glulxercise.md`).
Not compiled in-repo and never shipped: the suite is built in the consuming
parent's toolchain (`.tools/inform/bin/inform6 -G`, Inform 6.41) and executed
on the reference interpreter (`.tools/ref-terp/bin/glulxe`) to record the
`"All tests passed."` baseline the later milestones' transcript/resource gates
diff against. The compiled `.ulx` and baseline transcripts are gitignored
build output (land under the parent's `dev/builds/`).

- Upstream: `https://eblong.com/zarf/glulx/glulxercise.inf`
  (Andrew Plotkin, erkyrath@eblong.com).
- License: public domain (stated in the source's own header).
- Fetched: 2026-12-30.
- sha256: `8443f77352405c09c85c182b77924b15e0016e23c9dc018bcd2b0ffd98eeeac9`
  (live-fetch verified byte-identical on the fetch date).
- Applicability: THE Glulx-spec-cited unit suite — a Glulx-format Inform 6
  story (library-free I6; `-G` build) whose per-opcode test classes
  (`arith`, `detrandom`, `all`, …) are the definitive oracle where the Glulx
  spec is unclear on opcode math and RNG behavior, for interpreter ports and
  their acceptance gates. Upstream's own compile note: `inform -G
  glulxercise.inf`; no other options (floating-point opcode constants
  commented at need — the provisioned Inform 6.41 carries them).

## Refresh procedure

The recorded hash is provenance, not a lock (`docs/spec/glulxercise.md` §1).

1. Re-fetch the upstream URL to a scratch copy.
2. `cmp` against the vendored file; `sha256sum` it. Identical: update only
   this README's fetch date (add a line, keep history). Divergent: read the
   upstream diff, update the vendored file, record the new sha256 and fetch
   date here, and assess whether the recorded baseline transcripts and
   downstream gate expectations (M1+ diffs, `detrandom` vectors) need a
   review note — never silently ship divergent bytes.

🤖 Co-authored with AI: Build/Plan Agent (glm-5.3-flash)
