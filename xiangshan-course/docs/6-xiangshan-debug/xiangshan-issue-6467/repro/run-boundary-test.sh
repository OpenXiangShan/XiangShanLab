#!/usr/bin/env bash
set -euo pipefail

CASE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TB_DIR="$CASE_DIR/repro/tb"
OUT_DIR="${OUT_DIR:-$(mktemp -d /tmp/issue6467-boundary.XXXXXX)}"
JOBS="${JOBS:-2}"
GCC_DIR="${GCC_DIR:-}"

command -v verilator >/dev/null || {
  echo "error: verilator is not installed" >&2
  exit 1
}

gcc_flags=()
if [[ -n "$GCC_DIR" ]]; then
  [[ -d "$GCC_DIR" ]] || { echo "error: GCC_DIR does not exist: $GCC_DIR" >&2; exit 2; }
  # Optional clang-only workaround. Ordinary g++ builds need no GCC 15 path.
  gcc_flags+=(
    -CFLAGS "--gcc-install-dir=$GCC_DIR"
    -LDFLAGS "--gcc-install-dir=$GCC_DIR"
  )
fi

run_variant() {
  local variant="$1"
  local deq_module="$TB_DIR/DeqModule.${variant}.sv"
  local build_dir="$OUT_DIR/$variant"

  mkdir -p "$build_dir"
  echo "== building $variant =="
  (
    cd "$TB_DIR"
    verilator --binary --timing --top-module tb -Wno-fatal \
      +define+SYNTHESIS -j "$JOBS" --Mdir "$build_dir/obj" \
      "${gcc_flags[@]}" \
      inactive_handlefinish_tb.sv "$deq_module" EnterSbufferQueue.sv
  ) >"$build_dir/build.log" 2>&1

  set +e
  "$build_dir/obj/Vtb" >"$build_dir/run.log" 2>&1
  local status=$?
  set -e
  cat "$build_dir/run.log"
  printf '%s exit=%s\n' "$variant" "$status"
  RETURN_STATUS="$status"
}

run_variant prefix
prefix_status="$RETURN_STATUS"
if [[ "$prefix_status" -eq 0 ]]; then
  echo "error: pre-fix RTL unexpectedly passed the dequeue-credit contract" >&2
  exit 1
fi
grep -Eq 'committed=1 inactive=1 handleFinish=1 sqDeqCnt=2 .* expected=1' "$OUT_DIR/prefix/run.log" || {
  echo "error: pre-fix log does not contain the expected double-credit witness" >&2
  exit 1
}

run_variant fixed
fixed_status="$RETURN_STATUS"
[[ "$fixed_status" -eq 0 ]] || {
  echo "error: fixed RTL failed the dequeue-credit contract" >&2
  exit 1
}
grep -q 'RTL_CASES_PASS count=8' "$OUT_DIR/fixed/run.log" || {
  echo "error: fixed RTL did not report all 8 cases passing" >&2
  exit 1
}

echo "boundary test passed: pre-fix fails, fixed passes"
echo "artifacts: $OUT_DIR"
