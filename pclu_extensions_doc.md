# PCLU Extensions to Original CLU (1981 Reference)

## Preface & History

**CLU** was designed at MIT starting in 1973 by **Barbara Liskov** and her students, and standardized in Liskov et al., *CLU Reference Manual* (Springer-Verlag, 1981) and *Abstraction and Specification in Program Development* (MIT Press, 1986). Original CLU intentionally omitted low-level systems primitives: it provided no raw pointer or byte-buffer types, no direct OS/POSIX system calls, no sockets or pipes, no object-graph serialization, and only high-level `stream` / `file_name` I/O.

**PCLU** (*Portable CLU*) was developed at MIT LCS/CSAIL (maintained for many years by **Dorothy Curtis**) to port CLU to Unix workstations by translating `.clu` modules into C and linking against a runtime library (`libpclu`) and the Boehm-Demers-Weiser garbage collector. To implement the compiler itself (`cmpclu/*.clu`), the standard libraries (`lib/clu/*.clu`), and Unix systems programs in CLU, PCLU added a large set of **runtime clusters, low-level C-backed primitives, and library modules** that go beyond the 1981 *CLU Reference Manual*.

If you are writing **portable 1981-standard CLU**, stick to built-in types (`int`, `real`, `bool`, `char`, `string`, `array`, `sequence`, `record`, `struct`, `oneof`, `variant`, `proctype`, `itertype`, `any`) and `stream` / `file_name` / `date` / `now`. Everything documented below is a **PCLU extension** (backed by `lib/*.spc`, `lib/clu/*.clu`, `sys/clu/*.clu`, `code/sysasm/`, and `code/libasm/`).

---

## 1. Compiler & Type-System Extensions

- **`_cvt[t1, t2](x: t1) returns (t2)`** - Unsafe type-pun/cast between two representations (used internally by clusters and `gcd_tab`).
- **`rep = any` in `.spc` files** - Allows C-backed clusters (like `_chan`, `_wordvec`, `_bytevec`) to hide their C struct layout from CLU callers.
- **`_gcd(x: cvt, tab: gcd_tab) returns (int)`** - Compiler/runtime protocol hook implemented by clusters that support `gc_dump` / `gc_read`.
- **`_obj`** (`lib/_obj.spc`) - Low-level object-identity / pointer-inspection helpers (`_obj$equal`, `_obj$hash`, etc.).

---

## 2. Low-Level Binary, Terminal, and Network I/O (`_chan`)

Specified in `lib/_chan.spc`, implemented in `code/sysasm/Opt/_chan.c`. Unlike 1981 CLU's `stream` (text/buffered), `_chan` wraps Unix file descriptors, terminals, pipes, and sockets.

### Key Operations & Parameters
- **Opening / Creating:**
  - `open(fn: file_name, mode: string, fmode: int) returns (cvt) signals (not_possible(string))`
    - `mode`: `"read"`, `"write"`, `"append"`, `"random"`, `"modify"`
    - `fmode`: Unix permission bits (e.g., `8#644`)
  - `_open(fn: file_name, flags, fmode: int) returns (cvt) signals (not_possible(string))` - raw `open(2)` flags
  - `pipe() returns (cvt, cvt) signals (not_possible(string))` - returns `(read_chan, write_chan)`
  - `socket(family, socktype, protocol: int) returns (cvt) signals (not_possible(string))`
  - `socketpair(domain, socktype, protocol: int) returns (cvt, cvt) signals (not_possible(string))`
  - `primary_input()`, `primary_output()`, `error_output()`, `nul()`
- **Binary & Byte I/O:**
  - `getc(ch, image: bool) returns (char) signals (end_of_file, not_possible(string))`
  - `geti(ch, image: bool) returns (int) signals (overflow, end_of_file, not_possible(string))`
  - `getb(ch, bv: _bytevec) returns (int) signals (bounds, end_of_file, not_possible(string))`
  - `getbv(ch, bv: _bytevec, strt, n: int) returns (int)`
  - `getw(ch, wv: _wordvec) returns (int)`
  - `getwv(ch, wv: _wordvec, strt, n: int) returns (int)`
  - `putc(ch, c: char, image: bool)`, `puti(ch, i: int, image: bool)`, `puts(ch, s: string, image: bool)`
  - `putb(ch, bv: _bytevec, low, high: int, image: bool)` - writes `high - low + 1` bytes
  - `putw(ch, wv: _wordvec, low, high: int, image: bool)` - writes `high - low + 1` **bytes** from `wv`
