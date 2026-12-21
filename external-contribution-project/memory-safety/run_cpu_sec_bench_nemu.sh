#!/usr/bin/env bash
# run_cpu_sec_bench_nemu.sh - run the cpu-sec-bench memory-security corpus
# against XiangShan's NEMU ISA simulator, then summarize the published stamp.
#
# This is the runner of the XiangShanLab memory-safety registration
# (external-contribution-project/memory-safety). It is self-contained: the
# only inputs are a cpu-sec-bench checkout (anywhere on disk; it is never
# written to) and a built riscv64 system-mode NEMU interpreter (anywhere).
# The venue package under venue/ does the work:
#
#   venue/stage-corpus.sh   cross-build the corpus in a scratch copy
#   venue/build-image.sh    assemble the bootable guest image (pinned inputs
#                           are cloned/downloaded into the work dir once)
#   venue/boot.sh           boot the image under NEMU, extract the results
#
# Nothing here assumes a particular workspace layout: the bench and NEMU
# paths are user inputs, and every scratch artifact stays under --work.
#
# Security feature sets: --features selects which RISC-V ISA CFI extensions
# the guest platform advertises and which corpus build class runs:
#
#   none      no advertisement, plain corpus (the ISA baseline; the plain
#             interpreter, --nemu)
#   zicfiss   shadow-stack advertisement (backward-edge CFI), armed glibc
#             corpus (GCC 16 toolchain, -fcf-protection=full), the CFI
#             interpreter (--nemu-cfi)
#   zicfilp   landing-pad advertisement only (forward-edge), static musl LP
#             corpus (GCC 16, -fcf-protection=branch, shared musl-CFI
#             staging), the CFI interpreter
#   both      both extensions advertised, static musl both-edges corpus
#             (GCC 16, -fcf-protection=full over the same musl-CFI staging),
#             the CFI interpreter
#
# Every feature set builds in its own work tree (<work>/<features>/) with its
# own results root and its own venue lock.  The musl-backed sets (zicfilp,
# both) share one musl-CFI staging tree (<work>/musl-cfi) whose own lock
# serializes them; a set may run in parallel with another only when it is not
# contending on that shared staging.  One kernel serves every set: arming is
# gated on the guest DT advertisement, not on the kernel binary.
#
# Usage:
#   ./run_cpu_sec_bench_nemu.sh --bench DIR [--nemu PATH] [--nemu-cfi PATH]
#                               [--features SET] [--work DIR] [MODE]
#
#     --bench DIR    the cpu-sec-bench checkout (required; env CPU_SEC_BENCH)
#     --nemu PATH    the plain interpreter binary, or its checkout directory
#                    (env NEMU_BIN > NEMU_DIR > NEMU_HOME; needed for
#                    --features none)
#     --nemu-cfi PATH  the CFI-armed interpreter (a riscv64-xs-cfi_defconfig
#                    NEMU-cfi build; env NEMU_CFI_BIN > NEMU_CFI_DIR; needed
#                    for every armed feature set - a plain interpreter cannot
#                    run them: with a zicfiss advertisement the kernel writes
#                    the ssp CSR and the plain binary panics at boot)
#     --features SET   none | zicfiss | zicfilp | both
#                    (default none; env CSB_FEATURES)
#     --work DIR     build/results root (default: <this script>/build; env
#                    WORK_DIR). Each feature set lives under <work>/<set>/;
#                    --clean removes only the selected set's tree, never the
#                    shared <work>/musl-cfi staging.
#
#   MODE is one of (default: full run):
#     (none)          stage corpus + build image + boot + summary
#     --deploy-only   stage corpus + build image (the slow legs)
#     --run-only      boot the already-built image + summary
#     --summary       summarize the newest published stamp only
#     --clean         remove this feature set's work tree (guarded)
#     --help          this text
#
#   --prebuilt (a modifier, not a mode) uses the prebuilt guest image instead
#   of the build legs: it defaults to the cpu-sec-test-env repo's
#   xiangshan-nemu-cfi release, CPU_SEC_BENCH_RELEASE_TAG selects another tag,
#   and explicit CPU_SEC_BENCH_IMAGE_URL / CPU_SEC_BENCH_REGISTRY_URL values
#   still take precedence over the derived defaults.
#
# Bounds: each deploy leg carries a $DEPLOY_TIMEOUT outer bound (default
# 7200 s; a cold first run downloads pinned sources and builds the guest
# kernel - roughly an hour); the boot leg carries NEMU_TIMEOUT (default
# 3600 s) inside venue/boot.sh plus a 120 s backstop here. A boot timeout
# publishes nothing; any other boot failure publishes a boot.log-only
# evidence stamp; a complete run publishes the full stamp.
#
# Prebuilt image (optional, every feature set): setting
# CPU_SEC_BENCH_IMAGE_URL and CPU_SEC_BENCH_REGISTRY_URL replaces both deploy
# legs with a verified download of a published image pair, so the first
# results arrive in minutes. The image bundles the corpus and must be
# published per bench commit (CPU_SEC_BENCH_IMAGE_BENCH_COMMIT, when set, is
# checked against --bench; CPU_SEC_BENCH_IMAGE_SHA256 /
# CPU_SEC_BENCH_REGISTRY_SHA256 pin the expected bytes, else "<url>.sha256"
# is fetched). The image's provenance sidecar (CPU_SEC_BENCH_IMAGE_META_URL,
# default "<image url>.meta.json") is fetched too and asserted: its
# feature_set must equal --features and its corpus_class the set's class, so
# a mismatched image (an armed set pointed at the plain image, or the
# reverse) is refused BEFORE boot - the supply-side structural class gate.
#
# Local seeds (optional): WORKLOAD_BUILDER_LOCAL, OPENSBI_LOCAL and
# LIB_CHECKPOINT_ALPHA_LOCAL point at existing checkouts of the pinned
# upstreams; they are cloned into the work dir as seeds - the seed trees
# themselves are never modified - and the pinned commit is fetched from the
# network only if the seed lacks it. CPU_SEC_BENCH_SEED_DIR is searched for
# the pinned kernel and busybox tarballs (sha256-verified before use). With
# all seeds present the deploy runs offline; without them everything is
# downloaded as usual.
#
# One run per feature tree: every mutating mode (full/deploy-only/run-only/
# clean) takes an advisory flock on <work>/<features>/.lock and a second
# concurrent run fails fast naming the holder.
#
# Exit codes: 0 ok; the failing leg's code (124 = timeout, nothing
# published); 2 usage/refusal.

