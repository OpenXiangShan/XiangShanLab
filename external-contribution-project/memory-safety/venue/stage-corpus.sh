#!/usr/bin/env bash
set -euo pipefail
# stage-corpus.sh BENCH_DIR SCRATCH OUT_DIR [--enable-flag enable_riscv64_cfi=<zicfiss|zicfilp|both>]
#
# Cross-build the cpu-sec-bench corpus for the riscv64 token and stage it
# under OUT_DIR, never writing into the user's BENCH_DIR checkout:
#   OUT_DIR/configure.json  the tracked bench registry, copied verbatim
#   OUT_DIR/manifest.json   verified manifest (units/side/support/skips)
#   OUT_DIR/test/<unit>     one test/<program>__<key> file per build unit
#   OUT_DIR/test/<side>     the registry-referenced side files
#   OUT_DIR/test/<support>  the declared plain-name support files
#
# Ported from cpu-sec-test-env scripts/common/stage_corpus.sh (2026-10-31;
# re-synced 2026-11-26 for the bench's CFI build class), specialised to this
# venue's single riscv64 token and stripped of the lane lock: there is no
# shared bench worktree here - every build happens in SCRATCH, a copy of the
# bench tree wiped at the start of every run, so a second concurrent
# invocation would only waste CPU, not corrupt anything.
#
# --enable-flag carries a NAME=VALUE pair selecting the bench build class:
# enable_riscv64_cfi=zicfiss (the armed glibc class), =zicfilp (the static musl
# LP class) or =both (the static musl both-edges class).  The bare flag name
# (no `=`) and an empty value are usage errors - the class value is
# load-bearing, and a silently defaulted class would build the wrong corpus.
# The flag rides the corpus invocation's ENVIRONMENT because the runner's
# child makes take no command-line flags; every other make in this script (the
# scratch clean and the host runner) drops the flag BY NAME (`env -u NAME`,
# whose operand cannot carry `=`) so a host-side build can never go armed and
# the Makefile's own ARCH guard never fires.  The musl-backed values need the
# shared musl-CFI staging exported as MUSL_CFI_ROOT (verified here, exported
# into the corpus build's environment).
#
# The invariant is unchanged: the runner owns corpus keying and skip
# handling.  This script never recomputes a key, never derives a registry and
# never rewrites a skip token - it builds a HOST runner with the venue's skip
# token baked in, runs `./run-test corpus make-only exhausted-run` in the
# scratch tree with the cross toolchain in the environment, and verifies the
# outcome against the tracked registry (venue/corpus-manifest.py).
#
# Inputs from the environment (exported by the driver): CXX ASM OBJDUMP (the
# cross tools).  The venue's pins come from venue/pins.sh, sourced below.
# Inputs from argv: the three directories, all absolute.

