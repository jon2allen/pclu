#!/bin/sh
# Build and run the 64-bit regression tests.
#
#   CLUHOME=/path/to/pclu tests/64bit/run_tests.sh [test_name ...]
#
# Each tests/64bit/test_*.clu is compiled with the built compiler and the
# lowlev/useful/misc libraries, linked with plink and run.  A test passes when
# it prints "RESULT <suite>: N passed, 0 failed" and exits 0.
#
# GC variants (set TEST_VARIANTS to a subset, default all):
#   normal  - default collector settings
#   gcheavy - very frequent collections (GC_FREE_SPACE_DIVISOR=40)
#   nogc    - collector disabled (GC_DONT_GC=1) as a baseline

: "${CLUHOME:?set CLUHOME to the pclu directory}"
HERE=$(cd "$(dirname "$0")" && pwd)
PCLU="$CLUHOME/exe/pclu"
PLINK="$CLUHOME/exe/plink"
LIBS="$CLUHOME/lib/lowlev.lib $CLUHOME/lib/useful.lib $CLUHOME/lib/misc.lib"
WORK=${TMPDIR:-/tmp}/pclu64_tests.$$
VARIANTS=${TEST_VARIANTS:-"normal gcheavy nogc"}
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT

if [ $# -gt 0 ]; then TESTS="$*"; else
    TESTS=$(cd "$HERE" && ls test_*.clu | sed 's/\.clu$//'); fi

fail=0
for t in $TESTS; do
    cp "$HERE/tcheck.clu" "$HERE/$t.clu" "$WORK/"
    ( cd "$WORK" && "$PCLU" -opt -me $LIBS -co tcheck.clu "$t.clu" > "$t.build" 2>&1 \
        && "$PLINK" -opt -o "$t.exe" tcheck.o "$t.o" >> "$t.build" 2>&1 )
    if [ ! -x "$WORK/$t.exe" ]; then
        echo "BUILD FAILED: $t"; sed 's/^/    /' "$WORK/$t.build" | head -20
        fail=$((fail + 1)); continue
    fi
    for v in $VARIANTS; do
        case $v in
            normal)  envs="" ;;
            gcheavy) envs="GC_FREE_SPACE_DIVISOR=40" ;;
            nogc)    envs="GC_DONT_GC=1" ;;
        esac
        out=$(cd "$WORK" && env $envs "./$t.exe" 2>&1); rc=$?
        res=$(echo "$out" | grep '^RESULT')
        if [ $rc -eq 0 ] && echo "$res" | grep -q ' 0 failed$'; then
            echo "ok    $t [$v]  $res"
        else
            echo "FAIL  $t [$v] (exit $rc)"; echo "$out" | head -15 | sed 's/^/    /'
            fail=$((fail + 1))
        fi
    done
done
[ $fail -eq 0 ] && echo "ALL TESTS PASSED" || echo "$fail FAILURE(S)"
exit $fail
