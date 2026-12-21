#!/usr/bin/env bash
# Replay an existing simulator. This script does not build emu or NEMU.
set -euo pipefail

CASE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="${MODE:-fixed}"
ELF="${ELF:-$CASE_DIR/materials/id_0_1142.elf}"
TIMEOUT="${TIMEOUT:-600}"
MAX_CYCLES="${MAX_CYCLES:-200000}"
EXPECTED_ELF_SHA256="${EXPECTED_ELF_SHA256:-7dc8e21309f942fe39138239304affc4ce9ec95cd3f2655bd04747f72a20465c}"

case "$MODE" in
  fixed)
    default_commit=689018340eb22cb639bdfa1f83c5abb508be0df5
    default_emu_hash=8d5e8e0d984852a832add7eda9aca2ebbcfcccf830a2418e8286b6eb8288422d
    ;;
  latest)
    # Historical 2026-11-23 snapshot, NOT a floating branch-tip test.
    default_commit=9b3589414f91fc0f42c183a66921b337dd145b08
    default_emu_hash=0369e91cfae18f58f6a1b56f26e6c91aae66f4e5ba05dbaca161829eb05fe80a
    ;;
  buggy)
    default_commit=689018340eb22cb639bdfa1f83c5abb508be0df5
    default_emu_hash=
    ;;
  current)
    : "${EXPECTED_COMMIT:?MODE=current requires an explicitly recorded EXPECTED_COMMIT}"
    default_commit="$EXPECTED_COMMIT"
    default_emu_hash=
    ;;
  *) echo "usage: MODE=fixed|latest|buggy|current XS_DIR=/path/to/XiangShan bash $0" >&2; exit 2 ;;
esac

: "${XS_DIR:?Set XS_DIR to the checkout used to build the simulator (see report.md section 7)}"
EXPECTED_COMMIT="${EXPECTED_COMMIT:-$default_commit}"
EXPECTED_EMU_SHA256="${EXPECTED_EMU_SHA256:-$default_emu_hash}"
EMU="${EMU:-$XS_DIR/build/verilator-compile/emu}"
REF="${REF:-$XS_DIR/ready-to-run/riscv64-nemu-interpreter-so}"
OUT_DIR="${OUT_DIR:-$CASE_DIR/evidence/replay-$MODE-$(date +%Y%m%d-%H%M%S)}"

for tool in git sha256sum cut grep timeout; do
  command -v "$tool" >/dev/null || { echo "error: missing command: $tool" >&2; exit 2; }
done
[[ -f "$ELF" && -x "$EMU" && -f "$REF" ]] || {
  echo "error: ELF, executable EMU, or REF is missing" >&2; exit 2;
}
[[ "$(git -C "$XS_DIR" rev-parse HEAD)" == "$EXPECTED_COMMIT" ]] || {
  echo "error: source HEAD does not equal EXPECTED_COMMIT=$EXPECTED_COMMIT" >&2; exit 2;
}
RTL="$XS_DIR/build/rtl/SimTop.sv"
[[ -f "$RTL" ]] && grep -Fxq "//commit $EXPECTED_COMMIT" "$RTL" || {
  echo "error: SimTop.sv is missing or has a different embedded commit" >&2; exit 2;
}
elf_hash="$(sha256sum "$ELF" | cut -d' ' -f1)"
emu_hash="$(sha256sum "$EMU" | cut -d' ' -f1)"
[[ "$elf_hash" == "$EXPECTED_ELF_SHA256" ]] || { echo "error: ELF hash mismatch" >&2; exit 2; }
if [[ "${ALLOW_UNPINNED_EMU:-0}" != 1 ]]; then
  [[ -n "$EXPECTED_EMU_SHA256" && "$emu_hash" == "$EXPECTED_EMU_SHA256" ]] || {
    echo "error: EMU hash is absent/different; for a rebuild explicitly set ALLOW_UNPINNED_EMU=1" >&2
    exit 2
  }
fi

mkdir -p "$OUT_DIR"
{
  echo "mode=$MODE"
  echo "run_utc=$(date -u +%FT%TZ)"
  echo "xiangshan_head=$(git -C "$XS_DIR" rev-parse HEAD)"
  echo "rtl_commit=$EXPECTED_COMMIT"
  echo "allow_unpinned_emu=${ALLOW_UNPINNED_EMU:-0}"
  echo "elf=$(sha256sum "$ELF")"
  echo "emu=$(sha256sum "$EMU")"
  echo "ref=$(sha256sum "$REF")"
  echo "REF is recorded, not checked against an archived expected hash."
  echo "timeout=$TIMEOUT max_cycles=$MAX_CYCLES"
  git -C "$XS_DIR" status --short
  git -C "$XS_DIR" submodule status
} >"$OUT_DIR/versions.txt"
git -C "$XS_DIR" diff --binary HEAD >"$OUT_DIR/source-changes.patch"

set +e
timeout "$TIMEOUT" "$EMU" -C "$MAX_CYCLES" -i "$ELF" --diff "$REF" >"$OUT_DIR/run.log" 2>&1
status=$?
set -e
sq_assert=absent
store_mismatch=absent
good_trap=no
grep -Eq 'deqPtr shouldn.t exceed rdataPtr|double deq|pointer update error' "$OUT_DIR/run.log" && sq_assert=present
grep -q 'Mismatch for store commits' "$OUT_DIR/run.log" && store_mismatch=present
grep -q 'HIT GOOD TRAP' "$OUT_DIR/run.log" && good_trap=yes
{
  echo "exit=$status"
  echo "sq_assertion_candidate=$sq_assert"
  echo "store_commit_mismatch=$store_mismatch"
  echo "good_trap=$good_trap"
} | tee "$OUT_DIR/result.txt"
echo "artifacts: $OUT_DIR"

if [[ "$MODE" == buggy ]]; then
  [[ "$status" -ne 0 && "$sq_assert" == present ]] || {
    echo "result: expected pre-fix SQ assertion was not reproduced" >&2; exit 1;
  }
  echo "result: expected pre-fix failure observed; inspect identities before attributing it to #6467"
  exit 0
fi
if [[ "$sq_assert" == present || "$store_mismatch" == present ]]; then
  echo "result: failure candidate; a generic store mismatch alone does not identify #6467" >&2
  exit 1
fi
if [[ "$status" -ne 0 || "$good_trap" != yes ]]; then
  echo "result: INCOMPLETE (no #6467 candidate observed in the executed prefix, workload did not pass)" >&2
  exit 3
fi
echo "result: PASS (HIT GOOD TRAP, no SQ assertion/store mismatch observed)"
