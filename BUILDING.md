# Building PCLU (Linux, FreeBSD, macOS)

This branch (`march11`) builds a **64-bit (LP64)** PCLU from one source tree on
Linux, FreeBSD and macOS. Word size follows the C compiler's `long`, so a
64-bit build is what you get on any current system. The 32-bit build lives on
the `master` branch.

Tested: Linux aarch64 and macOS arm64 (Apple Silicon). Linux x86-64, FreeBSD
and Intel macOS should work but have not been verified on this branch.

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

See also: `64BIT_PORT.md`, `64BIT_HEADER_AND_GC_FIX.md`, `FREEBSD_FIXES.md`,
`CROSS_PLATFORM_REPORT.md`, `tests/64bit/`.