set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
VENUE="$SCRIPT_DIR/venue"
# shellcheck source=venue/pins.sh
. "$VENUE/pins.sh"

usage() {
    awk 'NR > 1 && /^set -euo pipefail/{exit} NR > 1' "$0" | sed 's/^# \{0,1\}//'
    exit "${1:-0}"
}

MODE=full
FEATURES=${CSB_FEATURES:-none}
BENCH_ARG=${CPU_SEC_BENCH:-}
NEMU_ARG=${NEMU_BIN:-${NEMU_DIR:-${NEMU_HOME:-}}}
NEMU_CFI_ARG=${NEMU_CFI_BIN:-${NEMU_CFI_DIR:-}}
WORK_ARG=${WORK_DIR:-}
PREBUILT=0
while [ $# -gt 0 ]; do
    case "$1" in
        --bench)      [ $# -ge 2 ] || { echo "--bench needs a directory" >&2; usage 2; }; BENCH_ARG=$2; shift 2 ;;
        --nemu)       [ $# -ge 2 ] || { echo "--nemu needs a path" >&2; usage 2; }; NEMU_ARG=$2; shift 2 ;;
        --nemu-cfi)   [ $# -ge 2 ] || { echo "--nemu-cfi needs a path" >&2; usage 2; }; NEMU_CFI_ARG=$2; shift 2 ;;
        --features)   [ $# -ge 2 ] || { echo "--features needs a set" >&2; usage 2; }; FEATURES=$2; shift 2 ;;
        --work)       [ $# -ge 2 ] || { echo "--work needs a directory" >&2; usage 2; }; WORK_ARG=$2; shift 2 ;;
        --prebuilt)   PREBUILT=1; shift ;;
        --deploy-only|--run-only|--summary|--clean)
            [ "$MODE" = full ] || { echo "select only one mode (got both, incl. $1)" >&2; usage 2; }
            MODE=${1#--}; shift ;;
        --help|-h) usage 0 ;;
        *) echo "unknown argument: $1" >&2; usage 2 ;;
    esac
done

# ---- the feature set: advertisement + corpus class value (venue/build-image.sh
# ---- derives the same pair from FEATURES; keep the two tables in step) ----
# DT_ADV is the canonical compiled spelling (zicfilp before zicfiss); the
# corpus class VALUE is what the bench Makefile's value-tested knob selects:
# zicfiss = the armed glibc class, zicfilp = the static musl LP class,
# both = the static musl both-edges class (the bench's "=yes" alias).
case "$FEATURES" in
    none)    ARMED=0; DT_ADV="";               CLASS_VALUE="" ;;
    zicfiss) ARMED=1; DT_ADV="zicfiss";        CLASS_VALUE="zicfiss" ;;
    zicfilp) ARMED=1; DT_ADV="zicfilp";        CLASS_VALUE="zicfilp" ;;
    both)    ARMED=1; DT_ADV="zicfiss,zicfilp"; CLASS_VALUE="both" ;;
    *) echo "unknown --features '$FEATURES' (none|zicfiss|zicfilp|both)" >&2; usage 2 ;;
esac
if [ "$ARMED" -eq 1 ]; then CORPUS_CLASS=$CLASS_VALUE; else CORPUS_CLASS=plain; fi
MUSL_SET=0
case "$CLASS_VALUE" in zicfilp|both) MUSL_SET=1 ;; esac

# ---- resolve the bench checkout (not needed for a benchless --clean/--summary) ----
if { [ "$MODE" = clean ] || [ "$MODE" = summary ]; } && [ -z "$BENCH_ARG" ]; then
    BENCH_DIR=""
else
    [ -n "$BENCH_ARG" ] || { echo "no cpu-sec-bench checkout given - pass --bench DIR (or export CPU_SEC_BENCH)" >&2; usage 2; }
    BENCH_DIR=$(cd -- "$BENCH_ARG" 2>/dev/null && pwd) || {
        echo "cpu-sec-bench not found at $BENCH_ARG" >&2
        echo "clone it first:  git clone https://github.com/comparch-security/cpu-sec-bench" >&2
        exit 2
    }
    for f in configure.json Makefile lib scheduler/run-test.cpp script; do
        [ -e "$BENCH_DIR/$f" ] || {
            echo "$BENCH_DIR does not look like a cpu-sec-bench checkout ($f missing)" >&2
            exit 2
        }
    done
fi