ENABLE_FLAG_NAME=""
ENABLE_FLAG_VALUE=""
ARG_BENCH="" ARG_SCRATCH="" ARG_OUT=""
# The parse slots are ARG_* on purpose: the driver exports BENCH_DIR (for
# build-image/boot) into this script's environment, so a parse slot spelled
# BENCH_DIR would see the exported value as an already-filled first
# positional.
while [ $# -gt 0 ]; do
  case "$1" in
    --enable-flag)
      [ $# -ge 2 ] || { echo "--enable-flag needs a NAME=VALUE pair" >&2; exit 2; }
      pair=$2
      case "$pair" in
        "") echo "--enable-flag requires a non-empty NAME=VALUE pair" >&2; exit 2 ;;
        *=*) ;;
        *) echo "--enable-flag '$pair' carries no '=' - the class value is load-bearing (enable_riscv64_cfi=zicfiss|enable_riscv64_cfi=zicfilp|enable_riscv64_cfi=both)" >&2; exit 2 ;;
      esac
      # exactly one '=': split into NAME / VALUE and reject a second separator
      case "${pair#*=}" in
        *=*) echo "--enable-flag '$pair' carries more than one '=' (expected NAME=VALUE)" >&2; exit 2 ;;
      esac
      ENABLE_FLAG_NAME=${pair%%=*}
      ENABLE_FLAG_VALUE=${pair#*=}
      [ -n "$ENABLE_FLAG_NAME" ] || { echo "--enable-flag '$pair' has an empty name" >&2; exit 2; }
      [ -n "$ENABLE_FLAG_VALUE" ] || { echo "--enable-flag '$pair' has an empty value" >&2; exit 2; }
      case "$ENABLE_FLAG_NAME" in
        enable_riscv64_cfi) ;;
        *) echo "unknown --enable-flag name '$ENABLE_FLAG_NAME' (this venue accepts only enable_riscv64_cfi)" >&2; exit 2 ;;
      esac
      case "$ENABLE_FLAG_VALUE" in
        zicfiss|zicfilp|both) ;;
        *) echo "unknown --enable-flag value '$ENABLE_FLAG_VALUE' (enable_riscv64_cfi=zicfiss|enable_riscv64_cfi=zicfilp|enable_riscv64_cfi=both)" >&2; exit 2 ;;
      esac
      shift 2 ;;
    -*) echo "unknown option '$1'" >&2; exit 2 ;;
    *)
      if [ -z "$ARG_BENCH" ]; then ARG_BENCH=$1
      elif [ -z "$ARG_SCRATCH" ]; then ARG_SCRATCH=$1
      elif [ -z "$ARG_OUT" ]; then ARG_OUT=$1
      else echo "too many positional arguments" >&2; exit 2
      fi
      shift ;;
  esac
done
if [ -z "$ARG_BENCH" ] || [ -z "$ARG_SCRATCH" ] || [ -z "$ARG_OUT" ]; then
  echo "usage: $0 BENCH_DIR SCRATCH OUT_DIR [--enable-flag enable_riscv64_cfi=<zicfiss|zicfilp|both>]" >&2
  exit 2
fi
BENCH_DIR=$ARG_BENCH SCRATCH=$ARG_SCRATCH OUT_DIR=$ARG_OUT
VENUE=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=pins.sh
. "$VENUE/pins.sh"

: "${CXX:?CXX must be exported (the cross compiler)}"
: "${ASM:?ASM must be exported}"
: "${OBJDUMP:?OBJDUMP must be exported}"

di() { echo "stage-corpus: $*" >&2; }

