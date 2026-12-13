#!/usr/bin/env bash
# run_security_matrix.sh - run the cpu-sec-bench memory-safety venue across
# the security feature sets, then compare.
#
# This drives run_cpu_sec_bench_nemu.sh once per feature set (each set owns
# its own work tree, results root and venue lock, so the sets could also be
# run manually one by one) and finishes with compare_security_results.py,
# which reports what each feature - and each combination - changes against
# the baseline.
#
# Feature sets (default: all four):
#   none      no CFI advertisement, plain corpus        (the ISA baseline)
#   zicfiss   shadow-stack advertisement, armed glibc corpus (backward edge)
#   zicfilp   landing-pad advertisement, static musl LP corpus (forward edge)
#   both      both extensions, static musl both-edges corpus (the union)
#
# The interpreters: --nemu (a plain riscv64-xs_defconfig NEMU) serves "none";
# --nemu-cfi (a riscv64-xs-cfi_defconfig NEMU from the same upstream tree)
# serves the armed sets.  Toolchain: the GCC 16 riscv64 prefix
# (RISCV64_GNU_PREFIX) is required in every set - the guest kernel's
# CONFIG_RISCV_USER_CFI gate needs it; the armed sets build their corpus with
# it too.
#
# Kernel sharing: the guest kernel is identical in every set (one
# lane-agnostic config; arming is gated on the guest DT advertisement), so
# after the first set's deploy the script copies the built kernel source dir
# plus Image into the remaining sets' trees and their deploys skip the
# ~half-hour kernel build.
#
# Shared musl staging: the musl-backed sets (zicfilp, both) link one shared
# musl-CFI staging tree (<work>/musl-cfi) whose own lock serializes its
# build/verify.  Before the first musl set deploys, the staging is verified
# and, if absent/incomplete, built standalone under MUSL_CFI_BUILD_TIMEOUT;
# MUSL_CFI_ROOT reaches each runner as a per-invocation env prefix (never a
# loop-global export, which would leak into the none/zicfiss runs).
#
# Usage:
#   ./run_security_matrix.sh [--bench DIR] [--nemu PATH] [--nemu-cfi PATH]
#                            [--work DIR] [--features LIST]
#                            [--skip-existing] [--compare-only]
#                            [--rebuild-staging] [--help]
#
#     --bench DIR       the cpu-sec-bench checkout (env CPU_SEC_BENCH)
#     --nemu PATH       the plain interpreter (env NEMU_BIN/NEMU_DIR/NEMU_HOME)
#     --nemu-cfi PATH   the CFI interpreter (env NEMU_CFI_BIN/NEMU_CFI_DIR)
#     --work DIR        the runner's work root (default <this script>/build)
#     --features LIST   comma-separated subset, in this order (default all four)
#     --skip-existing   reuse an already completed stamp for a set, but only
#                       when its identity lines still match the current pins:
#                       features, bench-head, and - on the musl sets -
#                       musl-cfi-pinset compare against the live pins, while
#                       kernel-sha256 compares against the kernel Image built
#                       under the work root (one shared kernel: a rebuilt
#                       kernel invalidates old stamps, but a KERNEL_VERSION
#                       bump with no rebuild is not detected); a stale stamp
#                       is re-run
#     --compare-only    skip the runs, only compare what exists
#     --rebuild-staging remove and rebuild the shared musl-CFI staging, then
#                       exit (standalone; mutually exclusive with
#                       --compare-only, and refused while any feature tree
#                       lock is held)
#
# The comparison report is written under <work>/security-comparison/ (also
# printed to stdout).  Offline convenience: export CPU_SEC_BENCH_SEED_DIR and
# the *_LOCAL seed variables as for the single-set runner.

set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
RUNNER="$SCRIPT_DIR/run_cpu_sec_bench_nemu.sh"