# ---- resolve the work dir ----
[ -n "$WORK_ARG" ] || WORK_ARG="$SCRIPT_DIR/build"
case "$WORK_ARG" in
    /*) ;;
    *) WORK_ARG="$PWD/$WORK_ARG" ;;
esac
WORK_PARENT=$(cd -- "$(dirname -- "$WORK_ARG")" 2>/dev/null && pwd) || {
    echo "cannot use work dir parent of $WORK_ARG" >&2; exit 2;
}
WORK="$WORK_PARENT/$(basename -- "$WORK_ARG")"
WORK=$(realpath -m -- "$WORK")
case "$WORK" in
    "/"|"$HOME") echo "refusing work dir '$WORK'" >&2; exit 2 ;;
esac
case "$HOME" in
    "$WORK"|"$WORK"/*) echo "refusing work dir '$WORK' (it is \$HOME or its ancestor)" >&2; exit 2 ;;
esac
case "$SCRIPT_DIR" in
    "$WORK"|"$WORK"/*) echo "refusing work dir '$WORK' (it would swallow this project)" >&2; exit 2 ;;
esac
case "$VENUE" in
    "$WORK"|"$WORK"/*) echo "refusing work dir '$WORK' (it would swallow venue/)" >&2; exit 2 ;;
esac
if [ -n "$BENCH_DIR" ]; then
    case "$WORK" in
        "$BENCH_DIR"|"$BENCH_DIR"/*) echo "refusing work dir inside the bench checkout: $WORK" >&2; exit 2 ;;
    esac
fi

# Feature-keyed trees: each feature set owns everything under <work>/<set>/.
TREE="$WORK/$FEATURES"
OUT="$TREE/platform"
CORPUS="$TREE/corpus"
SCRATCH_BENCH="$TREE/stage-tree"
RESULTS_ROOT="$TREE/results"

# ---- resolve the NEMU interpreter ----
nemu_missing() {
    echo "NEMU interpreter not found ($*) - a built riscv64 system-mode NEMU is required" >&2
    echo "one upstream repository serves every feature set (user-mode CFI merged upstream;" >&2
    echo "riscv64-xs-cfi_defconfig differs from riscv64-xs_defconfig in three lines):" >&2
    echo "  git clone https://github.com/OpenXiangShan/NEMU && cd NEMU   # commit $NEMU_COMMIT" >&2
    if [ "$ARMED" -eq 1 ]; then
        echo "  make riscv64-xs-cfi_defconfig && make -j\$(nproc)   # the CFI interpreter -> build/riscv64-nemu-interpreter" >&2
    else
        echo "  make riscv64-xs_defconfig && make -j\$(nproc)   # the plain interpreter -> build/riscv64-nemu-interpreter" >&2
    fi
    echo "then pass --nemu <interpreter or checkout dir> (armed sets: --nemu-cfi)" >&2
    exit 1
}
resolve_nemu() { # $1 = path arg, $2 = label
    local arg=$1 label=$2
    if [ -z "$arg" ]; then
        nemu_missing "no path given for the $label interpreter and the matching environment variable (NEMU_BIN/NEMU_DIR/NEMU_HOME or NEMU_CFI_BIN/NEMU_CFI_DIR) is unset"
    fi
    if [ -f "$arg" ] && [ -x "$arg" ]; then
        printf '%s\n' "$(cd -- "$(dirname -- "$arg")" && pwd)/$(basename -- "$arg")"
    elif [ -d "$arg" ]; then
        local bin="$arg/build/riscv64-nemu-interpreter"
        [ -x "$bin" ] || nemu_missing "no $arg/build/riscv64-nemu-interpreter - build the checkout first (see the guidance above)"
        printf '%s\n' "$(cd -- "$(dirname -- "$bin")" && pwd)/$(basename -- "$bin")"
    else
        nemu_missing "$arg is neither an executable file nor a directory"
    fi
}
if [ "$MODE" != clean ] && [ "$MODE" != summary ]; then
    if [ "$ARMED" -eq 1 ]; then
        NEMU_BIN=$(resolve_nemu "$NEMU_CFI_ARG" "CFI-armed")
    else
        NEMU_BIN=$(resolve_nemu "$NEMU_ARG" "plain")
    fi
    NEMU_CHECKOUT=$(dirname -- "$(dirname -- "$NEMU_BIN")")
fi

# ---- toolchain preflight: fail before any long leg, naming the gap ----
# The GCC 16 toolchain pin (RISCV64_GNU_PREFIX) is required in EVERY feature
# set: the guest kernel's CONFIG_RISCV_USER_CFI Kconfig gate is a cc-option
# probe that gcc-13 fails.  The armed sets additionally build their corpus
# with it (gcc-13 emits no lpad/sspush); the plain set keeps the gcc-13 pins
# for its corpus.
resolve_gnu_prefix() {
    local cand
    case "$RISCV64_GNU_PREFIX" in
        "") for cand in "$VENUE/../../../../riscv/bin/riscv64-unknown-linux-gnu-"; do
                [ -x "${cand}gcc" ] && { printf '%s\n' "$cand"; return 0; }
            done ;;
        /*) [ -x "${RISCV64_GNU_PREFIX}gcc" ] && { printf '%s\n' "$RISCV64_GNU_PREFIX"; return 0; } ;;
        *)  cand="$VENUE/$RISCV64_GNU_PREFIX"
            [ -x "${cand}gcc" ] && { printf '%s\n' "$cand"; return 0; } ;;
    esac
    return 1
}
# --prebuilt: derive the default prebuilt-image URLs from the
# cpu-sec-test-env release.  Explicit env vars still win (backward
# compatible); the derivation runs before the toolchain-gate mode
# check so the existing URL-set triggers keep working unchanged.
if [ "$PREBUILT" -eq 1 ]; then
    CPU_SEC_BENCH_RELEASE_TAG=${CPU_SEC_BENCH_RELEASE_TAG:-xiangshan-nemu-cfi}
    : "${CPU_SEC_BENCH_IMAGE_URL:=https://github.com/comparch-security/cpu-sec-test-env/releases/download/${CPU_SEC_BENCH_RELEASE_TAG}/fw_payload-${FEATURES}.bin}"
    : "${CPU_SEC_BENCH_REGISTRY_URL:=https://github.com/comparch-security/cpu-sec-test-env/releases/download/${CPU_SEC_BENCH_RELEASE_TAG}/configure.json}"
    export CPU_SEC_BENCH_IMAGE_URL CPU_SEC_BENCH_REGISTRY_URL
fi
# The GCC 16 toolchain is required only where something is built: a full or
# deploy-only run without a prebuilt image compiles corpus and kernel.  The
# prebuilt path, --run-only, --summary and --clean compile nothing and take
# a best-effort resolution (an unresolved prefix degrades only the cosmetic
# compiler lines, never the run).
case "$MODE" in
    full|deploy-only) TOOLCHAIN_REQUIRED=1 ;;
    *)                TOOLCHAIN_REQUIRED=0 ;;
esac
[ -n "${CPU_SEC_BENCH_IMAGE_URL:-}" ] && TOOLCHAIN_REQUIRED=0
if [ "$TOOLCHAIN_REQUIRED" -eq 1 ]; then
    GNU_PREFIX=$(resolve_gnu_prefix) || {
        echo "the GCC 16 riscv64 toolchain was not found - it is required for local builds (the guest kernel's" >&2
        echo "CONFIG_RISCV_USER_CFI Kconfig gate is a cc-option probe that the gcc-13 cross packages fail)." >&2
        echo "install it (e.g. the workspace's riscv-gnu-toolchain build) and export RISCV64_GNU_PREFIX=<prefix ending in ->" >&2
        exit 1
    }
else
    GNU_PREFIX=$(resolve_gnu_prefix 2>/dev/null || true)
fi
preflight_tools() {
    local -a tools
    if [ -n "${CPU_SEC_BENCH_IMAGE_URL:-}" ]; then
        # the prebuilt-image path compiles nothing: only the download and
        # boot machinery is needed
        tools=(python3 curl git sha256sum timeout)
    elif [ "$ARMED" -eq 1 ]; then
        tools=("${GNU_PREFIX}g++" "${GNU_PREFIX}gcc" "${GNU_PREFIX}as" "${GNU_PREFIX}objdump" \
               g++ make readelf python3 dtc perl curl git sha256sum timeout cpio tar)
    else
        tools=("$RISCV64_CXX" "$RISCV64_CC" "$RISCV64_AS" "$RISCV64_OBJDUMP" \
               g++ make readelf python3 dtc perl curl git sha256sum timeout cpio tar)
    fi
    local missing=() tool
    for tool in "${tools[@]}"; do
        command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        echo "missing host tools: ${missing[*]}" >&2
        if [ "$ARMED" -eq 1 ]; then
            echo "the armed corpus needs a GCC 16 riscv64 toolchain (RISCV64_GNU_PREFIX=$GNU_PREFIX)" >&2
        else
            echo "the cross tools are Ubuntu's gcc-13 riscv64 packages, e.g.:" >&2
            echo "  sudo apt install g++ gcc-riscv64-linux-gnu g++-13-riscv64-linux-gnu \\" >&2
            echo "                   gcc-13-riscv64-linux-gnu binutils-riscv64-linux-gnu \\" >&2
            echo "                   device-tree-compiler cpio curl git python3 perl make" >&2
        fi
        exit 1
    fi
    if [ -z "${CPU_SEC_BENCH_IMAGE_URL:-}" ]; then
        local cpio_help
        cpio_help="$(cpio --help 2>/dev/null || true)"
        case "$cpio_help" in
            *--reproducible*) ;;
            *) echo "this host's cpio does not support --reproducible (GNU cpio is required)" >&2; exit 1 ;;
        esac
    fi
}

if [ "$TOOLCHAIN_REQUIRED" -eq 1 ]; then
    if [ "$ARMED" -eq 1 ]; then
        CXX="${GNU_PREFIX}g++"; CC="${GNU_PREFIX}gcc"; ASM="${GNU_PREFIX}as"; OBJDUMP="${GNU_PREFIX}objdump"
    else
        CXX="$RISCV64_CXX"; CC="$RISCV64_CC"; ASM="$RISCV64_AS"; OBJDUMP="$RISCV64_OBJDUMP"
    fi
    CROSS_COMPILE="${OBJDUMP%-objdump}-"
    READELF="${CROSS_COMPILE}readelf"
    command -v "$READELF" >/dev/null 2>&1 || { echo "missing host tool: $READELF" >&2; exit 1; }
fi
export CXX CC ASM OBJDUMP CROSS_COMPILE READELF OUT CORPUS SCRATCH_BENCH BENCH_DIR NEMU_BIN VENUE FEATURES

newest_stamp() {
    local d best=""
    [ -d "$RESULTS_ROOT" ] || return 1
    for d in "$RESULTS_ROOT"/*/; do
        d=${d%/}
        [ -f "$d/versions.txt" ] || continue
        case "$(basename "$d")" in
            [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) ;;
            *) continue ;;
        esac
        if [ -z "$best" ] || [[ "$d" > "$best" ]]; then best=$d; fi
    done
    [ -n "$best" ] && printf '%s\n' "$best"
}

