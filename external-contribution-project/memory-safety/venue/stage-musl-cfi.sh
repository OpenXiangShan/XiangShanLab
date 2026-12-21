#!/usr/bin/env bash
set -euo pipefail
# stage-musl-cfi.sh DEST            build if absent (cache hit on a matching
#                                   pinset + full layout)
# stage-musl-cfi.sh --verify DEST   assert pinset + layout + object marks;
#                                   NEVER builds
#
# Stages the musl-backed CFI classes' musl-CFI toolchain (the zicfilp LP class
# and the both musl both-edges class share one staging) into DEST, the bench
# class-knobs' output contract (benchmark/Makefile's enable_riscv64_cfi=zicfilp
# and =both blocks; only the =both corpus TUs compile the both MOP set - the
# staging itself is built -fcf-protection=branch):
#   sysroot/usr/include/features.h, sysroot/usr/lib/libc.a    (musl, -static)
#   cxx/include/ (a C++ stdlib, e.g. iostream)
#   cxx/include-target/bits/c++config.h   (with _GLIBCXX11_USE_C99_STDLIB on)
#   cxx/lib/libstdc++.a
#   libgcc/lib64/lp64d/{crtbegin.o,crtbeginS.o,crtbeginT.o,crtend.o,crtendS.o}
#                                              (the crtstuff.c set, class-marked)
#   libgcc/lib64/lp64d/{libgcc.a,libgcc_eh.a}   (class-marked; the -B
#                                                multilib-relative search hits
#                                                the musl archives first)
#
# Ported from cpu-sec-test-env scripts/riscv64/stage_musl_cfi.sh (2026-12-10
# state) with two venue adaptations: the target directory is an ARGUMENT (the
# env-owned staging root does not exist here) and the pins come from
# venue/pins.sh (musl triple, GCC_TOOLCHAIN_SRC, RISCV64_GNU_PREFIX).  The
# recipe itself - fetch -> musl -> binutils shim -> gcc (C-only, no-multilib)
# -> libgcc (subdir make, NM=/SHLIB_LINK= overrides) -> crtstuff [5b] ->
# libstdc++ (generic locale, -nostdinc++, DESTDIR-normalized) - and the layout
# / mark assertions are the env recipe, kept isomorphic.
#
# The musl tarball is seeded from MUSL_TARBALL (an explicit path) or
# $CPU_SEC_BENCH_SEED_DIR/musl-$MUSL_VERSION.tar.gz; the sha256 pin is verified
# before use.  An explicit MUSL_TARBALL that fails its sha256 is a HARD failure
# (never a silent network fallback); only the no-seed case downloads.
#
# Locking: build and rebuild hold $DEST.lock (flock) for their whole duration,
# so two consumers of the shared staging serialize; --verify takes the lock
# non-blocking and REFUSES when a build holds it (a verify against a moving
# staging is meaningless).
#
# The class flags are -march=rv64gc_zicfilp -fcf-protection=branch.

VENUE=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=pins.sh
. "$VENUE/pins.sh"

# The caller (the runner) exports its cross toolchain for the corpus build;
# those variables would hijack this staging's HOST-side configure probes
# (measured: the top-level GCC configure then tests a riscv64 binary as its
# host compiler and dies "cannot run C compiled programs").  The staging names
# every compiler it uses explicitly, so the inherited overrides are dropped.
unset CC CXX CPP ASM LD OBJDUMP CROSS_COMPILE READELF CFLAGS CXXFLAGS LDFLAGS \
      MAKEFLAGS MFLAGS ARCH

die() { echo "venue/stage-musl-cfi: $*" >&2; exit 1; }
usage() { echo "usage: $0 DEST | $0 --verify DEST" >&2; exit 2; }