BENCH_ARG=${CPU_SEC_BENCH:-}
NEMU_ARG=${NEMU_BIN:-${NEMU_DIR:-${NEMU_HOME:-}}}
NEMU_CFI_ARG=${NEMU_CFI_BIN:-${NEMU_CFI_DIR:-}}
WORK_ARG=${WORK_DIR:-}
FEATURES="none,zicfiss,zicfilp,both"
SKIP_EXISTING=0
COMPARE_ONLY=0
REBUILD_STAGING=0
while [ $# -gt 0 ]; do
    case "$1" in
        --bench)           [ $# -ge 2 ] || { echo "--bench needs a directory" >&2; exit 2; }; BENCH_ARG=$2; shift 2 ;;
        --nemu)            [ $# -ge 2 ] || { echo "--nemu needs a path" >&2; exit 2; }; NEMU_ARG=$2; shift 2 ;;
        --nemu-cfi)        [ $# -ge 2 ] || { echo "--nemu-cfi needs a path" >&2; exit 2; }; NEMU_CFI_ARG=$2; shift 2 ;;
        --work)            [ $# -ge 2 ] || { echo "--work needs a directory" >&2; exit 2; }; WORK_ARG=$2; shift 2 ;;
        --features)        [ $# -ge 2 ] || { echo "--features needs a list" >&2; exit 2; }; FEATURES=$2; shift 2 ;;
        --skip-existing)   SKIP_EXISTING=1; shift ;;
        --compare-only)    COMPARE_ONLY=1; shift ;;
        --rebuild-staging) REBUILD_STAGING=1; shift ;;
        --help|-h) sed -n '2,65p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
if [ "$REBUILD_STAGING" -eq 1 ] && [ "$COMPARE_ONLY" -eq 1 ]; then
    echo "--rebuild-staging and --compare-only are mutually exclusive" >&2
    exit 2
fi

# Normalize the requested list to the canonical order; unknown names fail here.
FEATURES=${FEATURES//,/ }
CANONICAL=(none zicfiss zicfilp both)
want=" $FEATURES "   # padded for word matching
ORDERED=()
for f in "${CANONICAL[@]}"; do
    case "$want" in
        *" $f "*) ORDERED+=("$f") ;;
    esac
done
for f in $FEATURES; do
    ok=0
    for c in "${CANONICAL[@]}"; do [ "$f" = "$c" ] && ok=1; done
    [ "$ok" -eq 1 ] || { echo "unknown feature set '$f' (none|zicfiss|zicfilp|both)" >&2; exit 2; }
done
[ "${#ORDERED[@]}" -gt 0 ] || { echo "no feature set requested" >&2; exit 2; }

WORK="$WORK_ARG"
[ -n "$WORK" ] || WORK="$SCRIPT_DIR/build"
WORK=$(realpath -m -- "$WORK")
case "$WORK" in
    "/"|"$HOME") echo "refusing work dir '$WORK'" >&2; exit 2 ;;
    "$SCRIPT_DIR"|"$SCRIPT_DIR/venue") echo "refusing work dir '$WORK' (it would swallow this project)" >&2; exit 2 ;;
esac

# ---- shared musl-CFI staging ----
STAGING="$WORK/musl-cfi"
staging_pinset() { # the current staging's pinset sentinel, when built
    [ -f "$STAGING/pinset.json" ] || return 1
    sha256sum "$STAGING/pinset.json" | cut -c1-16
}
ensure_staging() {
    if bash "$SCRIPT_DIR/venue/stage-musl-cfi.sh" --verify "$STAGING"; then
        return 0
    fi
    echo "== musl-CFI staging absent/incomplete - building it standalone (bound ${MUSL_CFI_BUILD_TIMEOUT}s)"
    timeout "$MUSL_CFI_BUILD_TIMEOUT" bash "$SCRIPT_DIR/venue/stage-musl-cfi.sh" "$STAGING" || return $?
    bash "$SCRIPT_DIR/venue/stage-musl-cfi.sh" --verify "$STAGING"
}

# A feature tree's own lock is <work>/<set>/.lock (the runner holds fd 9 on
# it).  Probing it non-blocking tells whether a run is in flight.
tree_lock_held() { # features
    local lock="$WORK/$1/.lock"
    [ -e "$lock" ] || return 1
    flock -n "$lock" true 2>/dev/null && return 1
    return 0
}