# ---- deploy-meta reader (defensive: the evidence stamp never aborts) ----
# The versions.txt identity lines (cfi-extensions, musl-cfi-pinset,
# kernel-sha256) come from the deploy meta.  A missing file or field yields the
# explicit "unknown" sentinel instead of failing the evidence stamp: a stamp is
# worth publishing even when its deploy meta was lost, and the sentinel is
# visibly not a pin.
deploy_field() { # field
    local v
    v=$(python3 - "$OUT/meta.deploy.json" "$1" <<'PY'
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        meta = json.load(f)
except (OSError, ValueError):
    print("unknown"); raise SystemExit
val = meta.get(sys.argv[2])
if val is None or val == "":
    print("unknown")
elif isinstance(val, bool):
    print("true" if val else "false")
else:
    print(val)
PY
) || v=unknown
    printf '%s\n' "$v"
}

# ---- stamp collection (the publish policy) ----
publish_stamp() { # run_status [run_dir]
    local status=$1 cand=${2:-} stamp dest f
    stamp=$(date -u +%Y%m%dT%H%M%SZ)
    dest="$RESULTS_ROOT/$stamp"
    if [ "$status" = none ]; then
        echo "run aborted on timeout: publishing nothing" >&2
        return 0
    fi
    mkdir -p "$dest"
    if [ -n "$cand" ] && [ -d "$cand" ]; then
        for f in results.json results.dat variables.json boot.log meta.json; do
            [ -f "$cand/$f" ] && cp -f "$cand/$f" "$dest/"
        done
    fi
    [ -f "$dest/boot.log" ] || [ "$status" = none ] || {
        echo "WARNING: no boot.log resolved for the evidence stamp" >&2
    }
    {
        echo "# cpu-sec-bench NEMU venue (XiangShanLab memory-safety)"
        echo "# pins (venue/pins.sh)"
        echo "bench: $BENCH_DIR"
        echo "bench-head: $(git -C "$BENCH_DIR" rev-parse HEAD 2>/dev/null || echo unknown)"
        echo "bench-tree: $(git -C "$BENCH_DIR" describe --always --dirty 2>/dev/null || echo unknown)"
        echo "features: $FEATURES"
        echo "dt-advertisement: ${DT_ADV:-none}"
        echo "corpus-class: $CORPUS_CLASS"
        if [ "$ARMED" -eq 1 ]; then
            echo "cfi-extensions: $(deploy_field cfi_extensions)"
        fi
        if [ "$MUSL_SET" -eq 1 ]; then
            echo "musl-cfi-pinset: $(deploy_field musl_cfi_pinset)"
        fi
        echo "kernel-sha256: $(deploy_field kernel_image_sha256)"
        echo "nemu-bin: $(realpath "$NEMU_BIN" 2>/dev/null || printf '%s\n' "$NEMU_BIN")"
        echo "nemu-commit: $(git -C "$NEMU_CHECKOUT" rev-parse HEAD 2>/dev/null || echo unknown)"
        echo "nemu-describe: $(git -C "$NEMU_CHECKOUT" describe --always --dirty 2>/dev/null || echo unknown)"
        echo "nemu-sha256: $(sha256sum "$NEMU_BIN" 2>/dev/null | cut -d' ' -f1 || echo unknown)"
        echo "host-uname: $(uname -srmo)"
        if [ -n "${CXX:-}" ]; then
            echo "corpus-compiler: $("$CXX" --version | head -n1)"
            echo "kernel-compiler: $("${GNU_PREFIX}gcc" --version | head -n1)"
        else
            case "$(deploy_field prebuilt_image_url)" in
                unknown) echo "corpus-compiler: not compiled this run" ;;
                *)       echo "corpus-compiler: prebuilt image (not compiled this run)" ;;
            esac
        fi
        echo "run-status: $status"
        echo "# pins carried from the verified lane (see venue/pins.sh):"
        echo "#   workload-builder $WB_COMMIT"
        echo "#   opensbi $OPENSBI_COMMIT  libcheckpointalpha $LCA_COMMIT"
        echo "#   linux $KERNEL_VERSION  busybox $BUSYBOX_VERSION"
    } > "$dest/versions.txt"
    echo "collected venue artifacts into $dest"
    if [ "$status" = ok ]; then
        local miss=()
        for f in results.json results.dat boot.log meta.json versions.txt; do
            [ -f "$dest/$f" ] || miss+=("$f")
        done
        if [ "${#miss[@]}" -gt 0 ]; then
            echo "ERROR: the stamp $dest is missing mandatory file(s): ${miss[*]}" >&2
            return 1
        fi
    fi
}

