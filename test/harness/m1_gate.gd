# M1 integration gate — inform7-godot#28 (the banner->op_quit transcript
# diff against the reference interpreter: spec SC-3 + SC-4, the umbrella R-9
# M1 exit gate; the roadmap README M1 Exit line).
# Tier: pr-validation — per-spec tag: pr-validation-ig28 (code-specific change
# test for this unit; runs at PR-check time only, via the parent rig:
#   scripts/godot.sh --headless --script \
#     res://addons/glulxe_gd/test/harness/m1_gate.gd -- \
#     <story-path> <reference-binary>     # the defaults below when omitted
#   Relative paths resolve against the parent repo root (res:// is the dev
#   project dir the rig mounts; the parent root is res:// + "..").
# The two runs:
#   (a) the oracle: /bin/sh -c "timeout 15 <ref> -q <story> < /dev/null >
#       <transcript-artifact>" — the stated kill bound rides in the command
#       (cheapglk's no-input select never returns, cgmisc.c 93-96); -q keeps
#       the compare set story-bytes-only (main.c 257: the Welcome header is
#       the oracle's own surface, not story output); the kill exit (124) is
#       recorded as the bounded-capture disposition, never a pass condition.
#   (b) the port: load_story + vm_restart + _execute_loop on the composed
#       VM (the story-run entry's stack plane rides load_story, setup_vm
#       parity — the #27-plan deferral's assignment); the drained buffer is
#       the port transcript artifact. The run must conclude on op_quit —
#       stopped, no fatal surface (SC-4: the select wait resolved, no input
#       event pending; the completion fact is the observing instrument for
#       the blocking mode, whose empty-diff blind spot against the oracle's
#       equal partial transcript the #28 plan §7 records).
# Reference ground: .tools/ref-terp (the built oracle, never edited), the
# reference sources cheapglk/main.c 257/280-284, cgmisc.c 80-99, the story
# test/games/m1_banner_quit/ — never edited to make an assertion pass.

extends SceneTree

const DEFAULT_STORY := "dev/builds/m1_banner_quit.ulx"
const DEFAULT_REF := ".tools/ref-terp/bin/glulxe"
const ORACLE_TRANSCRIPT := "dev/builds/m1_banner_quit.oracle.transcript"
const PORT_TRANSCRIPT := "dev/builds/m1_banner_quit.port.transcript"


func _root(path: String) -> String:
	## Resolve a relative path against the parent repo root (res:// is the
	## rig's dev project dir; the parent root is its parent directory).
	if path.begins_with("/"):
		return path
	var parent_root: String = ProjectSettings.globalize_path("res://").path_join("..")
	return parent_root.path_join(path)


func _fail(msg: String) -> void:
	printerr("m1_gate FAIL: %s" % msg)
	quit(1)


func _initialize() -> void:
	var uargs: PackedStringArray = OS.get_cmdline_user_args()
	var story := _root(uargs[0] if uargs.size() > 0 else DEFAULT_STORY)
	var refbin := _root(uargs[1] if uargs.size() > 1 else DEFAULT_REF)
	var oracle_out := _root(ORACLE_TRANSCRIPT)
	var port_out := _root(PORT_TRANSCRIPT)

	# --- The oracle run (bounded capture, stdin closed, story bytes only).
	var rcode: int = OS.execute("/bin/sh", ["-c",
			"timeout 15 '%s' -q '%s' < /dev/null > '%s'" % [refbin, story, oracle_out]],
			[], false, true)
	if rcode < 0:
		_fail("the oracle run could not start (rc=%d)" % rcode)
		return
	if rcode != 124 and rcode != 0:
		_fail("the oracle run exited %d (expected 124 at the wait-forever disposition or a clean story exit)" % rcode)
		return
	var orac_bytes := _read_file(oracle_out)
	if orac_bytes.is_empty():
		_fail("the oracle transcript capture is empty (read: %s)" % oracle_out)
		return

	# --- The port run (the composed VM; the story-run entry path).
	var story_bytes := _read_file(story)
	if story_bytes.is_empty():
		_fail("story file unreadable/absent: %s" % story)
		return
	var vm = load("res://addons/glulxe_gd/vm/GlulxeVM.gd").new()
	var fatals: Array = []
	vm.fatal.connect(func(msg: String) -> void: fatals.append(msg))
	if not vm.load_story(story_bytes):
		_fail("load_story rejected the story (SC-3's port run cannot start)")
		return
	vm.vm_restart()
	vm._execute_loop()

	# --- SC-4: the run ended on op_quit (the composition's done state), no
	# input event pending, select resolved — not blocked, no fatal.
	if not fatals.is_empty():
		_fail("the port run surfaced a fatal: %s" % str(fatals))
		return
	if not vm.stopped:
		_fail("the port run never concluded (select blocked? SC-4's completion fact absent)")
		return
	var port_bytes: PackedByteArray = vm.glk.drain()
	_write_file(port_out, port_bytes)

	# --- SC-3: the transcripts byte-identical.
	if port_bytes.size() != orac_bytes.size():
		_fail("transcript length divergence: port %d vs oracle %d\nport=%s\noracle=%s"
				% [port_bytes.size(), orac_bytes.size(), port_bytes, orac_bytes])
		return
	for i in range(port_bytes.size()):
		if port_bytes[i] != orac_bytes[i]:
			_fail("transcript byte divergence at %d: port %02x vs oracle %02x" % [i, port_bytes[i], orac_bytes[i]])
			return

	print("m1_gate OK: %d transcript bytes byte-identical; the port run concluded on op_quit (stopped, no fatal, no input pending); oracle disposition: bounded kill at the wait-forever select (rc=%d)" % [port_bytes.size(), rcode])
	quit(0)


func _read_file(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


func _write_file(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