# ---- full-stamp detection for --skip-existing ----
# The newest UTC stamp with results.json under the set's results root, but
# only when its identity lines still match the current pins: features, the
# --bench HEAD (bench-head), the built kernel's Image sha256 (kernel-sha256),
# and - on the musl sets - the shared staging's pinset (musl-cfi-pinset).  A
# stale stamp is refused with the outdated field named, and the set re-runs.
stamp_identity_stale_field() { # features stamp -> prints the stale field name, empty when ok
    local f=$1 stamp=$2 vt="$2/versions.txt" got want cand kimg=""
    [ -f "$vt" ] || { echo "versions.txt"; return 0; }
    got=$(sed -n 's/^features: //p' "$vt" | head -n1)
    [ "$got" = "$f" ] || { echo "features (stamp '$got')"; return 0; }
    if [ -n "$BENCH_ARG" ]; then
        want=$(git -C "$BENCH_ARG" rev-parse HEAD 2>/dev/null || true)
        got=$(sed -n 's/^bench-head: //p' "$vt" | head -n1)
        if [ -n "$want" ] && [ "$got" != "$want" ]; then echo "bench-head (stamp '$got')"; return 0; fi
    fi
    # The built kernel Image, when any feature tree already carries one: the
    # one shared kernel means a rebuilt kernel invalidates every stamp.
    for cand in "$WORK"/*/platform/kernel/Image; do
        [ -f "$cand" ] && { kimg=$cand; break; }
    done
    if [ -n "$kimg" ]; then
        want=$(sha256sum "$kimg" | cut -d' ' -f1)
        got=$(sed -n 's/^kernel-sha256: //p' "$vt" | head -n1)
        if [ "$got" != "$want" ]; then echo "kernel-sha256 (stamp '$got')"; return 0; fi
    fi
    case "$f" in
        zicfilp|both)
            if ! want=$(staging_pinset); then
                echo "musl-cfi-pinset (the shared staging is absent)"; return 0
            fi
            got=$(sed -n 's/^musl-cfi-pinset: //p' "$vt" | head -n1)
            if [ "$got" != "$want" ]; then echo "musl-cfi-pinset (stamp '$got')"; return 0; fi
            ;;
    esac
    return 0
}

has_full_stamp() { # features -> prints the newest usable stamp path
    local root="$WORK/$1/results" d best="" stale=""
    [ -d "$root" ] || return 1
    for d in "$root"/*/; do
        [ -f "$d/results.json" ] || continue
        d=${d%/}
        case "$(basename "$d")" in
            [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) ;;
            *) continue ;;
        esac
        if [ -z "$best" ] || [[ "$(basename "$d")" > "$(basename "$best")" ]]; then best=$d; fi
    done
    [ -n "$best" ] || return 1
    stale=$(stamp_identity_stale_field "$1" "$best")
    if [ -n "$stale" ]; then
        echo "== $1: the completed stamp $best is stale ($stale differs from the current pins) - re-running" >&2
        return 1
    fi
    printf '%s\n' "$best"
}

# Copy the built kernel (source dir + pristine Image) from a completed tree
# into a tree that still needs its deploy: one kernel serves every feature
# set - arming is gated on the guest DT advertisement, not on the binary -
# so the armed sets skip the kernel build.
share_kernel() { # from_features to_features
    local from="$WORK/$1/platform" to="$WORK/$2/platform"
    if [ ! -f "$from/kernel/Image-$KERNEL_VERSION" ]; then
        echo "== sharing: no built kernel at $from/kernel/Image-$KERNEL_VERSION - '$2' builds its own"
        return 0
    fi
    if [ -f "$to/kernel/Image-$KERNEL_VERSION" ]; then
        echo "== sharing: '$2' already carries a built kernel"
        return 0
    fi
    echo "== sharing the built kernel from '$1' into '$2'"
    mkdir -p "$to/kernel"
    if [ -d "$from/linux-$KERNEL_VERSION" ] && [ ! -d "$to/linux-$KERNEL_VERSION" ]; then
        cp -a "$from/linux-$KERNEL_VERSION" "$to/linux-$KERNEL_VERSION"
    fi
    cp -p "$from/kernel/Image-$KERNEL_VERSION" "$to/kernel/Image-$KERNEL_VERSION"
}
# shellcheck source=venue/pins.sh
. "$SCRIPT_DIR/venue/pins.sh"