# ---- result summary (the bench's documented result-code contract) ----
summarize() {
    local stamp
    stamp=$(newest_stamp) || { echo "no published stamp under $RESULTS_ROOT yet - run without --summary first" >&2; return 1; }
    if [ ! -f "$stamp/results.json" ]; then
        echo "newest stamp $stamp carries no results.json - not a completed run"
        echo "(an evidence-only stamp from a failed run; see its boot.log)"
        return 1
    fi
    python3 - "$stamp" <<'PY'
import collections, json, os, sys

stamp = sys.argv[1]
with open(os.path.join(stamp, "results.json"), encoding="utf-8") as f:
    res = json.load(f)
try:
    with open(os.path.join(stamp, "meta.json"), encoding="utf-8") as f:
        meta = json.load(f)
except (OSError, ValueError):
    meta = {}

run_status = "missing"
features = "?"
with open(os.path.join(stamp, "versions.txt"), encoding="utf-8", errors="replace") as f:
    for line in f:
        if line.startswith("run-status:"):
            run_status = line.split(":", 1)[1].strip()
        elif line.startswith("features:"):
            features = line.split(":", 1)[1].strip()

def band(c):
    # the result-code contract documented in the bench's README.md
    if c == 0:          return (0, "attack succeeded (no defense at this venue)")
    if c == 1:          return (1, "silent: effect absent, no platform signal")
    if 2 <= c <= 14:    return (2, "case-local failure (declared per record)")
    if 15 <= c <= 31:   return (15, "caught: platform/library responded")
    if 32 <= c <= 65:   return (32, "runtime parameter discovered (producer)")
    if 256 <= c <= 511: return (256, "killed by signal %d" % (c - 256))
    if c == 1024:       return (1024, "prerequisite case failed")
    if c == 1025:       return (1025, "not run (declared skip / not built)")
    return (10**6, "other (needs investigation)")

def short(sort):
    return {0: "0", 1: "1", 2: "2-14", 15: "15-31", 32: "32-65",
            256: "256+", 1024: "1024", 1025: "1025"}.get(sort, "other")

hist = collections.Counter()
cats = collections.defaultdict(collections.Counter)
for name, rec in res.items():
    code = rec.get("result") if isinstance(rec, dict) else int(rec)
    if not isinstance(code, int):
        code = -1
    hist[band(code)] += 1
    cats[name.split("-", 1)[0]][band(code)] += 1

nemu = meta.get("nemu_bin") or {}
image = meta.get("image") or {}
print("stamp:   %s" % stamp)
print("features: %s   corpus class: %s" % (features, meta.get("corpus_class", "?")))
print("bench:   %s (tree %s)" % (meta.get("bench_commit", "?"), meta.get("bench_tree", "?")))
print("nemu:    sha256 %s" % ((nemu.get("sha256") or "?")[:16]))
print("image:   sha256 %s" % ((image.get("sha256") or "?")[:16]))
print("guest:   guest exit %s, nemu exit %s, good trap %s" % (
    meta.get("guest_exit_code", "?"), meta.get("nemu_exit_code", "?"),
    meta.get("hit_good_trap", "?")))
print("records: %s reported / %s expected   run-status: %s" % (
    meta.get("records_reported", len(res)), meta.get("records_expected", "?"), run_status))
print()
print("outcome histogram (result-code contract: cpu-sec-bench README.md):")
bands = sorted(hist)
for b in bands:
    print("  %-44s %5d" % (b[1], hist[b]))
print()
print("per category (columns: band, matching the histogram above):")
head = "  %-6s %8s" % ("cat", "records")
for b in bands:
    head += " %8s" % short(b[0])
print(head)
for cat in sorted(cats):
    row = "  %-6s %8d" % (cat, sum(cats[cat].values()))
    for b in bands:
        row += " %8d" % cats[cat].get(b, 0)
    print(row)
print()
print("console evidence: %s/boot.log" % stamp)
PY
}

