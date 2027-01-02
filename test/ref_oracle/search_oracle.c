/* search_oracle.c — the reference oracle for the M1 search family
   (inform7-godot#26). This fixture is instrument tooling, not a test file:
   it drives the *vendored reference implementation* — glulxe search.c
   (linked from the checked-out .tools/ref-terp/src/glulxe tree) — over
   fabricated in-memory struct arrays and prints one line per case:

       CASE `<name>` `<result>`       (an unsigned 32-bit return)
       FATAL `<name>` `<message>`     (the reference fatal, verbatim)

   The GDScript harness (test/m1/search_ops_test.gd) executes this compiled
   binary with OS.execute and asserts the port's returns against the printed
   references — the reference is executed, never re-derived. Arrays are placed
   entirely inside the fixture's own buffer so every scan walk reads in-bounds
   bytes without either side adding a guard (neither side has one).

   Provenance: glulxe search.c, Andrew Plotkin (MIT), vendored under
   .tools/ref-terp/src/glulxe/; the fixture only defines what the macros
   reference — memmap (vm.c:10) and fatal_error_handler (main.c:121) — and
   owns the byte buffer, never touching the vendored sources.
*/

#include "glulxe.h"
#include <stdio.h>
#include <stdlib.h>

/* search.c's serop_* option flags (search.c lines 9-11) — the fixture re-states
   the same bit values; search.c never exports them. */
#define SEROP_NONE         (0x00)
#define SEROP_KEYINDIRECT    (0x01)
#define SEROP_ZEROTERMINATES (0x02)
#define SEROP_RETURNINDEX    (0x04)

/* vm.c's definitions: the fixture owns the buffer the macros read, and the
   endmem bound glulxe.h's verify_address (line 45 defines
   VERIFY_MEMORY_ACCESS (1); vm.c 330-343 checks reads against endmem — the
   fixture sets it to the buffer end, so the verification surface is the
   fixture's own array space). */
unsigned char *memmap = NULL;
glui32 endmem = 0x1000;

static unsigned char buffer[0x1000];

static const char *g_case_name = "";

/* The reference fatal surface: search.c's fatal_error(s) expands to
   fatal_error_handler((s), NULL, FALSE, 0) (glulxe.h line 203). The fixture
   prints the message verbatim and exits — the fatal case runs last, so the
   whole non-fatal case set prints before it. */
void fatal_error_handler(char *str, char *arg, int useval, glsi32 val)
{
  (void)arg; (void)useval; (void)val;
  printf("FATAL %s %s\n", g_case_name, str);
  exit(0);
}

/* vm.c's verify_address (lines 330-343), verbatim: the vendored build enables
   VERIFY_MEMORY_ACCESS (glulxe.h 45), so every search read runs it; the
   fixture's endmem (the buffer end) is its bound and the fixture's fatal
   surface is its verdict. */
void verify_address(glui32 addr, glui32 count)
{
  if (addr >= endmem)
    fatal_error_i("Memory access out of range", addr);
  if (count > 1) {
    addr += (count-1);
    if (addr >= endmem)
      fatal_error_i("Memory access out of range", addr);
  }
}

/* Big-endian word render (the fixture's Write4 analogue, into the buffer). */
static void put4(unsigned addr, unsigned long v)
{
  buffer[addr + 0] = (unsigned char)((v >> 24) & 0xFF);
  buffer[addr + 1] = (unsigned char)((v >> 16) & 0xFF);
  buffer[addr + 2] = (unsigned char)((v >> 8) & 0xFF);
  buffer[addr + 3] = (unsigned char)(v & 0xFF);
}

/* Big-endian byte render for the short key regions and payload bytes. */
static void putbytes(unsigned addr, const unsigned char *bytes, unsigned len)
{
  for (unsigned ix = 0; ix < len; ix++)
    buffer[addr + ix] = bytes[ix];
}

static void case_lin(const char *name, glui32 key, glui32 keysize, glui32 start,
                     glui32 structsize, glui32 numstructs, glui32 keyoffset,
                     glui32 options)
{
  g_case_name = name;
  printf("CASE %s %lu\n", name, (unsigned long)linear_search(
      key, keysize, start, structsize, numstructs, keyoffset, options));
}

