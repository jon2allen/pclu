# 64-bit PCLU: library header, I/O and GC fixes

Branch: `64_bit_branch` (formerly `march11`; GC 8.2.12).  Verified on Linux aarch64 and macOS arm64 (LP64).

Result: `make clu` (see `BUILDING.md`) builds the compiler, `lowlev.lib`, `useful.lib`, `misc.lib`
and `cludent` from a clean tree with no errors; output is deterministic across
runs; `hello.clu` compiles, links and runs; `cludent` indents; the 64-bit
compiler regenerates 49-51 of its own C files byte-for-byte from `cmpclu/*.clu`
(differences are type-instance names only, plus `xlib.c` extern order).

## Root causes and fixes

### 1. Library (`.lib`) header / merge ("bad file format")
The 32-bit format is: word 1 = `DWC1`, word 2 = patched `next` value, then the
stream written by `mgrind`, which begins with the root reference `GCD_REF, 0`.
`gc_read` reads two words for the header, then expects `GCD_REF, 0`.

* `gcd_tab.clu`/`gcd_tab.c` `store_id`: had been changed to pre-write
  `GCD_REF, 0` and start at `pos := 5`, so the root reference was written twice.
  Restored to `pos := 3`.
* `grind` / `grindc`: the header patch wrote `GCD_REF` and four words instead of
  the single `next` word. Now `buf[1] := next`, write one word (`CLUREFSZ` bytes)
  at offset `CLUREFSZ`.
* `gc_read.c`: a hand-added third header read (`LINE(38)`) that is not in
  `gc_read.clu` was removed.

### 2. `_chan.c` byte/word counts
`putw`/`putb` take a **byte** count (callers pass `bpagesz`, `CLUREFSZ*(pos-1)`,
`8*wb.idx`, ...). They had been changed to multiply by `sizeof(CLUREF)`, writing
8x too much (heap garbage in every library: `lowlev.lib` was 951 KB, now 119 KB).
`puti`/`geti` had been changed to 8 and `sizeof(int)` bytes and the `& 0xff` mask
removed. Restored to the original byte semantics (`_chan.c` is the original).

### 3. Hash functions (random `failure: bounds`)
`hash_obj.c` stored a 64-bit address in an `int`, which can be negative.
Taken from `mar31`: unsigned 64-bit arithmetic in `hash_obj.c`/`hash_int.c`.
Before: `misc.lib` failed about 1 in 3 builds (ASLR dependent). After: 10/10.

### 4. Garbage collector (random parse errors, `bounds`, wrong types)
The old patched `gc-7.2` provided `clu_alloc`/`clu_alloc_atomic`, and both
ended in `bzero`. The replacements in `util.c` used `GC_MALLOC_ATOMIC`, which does
**not** clear memory. Strings and bytevecs therefore contained stale heap
bytes (e.g. no trailing NUL after `string$append`). With the GC disabled memory
is always fresh from the OS (zero), which hid the bug; once collections began,
recycled blocks gave nondeterministic garbage. `clu_alloc_atomic` now `memset`s.

### 5. Other
* `cmpclu/gopt1.clu`: the compiler emitted `(i<<2) > size` bounds checks for
  `_wordvec`; only the generated `gopt1.c` had been patched to `<<3`. Source fixed.
* `cludent/_calc_hpos.c` was missing from this branch (tracked elsewhere); restored.
* `code/cmp/du.c`, `xlib.c`: restored to the originals. The 64-bit compiler
  regenerates the original `du.c` exactly, so the debug edits were unnecessary.
* Diagnostics in `gc_read.c` go through `PCLU_DBG(...)`, silent unless built
  with `-DPCLU_DEBUG`.

## Random, _wordvec and tests
- `random.c`: state is now explicit `uint32_t`; the algorithm keeps the original
  32-bit semantics (arithmetic shift, 31-bit result mask applied on 32-bit
  values), so sequences match the 32-bit implementation.
- `_wordvec.c`: `create` uses `long` size math (no int truncation, bounded by
  MAX_STR/8); `xstore` replaces the whole 64-bit word (no stale upper half);
  the byte-move operations use `long` math and keep the original clamping
  semantics. Note: `_wordvec$move_*` count **bytes**, despite spec comments.
- Reals remain 32-bit floats by design (`CLUREF.real` is `float`), so literals
  beyond ~3.4e38 become `inf`; this is not a 64-bit issue.
- `tests/64bit/run_tests.sh` builds and runs `test_random`, `test_wordvec_bytes`
  (get/set_byte exhaustive over every bit/len), `test_gc_stress` and
  `test_complex_objects` (gc_dump/gc_read round trips) under three variants:
  normal, GC-heavy (`GC_FREE_SPACE_DIVISOR=40`) and GC off (`GC_DONT_GC=1`).
  `TEST_VARIANTS` selects variants. All pass on aarch64 Linux.

## Still open (see 64BIT_PORT.md, BUILDING.md)
x86-64 verification on Linux and Intel macOS. macOS arm64 builds and passes the
64-bit tests, and FreeBSD 15 amd64 has been tested; see BUILDING.md.