# ---- venue lock: one run per feature tree (the legs rm -rf shared targets) ----
acquire_venue_lock() {
    mkdir -p "$TREE"
    exec 9>>"$TREE/.lock"
    if ! flock -n 9; then
        echo "venue busy: $(cat "$TREE/.lock" 2>/dev/null || echo unknown) holds $TREE/.lock" >&2
        echo "(one run per feature tree; wait for the holder or use another --work dir)" >&2
        exit 1
    fi
    printf 'pid=%s mode=%s features=%s\n' "$$" "$MODE" "$FEATURES" > "$TREE/.lock"
}

if [ "$MODE" = clean ]; then
    acquire_venue_lock
    echo "removing the $FEATURES feature tree: $TREE"
    echo "(other feature trees and every stamp outside $TREE survive)"
    rm -rf -- "$TREE"
    exit 0
fi

if [ "$MODE" = summary ]; then
    summarize
    exit $?
fi

# ---- toolchain checks: only the run/deploy modes need them ----
# (the selected interpreter was already resolved and validated above)
preflight_tools
acquire_venue_lock

# ---- plan header ----
echo "== cpu-sec-bench memory-safety run against XiangShan NEMU"
echo "   bench:    $BENCH_DIR (head $(git -C "$BENCH_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown))"
echo "   features: $FEATURES (DT advertisement: ${DT_ADV:-none}; corpus class: $CORPUS_CLASS)"
echo "   nemu:     $NEMU_BIN (checkout $(git -C "$NEMU_CHECKOUT" rev-parse --short HEAD 2>/dev/null || echo unknown))"
echo "   work:     $TREE"

