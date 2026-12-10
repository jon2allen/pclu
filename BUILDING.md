# Building PCLU (Linux, FreeBSD, macOS)

This branch (`64_bit_branch`) builds a **64-bit (LP64)** PCLU from one source tree on
Linux, FreeBSD and macOS. Word size follows the C compiler's `long`, so a
64-bit build is what you get on any current system. The 32-bit build lives on
the `master` branch.

Branches: `master` is the 32-bit build; `64_bit_branch` (this one) is 64-bit and
the only one that builds on macOS. Build them in separate clones.

## Platforms tested

| OS | CPU | Word size | Branch | Status | Date |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Linux | x86-64 (amd64) | 64-bit | `64_bit_branch` | Tested | 2026-12-10 |
| Linux | arm64 (aarch64) | 64-bit | `64_bit_branch` | Tested (build, 4 test suites, 3 GC modes) | 2026-12-10 |
| FreeBSD 15 | x86-64 (amd64) | 64-bit | `64_bit_branch` | Tested (needs the GC `gcconfig.h` patch, see below) | 2026-12-10 |
| macOS | arm64 (Apple Silicon) | 64-bit | `64_bit_branch` | Tested (build, 4 test suites) | 2026-12-10 |
| macOS | x86-64 (Intel) | 64-bit | `64_bit_branch` | Not tested; expected to work | - |
| FreeBSD | arm64 | 64-bit | `64_bit_branch` | Not tested | - |
| Linux | x86 (i386) | 32-bit | `master` | Tested earlier; not retested | March 2026 |
| FreeBSD | x86 (i386) | 32-bit | `master` | Tested earlier; not retested | March 2026 |
| Linux / FreeBSD | arm (32-bit) | 32-bit | `master` | Not tested | - |
| macOS | any | 32-bit | - | Not supported (Apple dropped 32-bit executables) | - |

"Tested" means a clean build that works. `tests/64bit/run_tests.sh` was run on
Linux arm64 (all three GC modes) and macOS arm64; add a note to the other rows
when the suite has been run there too.
The 32-bit rows come from the notes in `BUILD_REPORT.md` and `FREEBSD_FIXES.md`
on `master`; this branch does not build 32-bit code. Please update the table
(and date) whenever you re-test a platform.

## Requirements
- A C compiler (`gcc`/`cc`/clang), `make`, `ar`, `ranlib` and a POSIX shell.
- Linux/macOS: the system `make` is fine. FreeBSD: use `gmake`.
- macOS: Xcode command line tools (`xcode-select --install`).

## Build
```
export CLUHOME=$PWD        # the directory containing this file
make all                   # = make gc && make clu
```
Then test:
```
TEST_VARIANTS=normal tests/64bit/run_tests.sh      # quick
tests/64bit/run_tests.sh                           # normal, GC-heavy, GC off
```
`exe/pclu`, `exe/plink` and `exe/cludent` are the results. `make install` copies
them (see `INSTALL_DIR` in `Makefile`).

## Self-hosting (recompiling the compiler)
To regenerate `code/cmp/*.c` from `cmpclu/*.clu` using `exe/pclu` and rebuild
the compiler from the newly generated C:
```
make -C cmpclu lib          # build cmpclu/cmp.lib (needed on a fresh tree)
make newcompiler            # cmpclu/*.clu -> code/cmp/*.c
rm -f code/cmp/*.o          # force recompiling the newly generated .c files
make compiler               # build stage-2 exe/pclu
```

## How the platform is handled
- There is **one `Makefile` per directory** for all platforms; the only
  platform-specific flag (GNU `--allow-multiple-definition`, absent on macOS)
  is chosen inside `code/cmp/Makefile`, and `exe/plink` makes the same choice
  with `uname`. There are no `Makefile.linux`/`.freebsd`/`.darwin` files and no
  symlinks to configure. `make configure` is now a no-op kept for compatibility.
- Platform code paths in the C sources are selected by the macros that
  `pclu_sys.h` derives (`LINUX`, `FREEBSD`); macOS is built as `FREEBSD`.
  macOS-only differences use `#ifdef __APPLE__`.
- **Garbage collector:** Boehm GC **8.2.12** (`code/gc` -> `gc-8.2.12`). GC 7.2
  is kept for reference but has no arm64/aarch64 port. `make gc` runs
  `./configure` for the machine you are on (the generated `Makefile` and
  `config.h` are not checked in), builds and tests the GC, and links
  `code/libgc.a` via `switch_gc.sh`.

## One OS per working copy
Objects and libraries are built inside the tree. The first build writes the OS
name to `.built-for`; building the same tree on a different OS stops with a
message. To reuse a tree for another OS run `make clean-platform`, or use a
separate clone per OS (recommended when the tree is on shared storage).

The build now stops at the first failing directory, and `libpclu_opt.a` is
rebuilt every time, so a compile error can no longer produce a stale archive.

## Common problems
- *`libgc` not found / GC will not build*: run `make gc`; do not skip it. On a
  machine with an older checkout run `make clean-platform` first.
- *Undefined symbols such as `__exit`, `__file_exists` at the compiler link
  step*: a runtime source file failed to compile. Run
  `make libpclu 2>&1 | grep error:` to find it.
- Unset `CLUHOME` gives odd path errors; always export it first.

## Which documents are current
Current: this file, `64BIT_PORT.md`, `64BIT_HEADER_AND_GC_FIX.md`, `tests/64bit/`.
Historical (earlier 32-bit / per-platform-Makefile build, kept for reference):
`BUILD_REPORT.md`, `FREEBSD_FIXES.md`, `CROSS_PLATFORM_REPORT.md`,
`mimi_pro_work_march_30_2026.md`, `bounds_fix_march_2026.md` and the other dated notes.

FreeBSD 15 on amd64 (x86-64) is verified on this branch (use `gmake`). It needed one patch to the
bundled collector: `code/gc-8.2.12/include/private/gcconfig.h` now guards its use
of `__FreeBSD__` and `__FreeBSD_kernel__` with `defined(...)`, because FreeBSD 15's
compiler rejects the unguarded `>= 4` comparison. If you replace
`code/gc-8.2.12` with a fresh upstream copy (or `gc-8.2.12.tar.gz`), reapply that
two-line change (see commit f530d3d).

See also: `64BIT_PORT.md`, `64BIT_HEADER_AND_GC_FIX.md`, `FREEBSD_FIXES.md`,
`CROSS_PLATFORM_REPORT.md`, `tests/64bit/`.