MODE=build
case "${1:-}" in
  --verify) [ $# -eq 2 ] || usage; MODE=verify; DEST=$2 ;;
  "")       usage ;;
  -*)       usage ;;
  *)        [ $# -eq 1 ] || usage; DEST=$1 ;;
esac
DEST=$(realpath -m -- "$DEST")
PROJECT_ROOT=$(CDPATH= cd -- "$VENUE/.." && pwd)
# Refuse a DEST that would wholesale-delete something precious (the in-project
# staging root build/musl-cfi stays a legitimate DEST).  Canonicalizing first
# (realpath -m) closes the trailing-slash / dot-segment bypasses, and the arms
# reject DEST whenever it is $HOME or the project (or an ANCESTOR of either) -
# strictly stronger than the old exact-string set, which the canonical forms /
# $HOME / $VENUE / $PROJECT_ROOT all fall under.
case "$HOME" in
    "$DEST"|"$DEST"/*) die "refusing dangerous DEST '$DEST' (\$HOME or its ancestor)" ;;
esac
case "$PROJECT_ROOT" in
    "$DEST"|"$DEST"/*) die "refusing DEST '$DEST' (the project or its ancestor)" ;;
esac

MUSL_TRIPLE=riscv64-unknown-linux-musl
CLASS_CFLAGS="-march=rv64gc_zicfilp -fcf-protection=branch"
JOBS="${JOBS:-$(nproc)}"
# Reproducibility adaptation (this venue builds the staging under a caller-
# chosen --work root, unlike the single-fixed-root environment it is ported
# from): the GCC-built libgcc objects carry -g, so their DWARF comp_dir embeds
# the staging's absolute build path and would make two identical builds under
# different roots differ byte-wise.  Map every path under DEST to a fixed
# virtual prefix; the class code bytes are untouched (only debug/__FILE__
# strings move), so the guest behaviour is unchanged.
REPRO_FLAGS="-ffile-prefix-map=$DEST=/musl-cfi -fdebug-prefix-map=$DEST=/musl-cfi"

# ---- resolve the GCC 16 toolchain and its matching source tree ----
# RISCV64_GNU_PREFIX (from pins.sh, empty by default) resolves against the
# workspace layout exactly as the driver does: <venue>/../../../../riscv/bin/.
case "$RISCV64_GNU_PREFIX" in
  "") for cand in "$VENUE/../../../../riscv/bin/riscv64-unknown-linux-gnu-"; do
          [ -x "${cand}gcc" ] && { RISCV64_GNU_PREFIX=$cand; break; }
      done ;;
  /*) ;;
  *)  RISCV64_GNU_PREFIX="$VENUE/$RISCV64_GNU_PREFIX" ;;
esac
[ -n "$RISCV64_GNU_PREFIX" ] ||
  die "the GCC 16 riscv64 toolchain was not found - install it and export RISCV64_GNU_PREFIX=<prefix ending in ->"
# The disassembler/reader are the cross toolchain's own: the host objdump
# cannot disassemble RISC-V (a misleading "unmarked" death).
OBJDUMP="${RISCV64_GNU_PREFIX}objdump"
[ -x "$OBJDUMP" ] || die "cross objdump not found: $OBJDUMP (RISCV64_GNU_PREFIX=$RISCV64_GNU_PREFIX)"
READELF="${RISCV64_GNU_PREFIX}readelf"
[ -x "$READELF" ] || die "cross readelf not found: $READELF (RISCV64_GNU_PREFIX=$RISCV64_GNU_PREFIX)"
GXX="${RISCV64_GNU_PREFIX}g++"
[ -x "$GXX" ] || die "cross g++ not found: $GXX (RISCV64_GNU_PREFIX=$RISCV64_GNU_PREFIX)"
GCC_VERSION=$("$GXX" --version | head -n1 | awk '{print $NF}')
case "$GCC_VERSION" in
  16.*) ;;
  *) die "the cross g++ reports '$GCC_VERSION', not 16.x (the musl-backed classes need the GCC 16 pin)" ;;
esac
# GCC_TOOLCHAIN_SRC (from pins.sh, empty by default) is the GCC source ROOT
# whose gcc/ sub-tree carries BASE-VER; it resolves against the workspace
# layout (<venue>/../../../../riscv-gnu-toolchain/gcc) unless exported.
case "$GCC_TOOLCHAIN_SRC" in
  "") for cand in "$VENUE/../../../../riscv-gnu-toolchain/gcc"; do
          [ -x "$cand/configure" ] && { GCC_TOOLCHAIN_SRC=$cand; break; }
      done ;;
  /*) ;;
  *)  GCC_TOOLCHAIN_SRC="$VENUE/$GCC_TOOLCHAIN_SRC" ;;
esac
BASEVER_FILE="$GCC_TOOLCHAIN_SRC/gcc/BASE-VER"
[ -f "$BASEVER_FILE" ] ||
  die "GCC source check path absent: $BASEVER_FILE (GCC_TOOLCHAIN_SRC='${GCC_TOOLCHAIN_SRC:-<unresolved>}' is the source ROOT whose gcc/ sub-tree carries BASE-VER) - export GCC_TOOLCHAIN_SRC to the built toolchain's source"
BASE_VER=$(cat "$BASEVER_FILE")
[ "$BASE_VER" = "$GCC_VERSION" ] ||
  die "GCC source BASE-VER ($BASE_VER) != the cross g++ version ($GCC_VERSION) - the source tree is not the toolchain's own"
[ -x "$GCC_TOOLCHAIN_SRC/configure" ] || die "GCC source root $GCC_TOOLCHAIN_SRC has no top-level configure"
[ -x "$GCC_TOOLCHAIN_SRC/libstdc++-v3/configure" ] || die "GCC source root $GCC_TOOLCHAIN_SRC has no libstdc++-v3/configure"

# ---- the cache model: pinset + a per-path completeness predicate ----
pinset_json() {
  printf '{"musl":"%s","musl_sha256":"%s","gcc":"%s","flags":"%s","crtstuff":"marked","libgcc":"class-marked","repro":"prefix-map=/musl-cfi"}\n' \
    "$MUSL_VERSION" "$MUSL_SHA256" "$GCC_VERSION" "$CLASS_CFLAGS"
}
# The completeness predicate is an EXPLICIT per-path existence test of the FULL
# layout contract plus the C99 tooth - no vacuous cache hit, no directory scan.
c99_ok() {
  grep -q '#define _GLIBCXX11_USE_C99_STDLIB 1' \
    "$DEST/cxx/include-target/bits/c++config.h" 2>/dev/null
}
layout_ok() {
  [ -f "$DEST/sysroot/usr/include/features.h" ] || return 1
  [ -f "$DEST/sysroot/usr/lib/libc.a" ] || return 1
  [ -f "$DEST/cxx/include/iostream" ] || return 1
  [ -f "$DEST/cxx/include-target/bits/c++config.h" ] || return 1
  c99_ok || return 1
  [ -f "$DEST/cxx/lib/libstdc++.a" ] || return 1
  [ -f "$DEST/libgcc/lib64/lp64d/libgcc.a" ] || return 1
  [ -f "$DEST/libgcc/lib64/lp64d/libgcc_eh.a" ] || return 1
  for o in crtbegin.o crtbeginS.o crtbeginT.o crtend.o crtendS.o; do
    [ -f "$DEST/libgcc/lib64/lp64d/$o" ] || return 1
  done
  return 0
}
pinset_ok() {
  [ -f "$DEST/pinset.json" ] || return 1
  [ "$(cat "$DEST/pinset.json")" = "$(pinset_json)" ]
}
standalone_cmd() {
  printf 'timeout "%s" bash "%s" "%s"' "$MUSL_CFI_BUILD_TIMEOUT" "$VENUE/stage-musl-cfi.sh" "$DEST"
}

# ---- the staged-object mark assertion: every success exit re-proves it ----
# The staging contract is not "the objects exist" but "the objects are
# marked": under Zicfilp the corpus self-arms landing pads, and the exit path
# walks the .fini_array REVERSE, so the first indirect call at exit is
# release_registered_frames (the staged libgcc.a's unwind-dw2-fde-dip.o) and
# the next is __do_global_dtors_aux (crtbeginT.o is the measured static-link
# pull; crtbegin.o carries the same function for the other link shapes).  An
# unmarked first instruction is the artifact era's exit-path CPERR (classified
# 31), so it is a hard staging failure at build, cache-hit AND verify time.
assert_marked() {  # object-or-archive function
  local obj=$1 fn=$2 first
  # awk reads the whole disassembly (no early exit: a SIGPIPE'd objdump under
  # pipefail would fail the assignment as if the object were unmarked).
  first=$("$OBJDUMP" -d "$obj" 2>/dev/null | awk -v lab="<$fn>:" '
    index($0, lab) { seen = 1; next }
    seen && /^[[:space:]]*[0-9a-f]+:/ && !done { print $3; done = 1 }
  ')
  [ "$first" = lpad ] ||
    die "$(basename "$obj"): $fn starts with '${first:-<none>}', not lpad - the object is unmarked (the class flags did not reach its compile)"
}

assert_mark_all() {
  local o machine
  for o in crtbegin.o crtbeginS.o crtbeginT.o crtend.o crtendS.o; do
    [ -f "$DEST/libgcc/lib64/lp64d/$o" ] ||
      die "$DEST/libgcc/lib64/lp64d/$o is missing - the [5b] crt stage did not produce the five-object set"
    machine=$("$READELF" -h "$DEST/libgcc/lib64/lp64d/$o" |
      awk -F: '/Machine:/ { gsub(/^[ \t]+/, "", $2); print $2 }')
    case "$machine" in
      *RISC-V*) ;;
      *) die "$DEST/libgcc/lib64/lp64d/$o is '$machine', not RISC-V - a foreign crt object was staged" ;;
    esac
  done
  for o in crtbegin.o crtbeginT.o; do
    assert_marked "$DEST/libgcc/lib64/lp64d/$o" __do_global_dtors_aux  # first insn must be lpad
  done
  assert_marked "$DEST/libgcc/lib64/lp64d/libgcc.a" release_registered_frames  # first insn must be lpad
}

# ---- the lock: build/rebuild serialize; verify refuses a moving staging ----
mkdir -p "$(dirname -- "$DEST")"
exec 9>>"$DEST.lock"
if [ "$MODE" = verify ]; then
  flock -n 9 ||
    die "another build/rebuild holds $DEST.lock - refusing to verify a moving staging (retry after the build finishes)"
else
  flock 9
fi

if [ "$MODE" = verify ]; then
  if pinset_ok && layout_ok; then
    assert_mark_all
    echo "venue/stage-musl-cfi: ok - cached musl-CFI toolchain at $DEST (pinset matches, layout complete, objects marked)"
    exit 0
  fi
  die "the musl-CFI staging at $DEST is absent or incomplete (or its pinset moved). Build it standalone first: $(standalone_cmd)"
fi

# ---- build mode: cache hit or wholesale rebuild ----
if pinset_ok && layout_ok; then
  assert_mark_all
  echo "venue/stage-musl-cfi: cache hit - $DEST (pinset matches, layout complete, objects marked)"
  exit 0
fi
echo "venue/stage-musl-cfi: building the musl-CFI toolchain at $DEST (musl $MUSL_VERSION, GCC $GCC_VERSION, $CLASS_CFLAGS)"
rm -rf "$DEST"
mkdir -p "$DEST/extract" "$DEST/sysroot" "$DEST/cxx" "$DEST/cxx-build" "$DEST/cxx-install" "$DEST/gcc-build"
printf '%s\n' "$(pinset_json)" > "$DEST/pinset.json"

# ---- musl tarball: explicit seed (hard) > seed dir > network ----
fetch_musl() {
  local dl="$DEST/musl-$MUSL_VERSION.tar.gz" seed
  if [ -f "$dl" ] && echo "$MUSL_SHA256  $dl" | sha256sum -c --quiet -; then
    echo "   cached musl-$MUSL_VERSION.tar.gz"; return 0
  fi
  if [ -n "${MUSL_TARBALL:-}" ]; then
    [ -f "$MUSL_TARBALL" ] ||
      die "MUSL_TARBALL=$MUSL_TARBALL does not exist - point it at a musl-$MUSL_VERSION.tar.gz copy"
    echo "$MUSL_SHA256  $MUSL_TARBALL" | sha256sum -c --quiet - ||
      die "MUSL_TARBALL=$MUSL_TARBALL fails its pinned sha256 - refusing (an explicit seed never falls back to the network)"
    cp "$MUSL_TARBALL" "$dl"; return 0
  fi
  if [ -n "${CPU_SEC_BENCH_SEED_DIR:-}" ] && [ -f "$CPU_SEC_BENCH_SEED_DIR/musl-$MUSL_VERSION.tar.gz" ]; then
    seed="$CPU_SEC_BENCH_SEED_DIR/musl-$MUSL_VERSION.tar.gz"
    if echo "$MUSL_SHA256  $seed" | sha256sum -c --quiet -; then
      echo "   seed musl-$MUSL_VERSION.tar.gz from $seed"; cp "$seed" "$dl"; return 0
    fi
  fi
  echo "   download $MUSL_URL"
  curl -fL --retry 3 --connect-timeout 30 --max-time 600 -o "$dl.part" "$MUSL_URL"
  echo "$MUSL_SHA256  $dl.part" | sha256sum -c --quiet - ||
    { rm -f "$dl.part"; die "sha256 mismatch for musl-$MUSL_VERSION.tar.gz"; }
  mv "$dl.part" "$dl"
}

# ---- [1/6] fetch the pinned musl tarball ----
fetch_musl

# ---- [2/6] musl sysroot (static, the class flags) ----
tar -C "$DEST/extract" -xzf "$DEST/musl-$MUSL_VERSION.tar.gz"
MUSL_SRC="$DEST/extract/musl-$MUSL_VERSION"
( cd "$MUSL_SRC" && ./configure ARCH=riscv64 CC="${RISCV64_GNU_PREFIX}gcc" \
    CFLAGS="$CLASS_CFLAGS" --disable-shared --prefix=/usr )
make -C "$MUSL_SRC" -j"$JOBS"
make -C "$MUSL_SRC" install DESTDIR="$DEST/sysroot"

# ---- [3/6] binutils shim: musl-prefixed links to the GCC 16 binutils ----
SHIM="$DEST/shim"
mkdir -p "$SHIM"
for t in as ld ar ranlib nm objcopy strip readelf objdump; do
  ln -sf "${RISCV64_GNU_PREFIX}$t" "$SHIM/$MUSL_TRIPLE-$t"
done

# ---- [4/6] gcc for the musl target (C-only, no-multilib) ----
( cd "$DEST/gcc-build" && "$GCC_TOOLCHAIN_SRC/configure" \
    --target="$MUSL_TRIPLE" \
    --with-sysroot="$DEST/sysroot" \
    --with-build-sysroot="$DEST/sysroot" \
    --with-as="$SHIM/$MUSL_TRIPLE-as" \
    --with-ld="$SHIM/$MUSL_TRIPLE-ld" \
    --enable-languages=c \
    --disable-multilib --disable-libmudflap \
    --disable-libsanitizer --disable-libgomp \
    --disable-libvtv --disable-libssp --disable-libquadmath \
    --disable-libquadmath-support --disable-libitm \
    --disable-libada --disable-libphobos )
make -C "$DEST/gcc-build" -j"$JOBS" all-gcc configure-target-libgcc

# ---- [5/6] libgcc (the subdir build; NM=/SHLIB_LINK= overrides) ----
# The archives are rebuilt UNDER the class flags (CFLAGS is the knob the
# libgcc Makefile itself documents for target options): the corpus's
# .fini_array also carries release_registered_frames from unwind-dw2-fde-dip.o,
# and musl's exit walk hits it FIRST, so a class-unflagged libgcc.a keeps the
# exit hook alive even with the crt objects marked.
LGDIR="$DEST/gcc-build/$MUSL_TRIPLE/libgcc"
[ -f "$LGDIR/Makefile" ] || die "the target libgcc subdir $LGDIR carries no Makefile - configure-target-libgcc did not run"
PATH="$SHIM:$PATH" make -C "$LGDIR" -j"$JOBS" libgcc.a libgcc_eh.a libgcov.a \
  CFLAGS="$CLASS_CFLAGS $REPRO_FLAGS" NM="$SHIM/$MUSL_TRIPLE-nm" SHLIB_LINK=
mkdir -p "$LGDIR/lib64/lp64d" "$DEST/libgcc/lib64/lp64d"
for n in libgcc.a libgcc_eh.a; do
  cp -p "$LGDIR/$n" "$LGDIR/lib64/lp64d/$n"
  cp -p "$LGDIR/$n" "$DEST/libgcc/lib64/lp64d/$n"
done

# ---- [5b/6] crtstuff.c object set, built under the class flags ----
# A link with -static pulls the crt startfiles from the search path, and the
# -B dir this staging stages into wins it: the set is the crtstuff.c products
# only (crtbegin.o crtbeginS.o crtbeginT.o crtend.o crtendS.o - the static
# non-PIE link's measured pull is crtbeginT.o).  crti.o/crtn.o stay the
# toolchain's own: _init/_fini are direct-called scaffolding with no indirect
# call for Zicfilp to guard.  The crt rules live in LIBGCC's Makefile (the gcc
# dir's carries neither CRTSTUFF_CFLAGS nor EXTRA_PARTS); the configured value
# carries unexpanded $(...) references, which re-expand correctly in the child
# make, and `make -pn` prints the database twice - so capture exactly one line.
crtstuff_base=$( { make -C "$LGDIR" -pn 2>/dev/null || true; } | sed -n 's/^CRTSTUFF_CFLAGS = //p' | tail -n1)
[ -n "$crtstuff_base" ] ||
  die "cannot read CRTSTUFF_CFLAGS from $LGDIR/Makefile (make -pn produced no value)"
case "$crtstuff_base" in
  *-fbuilding-libgcc*) ;;
  *) die "the CRTSTUFF_CFLAGS read from $LGDIR/Makefile lacks -fbuilding-libgcc (got: $crtstuff_base) - not the crtstuff compile flags" ;;
esac
PATH="$SHIM:$PATH" make -C "$LGDIR" crtbegin.o crtbeginS.o crtbeginT.o crtend.o crtendS.o \
  CRTSTUFF_CFLAGS="$crtstuff_base $CLASS_CFLAGS $REPRO_FLAGS"
for n in crtbegin.o crtbeginS.o crtbeginT.o crtend.o crtendS.o; do
  cp -p "$LGDIR/$n" "$DEST/libgcc/lib64/lp64d/$n"
done

# ---- [6/6] libstdc++ (generic locale, -nostdinc++, DESTDIR-normalized) ----
( cd "$DEST/cxx-build" && "$GCC_TOOLCHAIN_SRC/libstdc++-v3/configure" \
    --host="$MUSL_TRIPLE" \
    CC="${RISCV64_GNU_PREFIX}gcc" CXX="${RISCV64_GNU_PREFIX}g++" \
    CFLAGS="--sysroot=$DEST/sysroot $CLASS_CFLAGS" \
    CXXFLAGS="--sysroot=$DEST/sysroot $CLASS_CFLAGS -O2 -g0 -nostdinc++" \
    LDFLAGS="--sysroot=$DEST/sysroot" \
    --enable-clocale=generic \
    --disable-libstdcxx-pch --disable-multilib \
    --disable-rpath --disable-shared )
make -C "$DEST/cxx-build" -j"$JOBS"
make -C "$DEST/cxx-build" install DESTDIR="$DEST/cxx-install"
CXX_ROOT="$DEST/cxx-install/usr/local"
INC17="$CXX_ROOT/include/c++/$GCC_VERSION"
TRIPLE_BITS="$INC17/$MUSL_TRIPLE"
[ -f "$INC17/iostream" ] || die "libstdc++ install produced no iostream under $INC17"
[ -f "$TRIPLE_BITS/bits/c++config.h" ] || die "libstdc++ install produced no <triple>/bits/c++config.h under $INC17"
mkdir -p "$DEST/cxx/include" "$DEST/cxx/lib"
for entry in "$INC17"/*; do
  base=$(basename "$entry")
  [ "$base" = "$MUSL_TRIPLE" ] && continue
  cp -a "$entry" "$DEST/cxx/include/"
done
cp -a "$TRIPLE_BITS" "$DEST/cxx/include-target"
if [ -f "$CXX_ROOT/lib64/lp64d/libstdc++.a" ]; then
  cp -p "$CXX_ROOT/lib64/lp64d/libstdc++.a" "$DEST/cxx/lib/libstdc++.a"
elif [ -f "$CXX_ROOT/lib/libstdc++.a" ]; then
  cp -p "$CXX_ROOT/lib/libstdc++.a" "$DEST/cxx/lib/libstdc++.a"
else
  die "libstdc++ install produced no libstdc++.a under $CXX_ROOT"
fi

layout_ok || die "the build finished but the layout contract is incomplete at $DEST"
assert_mark_all
echo "venue/stage-musl-cfi: ok - musl-CFI toolchain staged at $DEST (musl $MUSL_VERSION, GCC $GCC_VERSION, objects marked)"
