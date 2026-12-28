class_name GlulxMemory
extends RefCounted
## Big-endian memory access over the VM byte array (see glulxe.h Read4/Write4).
## Port of the Mem1..MemW4 macros in glulxe.h/glulxe.c.

var mem: PackedByteArray = PackedByteArray()

func read1(addr: int) -> int:
	return mem[addr]

func read2(addr: int) -> int:
	return (mem[addr] << 8) | mem[addr + 1]

func read4(addr: int) -> int:
	return (mem[addr] << 24) | (mem[addr + 1] << 16) | (mem[addr + 2] << 8) | mem[addr + 3]

func write1(addr: int, val: int) -> void:
	mem[addr] = val & 0xFF

func write2(addr: int, val: int) -> void:
	mem[addr] = (val >> 8) & 0xFF
	mem[addr + 1] = val & 0xFF

func write4(addr: int, val: int) -> void:
	mem[addr] = (val >> 24) & 0xFF
	mem[addr + 1] = (val >> 16) & 0xFF
	mem[addr + 2] = (val >> 8) & 0xFF
	mem[addr + 3] = val & 0xFF

## Glulx is 32-bit: every VM arithmetic result passes through here in the port
## (glulxe.c relies on C's glui32 truncation; GDScript ints are 64-bit).
func mask32(val: int) -> int:
	return val & 0xFFFFFFFF
