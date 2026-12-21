#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
EMU=${EMU:?set EMU to the emulator executable}
EMU=$(realpath "$EMU")
OUT=$(realpath -m "${OUT:-"$SCRIPT_DIR/out"}")
LOG_DIR=${LOG_DIR:-"$OUT/logs"}
MAX_CYCLES=${MAX_CYCLES:-200000}
suite=${1:-replay}

positive="03 06 09 0c 0f 12 15 18 1b 1e 21 24 27 2a 2d 30"
negative="ff fe fd fc fb fa f9 f8 f7 f6 f5 f4 f3 f2 f1 f0"
declare -A EXPECTED=(
  [vmacc-gap64]=$positive
  [vmadd-gap64]=$positive
  [vnmsac-gap64]=$negative
  [vnmsub-gap64]=$negative
  [vmacc-gap0]=$positive
  [vmacc-ta-vl1]="03"
  [vmacc-tu-vl1]="03"
  [vmacc-tu-full]=$positive
  [vmacc-late-vl]=$positive
  [vmul-gap64]="02 04 06 08 0a 0c 0e 10 12 14 16 18 1a 1c 1e 20"
)

if [[ ! -x "$EMU" ]]; then
  printf 'emulator is not executable: %s\n' "$EMU" >&2
  exit 2
fi
mkdir -p "$LOG_DIR"

case $suite in
  replay)
    make -C "$SCRIPT_DIR" OUT="$OUT" all
    workloads=$OUT
    cases=(vmacc-gap64 vmadd-gap64 vnmsac-gap64 vnmsub-gap64
           vmacc-gap0 vmacc-ta-vl1 vmacc-tu-vl1 vmacc-tu-full vmacc-late-vl
           vmul-gap64)
    ;;
  sweep)
    make -C "$SCRIPT_DIR" OUT="$OUT" sweep
    workloads=$OUT
    cases=()
    for gap in 0 1 2 4 8 12 16 20 24 28 32 36 40 41 42 43 44 45 46 47 48 56 64; do
      cases+=("vmacc-gap$gap")
      EXPECTED[vmacc-gap$gap]=$positive
    done
    ;;
  original)
    workloads=$(realpath "${2:?pass the extracted xs_vmacc directory}")
    cases=(
      t2_vmacc_vl1 t3_vmacc_full t7_vmacc_full_vset t8_vmacc_vl1_gap
      t10_vmadd_vset t11_vnmsac_vset t12_vnmsub_vset
      t28_vmacc_vl1_gap16 t28_vmacc_vl1_gap32 t29_vmacc_full_nops64_novset
      t30_vmacc_full_gap64 t31_vmacc_vl1_vset_early
      t32_vmadd_gap64 t33_vnmsac_gap64 t34_vnmsub_gap64
    )
    for case_name in "${cases[@]}"; do
      case "$case_name" in
        t2_vmacc_vl1|t8_*|t28_*|t31_*) EXPECTED[$case_name]="01" ;;
        t11_*|t12_*|t33_*|t34_*) EXPECTED[$case_name]=$negative ;;
        *) EXPECTED[$case_name]=$positive ;;
      esac
    done
    ;;
  *)
    printf 'usage: %s [replay|sweep|original <xs_vmacc-dir>]\n' "$0" >&2
    exit 2
    ;;
esac

failures=0
for case_name in "${cases[@]}"; do
  elf="$workloads/$case_name.elf"
  if [[ ! -f "$elf" ]]; then
    printf 'missing ELF: %s\n' "$elf" >&2
    exit 2
  fi
  log="$LOG_DIR/$case_name.log"
  run_status=0
  "$EMU" -i "$elf" --no-diff -C "$MAX_CYCLES" >"$log" 2>&1 || run_status=$?
  actual=$(sed -n 's/^RESULT: //p' "$log" | tr -d '\r')
  expected=${EXPECTED[$case_name]}
  if [[ "$suite" == original && "$expected" == '01' &&
        "$actual" =~ ^[[:xdigit:]]{2}(\ [[:xdigit:]]{2}){15}$ ]]; then
    # The attachment stores all 16 lanes, including agnostic tails.
    actual=${actual%% *}
  fi

  if [[ $run_status -eq 0 && "$actual" == "$expected" ]] && ! grep -q 'MCAUSE:' "$log"; then
    printf 'PASS %-30s %s\n' "$case_name" "$actual"
  else
    printf 'FAIL %-30s actual=[%s] expected=[%s] emu-exit=%s\n' \
      "$case_name" "$actual" "$expected" "$run_status"
    failures=$((failures + 1))
  fi
done

if (( failures != 0 )); then
  printf '%s/%s cases failed\n' "$failures" "${#cases[@]}"
  exit 1
fi

printf 'all %s cases passed\n' "${#cases[@]}"