echo "== security feature matrix over: ${ORDERED[*]}"
echo "   work: $WORK"
echo

if [ "$REBUILD_STAGING" -eq 1 ]; then
    for f in "${CANONICAL[@]}"; do
        if tree_lock_held "$f"; then
            echo "--rebuild-staging refused: the feature tree '$f' holds $WORK/$f/.lock (a run is in progress)" >&2
            exit 2
        fi
    done
    echo "== rebuilding the shared musl-CFI staging at $STAGING (removing it first, under its lock)"
    mkdir -p "$(dirname -- "$STAGING")"
    if ! flock -n -x "$STAGING.lock" rm -rf "$STAGING"; then
        echo "--rebuild-staging refused: staging lock $STAGING.lock is held (a staging build/verify is in progress); retry when it finishes" >&2
        exit 2
    fi
    timeout "$MUSL_CFI_BUILD_TIMEOUT" bash "$SCRIPT_DIR/venue/stage-musl-cfi.sh" "$STAGING" || exit $?
    echo "== staging rebuilt; exiting (--rebuild-staging is a standalone mode)"
    exit 0
fi

if [ "$COMPARE_ONLY" -eq 0 ]; then
    first_deployed=""
    staging_ready=0
    for f in "${ORDERED[@]}"; do
        if [ "$SKIP_EXISTING" -eq 1 ] && stamp=$(has_full_stamp "$f"); then
            echo "== $f: a completed stamp already exists ($stamp) - skipping (--skip-existing)"
            echo
            [ -n "$first_deployed" ] || first_deployed=$f
            continue
        fi
        # The musl-backed sets consume the shared staging; ensure it once,
        # before the first of them deploys.
        case "$f" in
            zicfilp|both)
                if [ "$staging_ready" -eq 0 ]; then
                    ensure_staging || exit $?
                    staging_ready=1
                fi
                ;;
        esac
        if [ -n "$first_deployed" ] && [ "$f" != "$first_deployed" ]; then
            share_kernel "$first_deployed" "$f"
        fi
        # The interpreter pair rides the set: none needs the plain one, the
        # armed sets need the CFI one; the runner rejects a wrong pairing.
        args=(--bench "$BENCH_ARG" --features "$f" --work "$WORK")
        if [ "$f" = none ]; then
            args+=(--nemu "$NEMU_ARG")
        else
            args+=(--nemu-cfi "$NEMU_CFI_ARG")
        fi
        echo "== [$f] full run (deploy + boot + summary)"
        # MUSL_CFI_ROOT rides the invocation as an env prefix for the musl
        # sets only - never a loop-global export, which would leak into the
        # none/zicfiss runs' environment.
        case "$f" in
            zicfilp|both) env MUSL_CFI_ROOT="$STAGING" bash "$RUNNER" "${args[@]}" ;;
            *)            bash "$RUNNER" "${args[@]}" ;;
        esac
        echo
        [ -n "$first_deployed" ] || first_deployed=$f
    done
fi

STAMP=$(date -u +%Y%m%dT%H%M%SZ)
REPORT_DIR="$WORK/security-comparison"
REPORT="$REPORT_DIR/report-$STAMP.md"
# The comparison needs a baseline stamp that exists in the requested subset:
# none when requested, otherwise the first requested set.
BASELINE_SET=none
case " ${ORDERED[*]} " in *" none "*) ;; *) BASELINE_SET=${ORDERED[0]} ;; esac
echo "== comparing the feature sets"
python3 "$SCRIPT_DIR/compare_security_results.py" \
    --work "$WORK" --features "$(IFS=,; echo "${ORDERED[*]}")" --baseline "$BASELINE_SET" --out "$REPORT"