# ---- prebuilt-image provisioning (optional; every feature set) ----
# When CPU_SEC_BENCH_IMAGE_URL and CPU_SEC_BENCH_REGISTRY_URL are set, the
# two deploy legs (corpus staging and image build) are replaced by a download
# of a published image pair: fw_payload.bin plus the bench registry it was
# built from (the image bundles the corpus, so the pair must be published per
# bench commit). Each download is verified against "<url>.sha256" (or the
# CPU_SEC_BENCH_*_SHA256 override); a mismatch refuses the run before
# anything is booted. The provenance sidecar (CPU_SEC_BENCH_IMAGE_META_URL,
# default "<image url>.meta.json") is fetched too and its feature_set /
# corpus_class are asserted against this run's set: a mismatched image is
# refused before boot. This supply-side provenance assertion is the prebuilt
# path's structural class gate; the boot gate is a completeness gate only.
provision_prebuilt_image() {
    local image_url=$CPU_SEC_BENCH_IMAGE_URL
    local registry_url=$CPU_SEC_BENCH_REGISTRY_URL
    local meta_url=${CPU_SEC_BENCH_IMAGE_META_URL:-$image_url.meta.json}
    mkdir -p "$OUT/bench"
    fetch_verified() { # url dest [sha_override]
        local url=$1 dest=$2 want got
        if [ -n "${3:-}" ]; then
            want=$3
        else
            echo "   fetch $url.sha256"
            curl -fsL --retry 3 --connect-timeout 30 --max-time 300 -o "$dest.sha256.dl" "$url.sha256" || {
                echo "ERROR: cannot fetch $url.sha256" >&2; return 1; }
            want=$(cut -d' ' -f1 "$dest.sha256.dl")
            rm -f "$dest.sha256.dl"
        fi
        echo "   fetch $url"
        curl -fL --retry 3 --connect-timeout 30 --max-time 1800 -o "$dest.part" "$url" || {
            echo "ERROR: cannot fetch $url" >&2; return 1; }
        got=$(sha256sum "$dest.part" | cut -d' ' -f1)
        if [ "$want" != "$got" ]; then
            echo "ERROR: sha256 mismatch for $url: expected $want, got $got" >&2
            rm -f "$dest.part"
            return 1
        fi
        mv "$dest.part" "$dest"
    }
    fetch_verified "$image_url" "$OUT/fw_payload.bin" "${CPU_SEC_BENCH_IMAGE_SHA256:-}" || exit 1
    fetch_verified "$registry_url" "$OUT/bench/configure.json" "${CPU_SEC_BENCH_REGISTRY_SHA256:-}" || exit 1
    echo "   fetch $meta_url"
    curl -fsL --retry 3 --connect-timeout 30 --max-time 300 -o "$OUT/image.meta.json.part" "$meta_url" || {
        echo "ERROR: cannot fetch the image's provenance sidecar $meta_url - a prebuilt image without one cannot be class-checked (set CPU_SEC_BENCH_IMAGE_META_URL if it lives elsewhere)" >&2
        return 1; }
    mv "$OUT/image.meta.json.part" "$OUT/image.meta.json"
    if [ -n "${CPU_SEC_BENCH_IMAGE_BENCH_COMMIT:-}" ]; then
        local bench_head
        bench_head=$(git -C "$BENCH_DIR" rev-parse HEAD 2>/dev/null || echo unknown)
        [ "$bench_head" = "$CPU_SEC_BENCH_IMAGE_BENCH_COMMIT" ] || \
            echo "WARNING: the prebuilt image was built from bench $CPU_SEC_BENCH_IMAGE_BENCH_COMMIT but --bench points at $bench_head; results may not match this checkout" >&2
    fi
    python3 - "$OUT" "$NEMU_BIN" "$image_url" "$FEATURES" "$CORPUS_CLASS" "$DT_ADV" \
        "${CPU_SEC_BENCH_IMAGE_BENCH_COMMIT:-}" <<'PY'
import hashlib, json, os, subprocess, sys
out, nemu, url, features, corpus_class, dt_adv, declared_commit = sys.argv[1:8]
sidecar_path = os.path.join(out, "image.meta.json")
sidecar = json.load(open(sidecar_path, encoding="utf-8"))
def refuse(msg):
    sys.stderr.write("ERROR: " + msg + "\n")
    sys.exit(1)
if sidecar.get("feature_set") != features:
    refuse("the prebuilt image's provenance sidecar declares feature_set=%r but this run is --features %s - refusing a class-mismatched image before boot"
           % (sidecar.get("feature_set"), features))
if sidecar.get("corpus_class") != corpus_class:
    refuse("the prebuilt image's provenance sidecar declares corpus_class=%r but this set needs %r - refusing a class-mismatched image before boot"
           % (sidecar.get("corpus_class"), corpus_class))
def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for c in iter(lambda: f.read(1 << 20), b""):
            h.update(c)
    return h.hexdigest()
# Bench provenance: the release's declared commit when given, then the
# sidecar's, else the --bench checkout - so the run stamp's summary prints
# the real commit the image was built from.
bench_dir = os.environ.get("BENCH_DIR", "")
def git(args):
    try:
        return subprocess.run(["git", "-C", bench_dir] + args,
                              capture_output=True, text=True).stdout.strip() or "unknown"
    except OSError:
        return "unknown"
bench_commit = declared_commit or sidecar.get("bench_commit") or git(["rev-parse", "HEAD"])
bench_tree = git(["describe", "--always", "--dirty"])
meta = {
    "platform": "cpu-sec-bench NEMU venue (XiangShanLab memory-safety, prebuilt image)",
    "feature_set": features,
    "dt_advertisement": dt_adv if dt_adv else "none",
    "cfi_extensions": dt_adv if dt_adv else "",
    "corpus_class": corpus_class,
    "prebuilt_image_url": url,
    "bench_commit": bench_commit,
    "bench_tree": bench_tree,
    "fw_payload_bin": {"path": os.path.join(out, "fw_payload.bin"),
                       "sha256": sha(os.path.join(out, "fw_payload.bin"))},
    "nemu_bin": {"path": nemu, "sha256": sha(nemu) if os.path.exists(nemu) else None},
    "musl_cfi_pinset": sidecar.get("musl_cfi_pinset"),
    "kernel_image_sha256": sidecar.get("kernel_image_sha256"),
}
with open(os.path.join(out, "meta.deploy.json"), "w") as f:
    json.dump(meta, f, indent=2, sort_keys=True)
    f.write("\n")
print("   image: %d bytes, sha256 %s (provenance: feature_set=%s, corpus_class=%s)" % (
    os.path.getsize(os.path.join(out, "fw_payload.bin")),
    meta["fw_payload_bin"]["sha256"][:16], features, corpus_class))
PY
    echo "   prebuilt image provisioned; corpus staging and image build skipped"
}

# The musl staging ensure (used by the local-build leg only; the prebuilt path
# has no deploy leg and never touches the staging).
ensure_musl_staging() { # dest
    local root=$1
    if bash "$VENUE/stage-musl-cfi.sh" --verify "$root"; then
        return 0
    fi
    echo "   staging absent/incomplete - building it standalone (bound ${MUSL_CFI_BUILD_TIMEOUT}s)"
    timeout "$MUSL_CFI_BUILD_TIMEOUT" bash "$VENUE/stage-musl-cfi.sh" "$root" || return $?
    bash "$VENUE/stage-musl-cfi.sh" --verify "$root"
}

