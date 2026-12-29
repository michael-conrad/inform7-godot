class_name BlorbReader
extends RefCounted
## Minimal IFF/Blorb reader: parses a .gblorb (FORM IFRS) container and hands out
## the story file chunk and indexed media resources (PNG/JPEG images; MOD/OGG/AIFF/WAV sounds).
## Feeds GlkShim image/sound selectors and GlulxeVM's game-file load.
##
## Blorb layout (Glk IFF spec): RIFF-style FORM chunks.
##   FORM <len> IFRS
##     RIdx <len>  -- resource index: { usage:4, index:4, startpos:4, len:4 } *
##                      usage = 'Exec' | 'Pict' | 'Snd  '
##     subsequent chunks at startpos; image chunk types: PNGd, JPEG; sounds: FORM/SOUN variants (MOD/OGGD/AIFF/WAVE)
##
## Roadmap: M4 implements image chunks, M5 sound chunks. Chunk bounds must be validated
## against real blorb builds produced by cBlorb during M2's story-compile step.

var story_chunk: PackedByteArray = PackedByteArray()
var _index: Array[Dictionary] = []  # { usage: String, index: int, start: int, len: int }
var _data: PackedByteArray = PackedByteArray()

func open(path_or_bytes: Variant) -> bool:
	# TODO M4: parse FORM/IFRS, build _index, extract Exec chunk into story_chunk.
	push_error("BlorbReader.open(): implement in M4")
	return false

func image_resource(index: int) -> PackedByteArray:
	# TODO M4: return raw PNG/JPEG bytes for Pict[index]; caller converts via Image.load_png_from_buffer().
	return PackedByteArray()

func sound_resource(index: int) -> PackedByteArray:
	# TODO M5: return raw sound bytes (format from chunk type) for Snd[index].
	return PackedByteArray()