for d in "$OUT_DIR" "$SCRATCH"; do
  case "$d" in
    "$BENCH_DIR"|"$BENCH_DIR"/*) di "output dir '$d' must not live inside the bench checkout"; exit 2 ;;
  esac
done

# ---- [1/5] scratch tree: the worktree copied out, never built in place ----
echo "== stage-corpus: scratch tree -> $SCRATCH"
rm -rf "$SCRATCH"
mkdir -p "$SCRATCH"
tar -C "$BENCH_DIR" \
    --exclude=./.git --exclude=./tmp --exclude=./test --exclude=./trace-log \
    -cf - . | tar -C "$SCRATCH" -xf -
# Nothing generated may be inherited from the checkout: an earlier run's
# run-test, objects or libcfi.so in the copy would be staged as if this run
# had built them (the build products are gitignored, so a clean `git status`
# says nothing about them).  The clean recipe is `-rm -rf ...` -- the leading
# dash makes make ignore a failing `rm` -- so its exit status cannot carry the
# guarantee; assert the generated roots are actually gone instead.
env -u MAKEFLAGS -u MFLAGS -u ARCH ${ENABLE_FLAG_NAME:+-u "$ENABLE_FLAG_NAME"} make -C "$SCRATCH" clean >/dev/null
# The clean list is ARCH-scoped (lib/$(ARCH)/...), so a checkout cross-built
# before keeps lib/riscv64/*.o across this host-ARCH clean -- exactly the
# objects the corpus build would reuse.  Remove them directly; the assertion
# below stays the observable guarantee.
rm -f "$SCRATCH"/lib/*/assembly.o "$SCRATCH"/lib/*/indepassembly*.o
[ ! -e "$SCRATCH/run-test" ] || { di "inherited generated artifact $SCRATCH/run-test survived the scratch tree's clean"; exit 1; }
[ ! -e "$SCRATCH/lib/common/libcfi.so" ] || { di "inherited generated artifact $SCRATCH/lib/common/libcfi.so survived the scratch tree's clean"; exit 1; }
stale_obj="$(find "$SCRATCH/lib" -name '*.o' -print -quit)"
[ -z "$stale_obj" ] || { di "inherited generated artifact $stale_obj survived the scratch tree's clean"; exit 1; }
# The tar above carries the checkout's build/ tree (only .git, tmp, test and
# trace-log are excluded), so an inherited build/musl-cfi - the musl-backed
# classes' toolchain cache - is exactly the "inherited generated artifact"
# class this purge exists for.  The musl-backed corpus build must resolve
# MUSL_CFI_ROOT to the shared staging, never a scratch-tree residue.
rm -rf "$SCRATCH/build"
[ ! -e "$SCRATCH/build" ] || { di "inherited generated artifact $SCRATCH/build survived the scratch tree's purge"; exit 1; }

# ---- [2/5] host runner, the venue's skip token baked in ----
# The host leg must not inherit the cross toolchain or stray make variables:
# the Makefile's `?=` honours the environment, and MAKEFLAGS would carry ARCH
# into the child makes.  `env -u` restores the Makefile's own defaults for
# this one invocation; CSB_TARGET_ARCH on the command line wins over the
# Makefile's own assignment, so the runner decides skips by the token the
# registry's rows are written in.
echo "== stage-corpus: host runner (token $BENCH_TOKEN)"
(cd "$SCRATCH" && env -u CXX -u CC -u ASM -u OBJDUMP -u CROSS_COMPILE -u READELF \
    -u MAKEFLAGS -u MFLAGS -u ARCH ${ENABLE_FLAG_NAME:+-u "$ENABLE_FLAG_NAME"} \
    make -B run-test CSB_TARGET_ARCH="$BENCH_TOKEN" >/dev/null)
machine=$(readelf -h "$SCRATCH/run-test" | awk -F: '/Machine:/{gsub(/^[ \t]+/,"",$2); print $2}')
case "$machine" in
  *X86-64*) ;;
  *) di "the host runner is '$machine', not x86-64 - the host scheduler build went cross"; exit 1 ;;
esac

# ---- [3/5] corpus build: the runner owns keying and skip handling ----
# ARCH/CXX/ASM/OBJDUMP ride the ENVIRONMENT (the scheduler spawns its child
# makes without extra arguments); MAKEFLAGS/MFLAGS are cleared so no stray
# ARCH leaks in.  Bare `objdump` (the bench's opcode-extraction helpers call
# it) must resolve to the cross objdump: put a shim dir first on PATH.
echo "== stage-corpus: corpus build (ARCH=$BENCH_ARCH)"
LOG_DIR=$(dirname "$OUT_DIR")
LOG="$LOG_DIR/corpus-build.log"
mkdir -p "$LOG_DIR"
SHIM_DIR="$LOG_DIR/shim"
target=$(command -v "${OBJDUMP%-objdump}-objdump") || { di "${OBJDUMP%-objdump}-objdump not found on PATH"; exit 1; }
mkdir -p "$SHIM_DIR"
ln -sfn "$target" "$SHIM_DIR/objdump"
cd "$SCRATCH"
unset MAKEFLAGS MFLAGS ARCH
export ARCH="$BENCH_ARCH"
# The musl-backed classes (the zicfilp LP class and the both musl both-edges
# class) resolve MUSL_CFI_ROOT; it must be the shared staging (the scratch
# tree's own build/musl-cfi was just purged above).  A missing or incomplete
# staging is refused here, naming the standalone build command - never a
# silent fallback to an empty root.
case "$ENABLE_FLAG_VALUE" in
  zicfilp|both)
    [ -n "${MUSL_CFI_ROOT:-}" ] ||
      { di "the musl-backed class '$ENABLE_FLAG_VALUE' needs MUSL_CFI_ROOT exported (the shared musl-CFI staging); build it with: timeout \"$MUSL_CFI_BUILD_TIMEOUT\" bash \"$VENUE/stage-musl-cfi.sh\" <dest>"; exit 1; }
    bash "$VENUE/stage-musl-cfi.sh" --verify "$MUSL_CFI_ROOT" ||
      { di "the musl-CFI staging at $MUSL_CFI_ROOT is absent/incomplete; build it with: timeout \"$MUSL_CFI_BUILD_TIMEOUT\" bash \"$VENUE/stage-musl-cfi.sh\" \"$MUSL_CFI_ROOT\""; exit 1; }
    export MUSL_CFI_ROOT
    ;;
esac
if [ -n "$ENABLE_FLAG_NAME" ]; then export "$ENABLE_FLAG_NAME=$ENABLE_FLAG_VALUE"; fi
export PATH="$SHIM_DIR:$PATH"
set +e
./run-test corpus make-only exhausted-run 2>&1 | tee "$LOG"
rc=${PIPESTATUS[0]}
set -e
[ "$rc" -eq 0 ] ||
  { di "the corpus run './run-test corpus make-only exhausted-run' (ARCH=$BENCH_ARCH) exited $rc - see $LOG"; exit 1; }
[ -f results.json ] || { di "the corpus run wrote no results.json - see $LOG"; exit 1; }

# A record the venue does not skip must not fail to build: the tracked
# registry declares every platform skip explicitly, so any make-status here
# is an undeclared build failure and a hard staging error.
if grep -q '"make-status"' results.json; then
  python3 -c 'import json,sys; [print("  build failed: " + k + " (make-status " + str(v.get("make-status")) + ")", file=sys.stderr) for k,v in json.load(open(sys.argv[1])).items() if "make-status" in v]' results.json >&2 || true
  di "the corpus run reports undeclared build failures (make-status) - see $LOG"
  exit 1
fi

# ---- [4/5] stage OUT_DIR from the manifest plan ----
# The plan comes from the tracked registry and the venue's skip token, so the
# staged set is exactly the expected registry-minus-skips set: keyed units,
# registry side files, and the declared plain-name support files.  Non-unit
# build byproducts (plain binaries, objects, the scratch sys_info) are never
# staged.
mapfile -t PLAN < <(python3 "$VENUE/corpus-manifest.py" \
  --registry "$BENCH_DIR/configure.json" --lane "$BENCH_TOKEN" --print-plan)
[ "${#PLAN[@]}" -gt 0 ] || { di "the registry enumerates no stageable artifact for token $BENCH_TOKEN"; exit 1; }

echo "== stage-corpus: staging -> $OUT_DIR"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
cp "$BENCH_DIR/configure.json" "$OUT_DIR/configure.json"
for row in "${PLAN[@]}"; do
  kind=${row%%$'\t'*}
  rel=${row#*$'\t'}
  [ -f "$SCRATCH/$rel" ] ||
    { di "$rel ($kind) was not produced by the corpus build - see $LOG"; exit 1; }
  mkdir -p "$OUT_DIR/$(dirname "$rel")"
  install -m 0755 "$SCRATCH/$rel" "$OUT_DIR/$rel"
done

# ---- [5/5] verify the staged set and publish the manifest ----
# corpus-manifest.py publishes manifest.json only when every check passes, so
# its presence is the deploy's proof that staging completed.  The bench
# provenance tolerates a non-git checkout: "unknown" is recorded, never
# guessed.
bench_commit=$(git -C "$BENCH_DIR" rev-parse HEAD 2>/dev/null || echo unknown)
bench_tree=$(git -C "$BENCH_DIR" describe --always --dirty 2>/dev/null || echo unknown)
python3 "$VENUE/corpus-manifest.py" \
  --registry "$BENCH_DIR/configure.json" \
  --lane "$BENCH_TOKEN" \
  --tree "$OUT_DIR" \
  --out "$OUT_DIR/manifest.json" \
  --bench-commit "$bench_commit" \
  --bench-tree "$bench_tree" \
  --toolchain "$("$CXX" --version | head -n1)" \
  --objdump "$("$OBJDUMP" --version | head -n1)" ||
  { di "the staged corpus failed verification - see the PASS/FAIL lines above"; exit 1; }

echo "stage-corpus: ok - $(find "$OUT_DIR/test" -type f | wc -l) files staged under $OUT_DIR/test"