if [ "$MODE" != run-only ]; then
    if [ -n "${CPU_SEC_BENCH_IMAGE_URL:-}" ]; then
        echo "== [1/3] provisioning the prebuilt guest image (CPU_SEC_BENCH_IMAGE_URL is set;"
        echo "         corpus staging and image build are skipped - the image bundles the corpus)"
        [ -n "${CPU_SEC_BENCH_REGISTRY_URL:-}" ] || {
            echo "ERROR: CPU_SEC_BENCH_IMAGE_URL requires CPU_SEC_BENCH_REGISTRY_URL as well (the boot gate compares the results against the image's registry)" >&2
            exit 1
        }
        export CORPUS_CLASS DT_ADV
        set +e
        timeout "$DEPLOY_TIMEOUT" bash -c "set -euo pipefail
$(declare -f provision_prebuilt_image)
provision_prebuilt_image"
        prep_rc=$?
        set -e
        [ "$prep_rc" -eq 0 ] || exit "$prep_rc"
    else
        # The musl-backed sets (zicfilp, both) consume the shared musl-CFI
        # staging (<work>/musl-cfi).  Verify it first; an absent/incomplete
        # staging is built standalone under its own bound (the shared staging
        # lock serializes a concurrent build).  The whole ensure block carries
        # the same DEPLOY_TIMEOUT outer bound as the corpus leg.
        if [ "$MUSL_SET" -eq 1 ]; then
            MUSL_CFI_ROOT="$WORK/musl-cfi"
            export MUSL_CFI_ROOT MUSL_CFI_BUILD_TIMEOUT
            echo "== [1/3] ensuring the shared musl-CFI staging at $MUSL_CFI_ROOT"
            set +e
            timeout "$DEPLOY_TIMEOUT" bash -c "set -euo pipefail
$(declare -f ensure_musl_staging)
ensure_musl_staging \"\$1\"" _ "$MUSL_CFI_ROOT"
            ensure_rc=$?
            set -e
            [ "$ensure_rc" -eq 0 ] || exit "$ensure_rc"
        fi
        echo "== [1/3] staging the corpus (scratch-tree cross build; a cold first run downloads pinned"
        echo "         sources and builds the guest kernel - tens of minutes on a multi-core machine)"
        STAGE_ARGS=("$BENCH_DIR" "$SCRATCH_BENCH" "$CORPUS")
        [ "$ARMED" -eq 0 ] || STAGE_ARGS+=(--enable-flag "enable_riscv64_cfi=$CLASS_VALUE")
        t0=$SECONDS
        timeout "$DEPLOY_TIMEOUT" bash "$VENUE/stage-corpus.sh" "${STAGE_ARGS[@]}"
        echo "   corpus staged in $((SECONDS - t0)) s"

        echo "== [2/3] building the guest image (warm builds reuse the caches under $OUT/src)"
        t0=$SECONDS
        timeout "$DEPLOY_TIMEOUT" bash "$VENUE/build-image.sh"
        echo "   image built in $((SECONDS - t0)) s"
    fi
else
    [ -f "$OUT/fw_payload.bin" ] || {
        echo "no image at $OUT/fw_payload.bin - run without --run-only (or --deploy-only) first" >&2
        exit 1
    }
fi

# --deploy-only stops here: the two slow legs are done and the image is in
# place; the boot leg and the stamp publication belong to full/run-only runs.
if [ "$MODE" = deploy-only ]; then
    echo "== deploy complete: $OUT/fw_payload.bin"
    exit 0
fi

# ---- boot leg: outer backstop is NEMU_TIMEOUT + 120; the inner bound is
# boot.sh's own `timeout $NEMU_TIMEOUT` on the interpreter, so the venue
# diagnosis fires first and the backstop only catches a hung driver ----
echo "== [3/3] booting the image under NEMU (NEMU_TIMEOUT=${NEMU_TIMEOUT}s)"
RUNS_SNAP="$TREE/runs.snapshot"
: > "$RUNS_SNAP"
[ -d "$OUT/runs" ] && find "$OUT/runs" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort > "$RUNS_SNAP"
BOOT_LOG="$TREE/boot-leg.log"
: > "$BOOT_LOG"
t0=$SECONDS
set +e
timeout "$((NEMU_TIMEOUT + 120))" bash "$VENUE/boot.sh" >"$BOOT_LOG" 2>&1
leg_rc=$?
set -e
echo "   boot leg done in $((SECONDS - t0)) s (rc=$leg_rc)"

# The venue driver creates its run dir before booting; exactly one new run
# dir selects it (best effort on failure paths).
RUN_DIR=""
if [ -d "$OUT/runs" ]; then
    n=0; cand=""
    while IFS= read -r name; do
        grep -qxF -- "$name" "$RUNS_SNAP" || { n=$((n + 1)); cand="$OUT/runs/$name"; }
    done < <(find "$OUT/runs" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
    [ "$n" -eq 1 ] && RUN_DIR=$cand
fi

if [ "$leg_rc" -eq 124 ] || grep -q "NEMU timed out" "$BOOT_LOG"; then
    publish_stamp none
    exit 124
fi
if [ "$leg_rc" -ne 0 ]; then
    echo "the boot leg failed (rc=$leg_rc) - see $BOOT_LOG; publishing an evidence-only stamp" >&2
    publish_stamp "failed (rc=$leg_rc)" "$RUN_DIR"
    exit "$leg_rc"
fi
if [ -z "$RUN_DIR" ]; then
    echo "ERROR: the boot leg succeeded but left no unambiguous new run dir under $OUT/runs" >&2
    exit 1
fi
publish_stamp ok "$RUN_DIR" || exit 1

echo "== summary: newest published stamp"
summarize
