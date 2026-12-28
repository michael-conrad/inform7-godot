# Cloak of Darkness — framework test game (M1–M4 example)

**Provenance:** Inform 7 implementation by **Emily Short and Graham Nelson (March 2007)** of
*Cloak of Darkness*, the standard multi-language IF demonstration originally written by
**Roger Firth (17 Sep 1999)** in Inform 6. Source page:
<https://www.mipmip.org/IFrescue/rf/inform/source.html> (Firth's IF Rescue site) — the
repository's `cloak.ni` is that I7 source verbatim. The game is a freely-adaptable
demonstration (per Firth's site); verify license wording at import time (see NOTICE.md).

## Why this game

- Small enough to transcript-diff every turn against the reference interpreter (M2/M4 oracle).
- Exercises the parser, objects/scenery, supporters, darkness mechanics, kinds-of-value state,
  scoring, `Test me` scripted playthrough — the classic feature floor, not text-only trivialities.
- Built-in canonical command script: `Test me with "s / n / w / inventory / hang cloak on hook / e / s / read message"`.

## Expected outcomes

- Scripted script above → victory path (message read while neat, score +1; hook hang +1; max score 2).
- Repeat `look`s/blunders in the dark Bar → trampled message → lose path (`end the game saying "You have lost"`).
- Both endings must replay **transcript-identically** in the GDScript port vs the reference glulxe run
  (see `test/harness/turn_diff.gd`).

## Build note

Compile with the `inform7` CLI (or Docker image, e.g. `alanbchristie/inform-compiler`) into
`test/builds/cloak.ulx` (gitignored). Reference binary: glulxe + cheapglk built from upstream
for the M0 oracle.
