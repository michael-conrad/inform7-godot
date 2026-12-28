class_name TurnDiff
extends SceneTree
## Reference-vs-port transcript differ (roadmap acceptance harness for M1–M6).
## Run from the PARENT project (this addon is a submodule):
##   godot --headless --script res://addons/glulxe_gd/test/harness/turn_diff.gd
##
## Design:
##  1. feed the SAME command script to both runners:
##     (a) reference: invoke compiled glulxe+cheapglk binary as subprocess (path from parent env/settings),
##     (b) port: drive GlulxeVM headlessly with scripted GlkShim events (no UI),
##  2. capture per-turn text (and M4+ resource-draw receipts),
##  3. diff; first divergence reports PC, opcode, and transcript window bisect hint.
##
## Binary/story paths come from the parent project (or --headless env vars); nothing
## machine-specific is committed here.

func _initialize() -> void:
	push_error("TurnDiff: implement per roadmap M1; see docs/spec/glulxe-port-notes.md and upstream README autosave/RemGlk notes")
	quit(2)
