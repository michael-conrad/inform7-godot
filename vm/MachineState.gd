class_name MachineState
extends RefCounted
## Thin mutable VM state record — the data home of the Glulx machine state
## (glulxe.h's VM state). Composition shape: inform7-godot#17 R-4 / #18 R-1.
## Data record only: no methods, no back-reference to the composition root; the router and
## family handlers mutate it in place. Dependencies are injected from outside
## (the composition root constructs and wires this record).

const GlulxMemory := preload("res://addons/glulxe_gd/vm/GlulxMemory.gd")

## VM-visible machine state (byte addresses, all 32-bit masked) — glulxe.h's
## execution registers. endgamefile is load_story's extstart (Spec 3.1.3 §1.4).
var pc: int = 0
var prevpc: int = 0
var stackptr: int = 0
var frameptr: int = 0
var valstackbase: int = 0
var localsbase: int = 0
var endmem: int = 0
var ramstart: int = 0
var endgamefile: int = 0
var stacksize: int = 0
var stringtable: int = 0
var protectstart: int = 0
var protectend: int = 0
var origendmem: int = 0

## The stack plane bytes (the VM's data/stack segment lives here, addressed by
## stackptr/frameptr/valstackbase/localsbase; resized by the VM setup step).
var stack: PackedByteArray = PackedByteArray()

## The call-stub stack — data records only. The record's field shape is the
## call/frame/stub family sub-spec's contract (inform7-godot#17 dependency
## item 4; the M3 save format serializes them).
var call_stubs: Array = []

## The VM's memory map — big-endian access runs through GlulxMemory's accessors.
var mem: GlulxMemory = null