- **Seeking & Metadata:**
  - `get_access(ch) returns (int)`, `set_access(ch, pos: int)` (also `ch.access := pos`), `reset(ch)`
  - `get_length(ch) returns (int)`, `set_length(ch, len: int)`
  - `sync(ch)`, `lock(ch, op: int)`, `control(ch, cmd, arg: int)`, `is_tty(ch)`
  - `close(ch)`, `abort(ch)`, `close_all()`
- **Sockets & Multiplexing:**
  - `bind`, `listen`, `accept`, `connect`, `shutdown`, `send`, `sendto`, `recv`, `recvfrom`, `peername`, `sockname`, `getsockopt`, `setsockopt`, `read_wait`, `write_wait`, `wait`

### Example
```clu
write_bin = proc (fn: file_name, data: _bytevec) signals (not_possible(string))
    ch: _chan := _chan$open(fn, "write", 8#644)
        resignal not_possible
    _chan$putb(ch, data, 1, _bytevec$size(data), false)
        resignal not_possible
    _chan$close(ch)
        except when permanent, not_possible(why: string): end
end write_bin
```

---

## 3. Raw Memory, Byte, and Word Buffers

1981 CLU only has `string`, `array`, and `sequence`. PCLU adds fixed-size, 1-indexed low-level buffers:

### `_wordvec` (`lib/_wordvec.spc`, `code/libasm/Opt/_wordvec.c`)
Word-aligned buffer (4 bytes/word on 32-bit, 8 bytes/word on LP64).
- `create(n: int) returns (cvt) signals (toobig)`
- `fetch(wv, idx)` / `store(wv, idx, i)` (word-indexed, 1-based)
- `fetch2` / `store2` / `xstore` (packed half-word / byte+24-bit)
- `bfetch`/`bstore`, `wfetch`/`wstore`, `lfetch`/`lstore` (byte-offset 8/16/32-bit access)
- `get_byte(wv, wrd, bit, len)` / `set_byte(wv, byte, wrd, bit, len)` (bitfield extraction/insertion, MSB = 1)
- `move_lr`, `move_rl`, `move_b2w`, `move_w2b` (note: `len` / `n` count **bytes**)
- `word_size()`, `byte_size()`, `bytes_per_word()`, `size(wv)`, `copy(wv)`

```clu
wv: _wordvec := _wordvec$create(4)
_wordvec$store(wv, 1, 42)
_wordvec$set_byte(wv, 16#ff, 2, 8, 8)
```

### `_bytevec` (`lib/_bytevec.spc`)
Mutable byte/char array (1-indexed, initialized to `'\000'`).
- `create(sz)`, `fetch(v, i)`, `store(v, i, c)`, `size(v)`, `copy(v)`
- `indexc(c, v, first)`, `indexv(v1, v2, first)`, `nc_indexv(v1, v2, first)`, `comp(v1, v2)`
- `move_lr`, `move_rl`, `move_v`, `move_b`, `build(v)`

```clu
bv: _bytevec := _bytevec$create(16)
_bytevec$store(bv, 1, 'A')
```

### `_vec[t]` (`lib/_vec.spc`), `_adv[t]` (`lib/_adv.spc`), `_byteptr` (`lib/_byteptr.spc`), `_byteptr8` (`lib/_byteptr8.spc`), `_tagcell` (`lib/_tagcell.spc`)
- **`_vec[t]`**: Fixed-size, 1-indexed mutable vector of `t` (no dynamic resizing).
- **`_adv[t]`**: Array descriptor / dope-vector primitive underlying `array[t]`.
- **`_byteptr` / `_byteptr8`**: Cursor/pointer into `_bytevec` / `_wordvec` for fast sequential scanning.
- **`_tagcell`**: Mutable tagged cell used to implement `oneof` / `variant` internals.

---

## 4. Object-Graph Persistence (`gcd_tab`, `gc_dump`, `gc_read`, `gc_copy`)