static void case_bin(const char *name, glui32 key, glui32 keysize, glui32 start,
                     glui32 structsize, glui32 numstructs, glui32 keyoffset,
                     glui32 options)
{
  g_case_name = name;
  printf("CASE %s %lu\n", name, (unsigned long)binary_search(
      key, keysize, start, structsize, numstructs, keyoffset, options));
}

static void case_link(const char *name, glui32 key, glui32 keysize, glui32 start,
                      glui32 keyoffset, glui32 nextoffset, glui32 options)
{
  g_case_name = name;
  printf("CASE %s %lu\n", name, (unsigned long)linked_search(
      key, keysize, start, keyoffset, nextoffset, options));
}

int main(void)
{
  /* --- The linear array (lin): 5 structs, structsize 8, key 4 at keyoffset
     0. s2 at 0x110 is an all-zero key (the ZeroKeyTerminates struct). The
     keysize-2 and keysize-1 cases read this same array (s1's 2-byte field at
     keyoffset is 0x0001; s0's key byte at offset 3 is 0x01). */
  put4(0x100, 0x00000001);
  put4(0x108, 0x00000100);
  put4(0x110, 0x00000000);
  put4(0x118, 0x0002AA00);
  put4(0x120, 0x7FFFFFFF);

  /* --- The sorted binary array (bin): 6 structs, structsize 8, distinct
     forward-ordered keys: 0x0010 0x0020 0x0040 0x0080 0x0100 0x0200. */
  put4(0x200, 0x00000010);
  put4(0x208, 0x00000020);
  put4(0x210, 0x00000040);
  put4(0x218, 0x00000080);
  put4(0x220, 0x00000100);
  put4(0x228, 0x00000200);

  /* --- The linked list (linlist): key 4 at keyoffset 0, the 4-byte link
     field at nextoffset 4, ending with a zero link. The zero-key node at
     0x500 sits mid-list (for the ZeroKeyTerminates cases). */
  put4(0x300, 0x00000500); put4(0x304, 0x00000400);
  put4(0x400, 0x00000600); put4(0x404, 0x00000500);
  put4(0x500, 0x00000000); put4(0x504, 0x00000600);
  put4(0x600, 0x00000601); put4(0x604, 0x00000000);

  /* --- The unsorted binary array (sc4): 6 structs, structsize 8, keys
     deliberately unordered; the sought key 0x00000030 IS present. */
  put4(0x900, 0x00000100);
  put4(0x908, 0x00000010);
  put4(0x910, 0x00000800);
  put4(0x918, 0x00000030);
  put4(0x920, 0x00000000);
  put4(0x928, 0x00000020);

  /* --- The indirect-key byte regions (the KeyIndirect cases read the key
     from memory at these addresses). */
  static const unsigned char k_2aa00[4] = { 0x00, 0x02, 0xAA, 0x00 };
  static const unsigned char k_absent[4] = { 0x11, 0x22, 0x33, 0x44 };
  static const unsigned char k_bin40[4] = { 0x00, 0x00, 0x00, 0x40 };
  static const unsigned char k_keys5_match[5] = { 0xDE, 0xAD, 0xBE, 0xEF, 0x00 };
  static const unsigned char k_keys5_miss[5] = { 0xDE, 0xAD, 0x00, 0x00, 0x00 };
  static const unsigned char k_keys2[2] = { 0x00, 0x02 };
  putbytes(0xA00, k_2aa00, 4);
  putbytes(0xA40, k_absent, 4);
  putbytes(0x940, k_bin40, 4);
  putbytes(0xB00, k_keys5_match, 5);
  putbytes(0xB10, k_keys5_miss, 5);
  putbytes(0x980, k_keys2, 2);

  /* --- The keysize-5 struct region (ind): 2 structs, structsize 16, key 5
     at keyoffset 4. Only keysize>4 keys reach the Mem1(key+ix) compare arm,
     and only KeyIndirect keys may be 5 bytes (a direct key raises the
     reference fatal). */
  putbytes(0xC04, k_keys5_match, 5);  // struct at 0xC00: matches
  putbytes(0xC14, k_keys5_match, 5);  // struct at 0xC10: matches
  /* (s0 and s1 carry the same 5-byte payload; the byte at 0xC10 + 4 + 0..4
     distinguishes nothing — the sought 5-byte key matches the FIRST struct
     walked. For a match/miss split the miss case uses the differing key.) */

  memmap = buffer;

  /* === linear_search (direct keys) === */
  case_lin("lin_direct_match_noidx",  0x0002AA00, 4, 0x100, 8, 5, 0, SEROP_NONE);
  case_lin("lin_direct_miss_noidx",   0x00A00000, 4, 0x100, 8, 5, 0, SEROP_NONE);
  case_lin("lin_direct_match_idx",    0x00000100, 4, 0x100, 8, 5, 0, SEROP_RETURNINDEX);
  case_lin("lin_direct_miss_idx",     0x00A00000, 4, 0x100, 8, 5, 0, SEROP_RETURNINDEX);
  case_lin("lin_zkt_terminates",      0x00A00000, 4, 0x100, 8, 5, 0, SEROP_ZEROTERMINATES);
  case_lin("lin_zkt_precedence",      0x00000000, 4, 0x100, 8, 5, 0, SEROP_ZEROTERMINATES);
  case_lin("lin_zkt_unbounded",       0x00A00000, 4, 0x100, 8, 0xFFFFFFFFUL, 0, SEROP_ZEROTERMINATES);
  case_lin("lin_keys2_match",         0x00000002, 2, 0x100, 8, 5, 0, SEROP_NONE);
  case_lin("lin_keys1_match",         0x00000001, 1, 0x100, 8, 5, 3, SEROP_NONE);

  /* === binary_search (direct keys, the sorted array) === */
  case_bin("bin_match_noidx",         0x00000040, 4, 0x200, 8, 6, 0, SEROP_NONE);
  case_bin("bin_match_idx",           0x00000100, 4, 0x200, 8, 6, 0, SEROP_RETURNINDEX);
  case_bin("bin_miss_noidx",          0x00000050, 4, 0x200, 8, 6, 0, SEROP_NONE);
  case_bin("bin_miss_idx",            0x00000050, 4, 0x200, 8, 6, 0, SEROP_RETURNINDEX);
  case_bin("bin_keys2_match",         0x00000000, 2, 0x200, 8, 6, 0, SEROP_NONE);

  /* === linked_search (direct keys) === */
  case_link("link_match_noidx",       0x00000601, 4, 0x300, 0, 4, SEROP_NONE);
  case_link("link_miss_noidx",        0x00000700, 4, 0x300, 0, 4, SEROP_NONE);
  case_link("link_zkt_terminates",    0x00000700, 4, 0x300, 0, 4, SEROP_ZEROTERMINATES);
  case_link("link_zkt_precedence",    0x00000000, 4, 0x300, 0, 4, SEROP_ZEROTERMINATES);
  case_link("link_idx_inert",         0x00000601, 4, 0x300, 0, 4, SEROP_RETURNINDEX);

  /* === the SC-4 absence drive: binary_search on the unsorted array — the
     plain algorithm, no guard, whatever the reference's walk returns === */
  case_bin("bin_unsorted_plain",      0x00000030, 4, 0x900, 8, 6, 0, SEROP_NONE);

  /* === KeyIndirect (the key read from memory) === */
  case_lin("lin_ind_match",           0xA00, 4, 0x100, 8, 5, 0, SEROP_KEYINDIRECT);
  case_lin("lin_ind_miss",            0xA40, 4, 0x100, 8, 5, 0, SEROP_KEYINDIRECT);
  case_lin("lin_ind_idx",             0xA00, 4, 0x100, 8, 5, 0,
           SEROP_KEYINDIRECT | SEROP_RETURNINDEX);
  case_lin("lin_ind_keys2_match",     0x980, 2, 0x100, 8, 5, 0, SEROP_KEYINDIRECT);
  case_bin("bin_ind_match",           0x940, 4, 0x200, 8, 6, 0, SEROP_KEYINDIRECT);
  case_lin("lin_ind_keys5_match",     0xB00, 5, 0xC00, 16, 2, 4, SEROP_KEYINDIRECT);
  case_lin("lin_ind_keys5_miss",      0xB10, 5, 0xC00, 16, 2, 4, SEROP_KEYINDIRECT);

  /* === The reference fatal (LAST case — the handler exits) === */
  case_lin("fatal_direct_keys3",      0x000002AA, 3, 0x100, 8, 5, 0, SEROP_NONE);

  return 0;
}