Specified in `lib/gcd_tab.spc` and `lib/clu/gc_{dump,read,copy}.clu`. Serializes arbitrary reachable CLU object graphs (preserving shared references and cycles) to/from disk.

- **`gc_dump[t](x: t, fn: file_name) signals (not_possible(string))`**
- **`gc_read[t](fn: file_name) returns (t) signals (not_possible(string), wrong_type)`**
- **`gc_copy[t](x: t) returns (t)`** - deep-copies an object graph in memory.
- **`gcd_tab`** - low-level table/buffer cluster (`grind`, `grindc`, `grindp`, `mgrind`) used by `pclu` to write `.lib` files.

```clu
save_and_load = proc (t: table[string, int], fn: file_name)
    gc_dump[table[string, int]](t, fn)
    t2: table[string, int] := gc_read[table[string, int]](fn)
end save_and_load
```

---

## 5. Garbage Collector, Signals, & Runtime Control

- **`_gc`** (`lib/_gc.spc`): `count() returns (int)` (collections so far), `gc()` (force collection).
- **`_event`** (`lib/_event.spc`): `defer()` / `undefer()` - defer quit interrupts and array-trimming during critical sections (must be paired).
- **`_signal`** (`lib/_signal.spc`): Low-level Unix signal handler registration.
- **`_gprof`** (`lib/_gprof.spc`): Profiling control (`on`, `off`, `dump`).
- **`etc.spc`**: Miscellaneous system/runtime procs (`_gc_control`, `_get_active_heap`, `_get_max_heap`, `_set_max_heap`, `_get_min_gc`, `_set_min_gc`, `_free_space`, `_cluref_size`, `_exit`, `get_argv`, `get_env`, `unix_cmd`, `connected_dir`, `set_connected_dir`, `sleep`, `pause`, etc.).

```clu
_event$defer()
% critical section
_event$undefer()
n: int := _gc$count()
```

---

## 6. Extended Standard Library (`lib/*.spc`, `lib/clu/*.clu`)

These are written in CLU (or C) and bundled in `lowlev.lib`, `useful.lib`, and `misc.lib`:

| Module | Purpose | Example |
|---|---|---|
| `table[k, v]` | Mutable hash table (`create(sz, hasher, comper)`, `bind`, `mbind`, `lookup`, `mlookup`, `alter`, `remove`, `elements`) | `t := table[string, int]$create(31, hash, string$equal)` |
| `maybe[t]` | Optional value (`make_none`, `make_yes`, `is_none`, `value`) | `m := maybe[int]$make_yes(7)` |
| `mint` | Arbitrary-precision / multi-word integer (`lib/mint.spc`) | `mint$add(a, b)` |
| `bigint` | Arbitrary-precision integer (`lib/clu/bigint.clu`) | `bigint$parse("12345678901234567890")` |
| `random` | 32-bit PRNG (`reset`, `seed`, `next(n)`) | `random$seed(42); r := random$next(100)` |
| `heap[t]` | Binary heap / priority queue (`lib/clu/heap.clu`) | `h := heap[int]$create(...)` |
| `quick_sort` / `quicksort` | Generic sorting over `array` | `quicksort[int](a, int$lt)` |
| `pstream` | Pretty-printing stream (`lib/clu/pstream.clu`) | `ps := pstream$primary_output()` |
| `istream` | Image/binary stream wrapper (`lib/clu/istream.clu`) | `is := istream$open(fn, "read")` |
| `dparse` / `lex_scan` | Line/lexical scanning helpers | `lex_scan$...` |
| `open_read` / `open_write` / `open_append` | Convenience wrappers around `stream$open` | `s := open_read(fn)` |
| `all_file_names` | Directory globbing (`all_file_names(spec)`) | `for fn: file_name in all_file_names("*.clu") do ... end` |
| `os` / `host_address` / `inet_address` | OS & TCP/IP address helpers | `host_address$...` |
| `cos` / `tan` / `isqrt` | Math functions (`real` trig, integer sqrt) | `r := isqrt(144)` |
| `hex` / `octal` | Hex/octal parsing & unparsing | `s := hex$unparse(255)` |
| `run_time` / `time` | Process CPU time & elapsed time | `t := run_time()` |
