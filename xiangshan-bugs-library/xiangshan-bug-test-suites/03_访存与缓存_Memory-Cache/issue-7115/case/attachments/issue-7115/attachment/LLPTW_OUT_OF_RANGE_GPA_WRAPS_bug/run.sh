#!/bin/sh
# run.sh <XiangShan checkout with build/emu and ready-to-run/riscv64-nemu-interpreter-so>
# Assembles h5_l1hit.S three times (GVMA_FULL = 0, 1, 2) and runs each image on the difftest emulator against NEMU.
#   h5_0: after hgatp Bare -> Sv39x4, hfence.gvma for one unrelated guest page   -> the run under test
#   h5_1: hfence.gvma x0, x0                                                     -> control
#   h5_2: hfence.gvma x0, t0 (all addresses of VMID 0)                           -> control
# Reproduced = h5_0 ends in a difftest mismatch on a1 (NEMU 0x0, DUT 0x5a5a5a5a5a5a5a5a: the HLV.D returned data where
# NEMU takes a load guest-page fault) and both controls end in a good trap with a0 = 0.
# Compiler: ${RISCV_PREFIX:-riscv64-unknown-elf-}gcc and objcopy. If the compiler is not found the images in prebuilt/
# are used (the same three images, built with riscv64-unknown-elf-gcc 15.1.0).
# Output under ./run/ (images and one emulator log per run; the two local paths in the logs are replaced by placeholders).
H=$(cd "$(dirname "$0")" && pwd)
XS=$1
[ -n "$XS" ] && [ -x "$XS/build/emu" ] && [ -r "$XS/ready-to-run/riscv64-nemu-interpreter-so" ] || {
  echo "usage: run.sh <XiangShan checkout with build/emu and ready-to-run/riscv64-nemu-interpreter-so>"; exit 2; }
XS=$(cd "$XS" && pwd)
EMU=$XS/build/emu; SO=$XS/ready-to-run/riscv64-nemu-interpreter-so
PFX=${RISCV_PREFIX:-riscv64-unknown-elf-}
R=$H/run; mkdir -p "$R"
if command -v "${PFX}gcc" > /dev/null 2>&1; then
  for v in 0 1 2; do
    "${PFX}gcc" -march=rv64gc -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -static -Wl,--no-relax \
      -Wl,--build-id=none -I"$H" -T "$H/link.ld" -DGVMA_FULL=$v -o "$R/h5_$v.elf" "$H/h5_l1hit.S" &&
    "${PFX}objcopy" -O binary "$R/h5_$v.elf" "$R/h5_$v.bin" || { echo "build of h5_$v failed"; exit 2; }
  done
  echo "images: assembled with $("${PFX}gcc" --version | head -n 1)"
else
  for v in 0 1 2; do cp "$H/prebuilt/h5_$v.bin" "$R/h5_$v.bin" || exit 2; done
  echo "images: ${PFX}gcc not found, using prebuilt/h5_?.bin"
fi
bad=0; good=0; other=0; sha=
one() { # one <variant> <text>
  v=$1; L=$R/h5_$v.emu.log
  ( cd "$R" && timeout ${TMO:-600} "$EMU" -i "$R/h5_$v.bin" --diff "$SO" -C 300000 --dump-commit-trace 2> /dev/null ) |
    sed -e 's/\x1b\[[0-9;]*m//g' -e "s|$XS|<XiangShan checkout>|g" -e "s|$H|<this folder>|g" > "$L"
  [ -z "$sha" ] && sha=$(sed -n "s/.*Commit SHA is: *//p" "$L" | head -n 1)
  a1=$(sed -n 's/^ *a1 different at pc = [0-9a-fx]*, right = \(0x[0-9a-f]*\), wrong = \(0x[0-9a-f]*\).*/NEMU \1, DUT \2/p' "$L" | head -n 1)
  mc=$(sed -n 's/^ *mcause different at pc = [0-9a-fx]*, right = 0x0*\([0-9a-f]*\), wrong = 0x0*\([0-9a-f]*\).*/NEMU 0x\1, DUT 0x\2/p' "$L" | head -n 1)
  a0=$(grep -o 'commit pc [0-9a-f]* inst [0-9a-f]* wen 1 dst 10 data [0-9a-f]*' "$L" | tail -n 1 | sed 's/.* data 0*\([0-9a-f]\)/\1/')
  if grep -q ' different at pc = ' "$L"; then
    case "$a1" in
      *"DUT 0x5a5a5a5a5a5a5a5a") r="DIFF_MISMATCH  a1: $a1; mcause: ${mc:-same}  (load returned data, no guest-page fault)"; bad=$((bad+1)); st=bad ;;
      *) r="DIFF_MISMATCH  $(grep -m1 ' different at pc = ' "$L" | sed 's/^ *//')"; other=$((other+1)); st=other ;;
    esac
  elif grep -q 'HIT GOOD TRAP' "$L" && [ "$a0" = 0 ]; then r="GOOD_TRAP  a0 = 0 (two traps, causes 13 and 21, as NEMU)"; good=$((good+1)); st=good
  elif grep -q 'HIT GOOD TRAP' "$L"; then r="BAD_TRAP  a0 = 0x${a0:-?} at the trap instruction"; other=$((other+1)); st=other
  else r="OTHER  $(grep -m1 -E 'No instruction|EXCEEDING|Assertion|ABORT' "$L" | sed 's/^ *//' | cut -c1-120)"; other=$((other+1)); st=other; fi
  eval "st_$v=$st"
  printf 'h5_%s  %-52s %s\n' "$v" "$2" "$r"
}
one 0 "hfence.gvma for one unrelated guest page"
one 1 "hfence.gvma x0, x0 (control)"
one 2 "hfence.gvma x0, t0, VMID 0 (control)"
echo "emulator commit: ${sha:-not printed}"
if [ "$st_0" = bad ] && [ "$st_1" = good ] && [ "$st_2" = good ]; then
  echo "RESULT: BUG REPRODUCED (h5_0: HLV.D returned 0x5a5a5a5a5a5a5a5a where NEMU takes a guest-page fault; both full-fence controls end in a good trap)"
elif [ "$st_0" = good ] && [ "$st_1" = good ] && [ "$st_2" = good ]; then
  echo "RESULT: NOT REPRODUCED (all three runs end in a good trap)"
elif [ "$st_0" = bad ]; then
  echo "RESULT: INCONCLUSIVE (h5_0 shows the wrong value, but the controls do not both end in a good trap; expected on a checkout without the HFENCE.GVMA change of PR #6082)"
else
  echo "RESULT: INCONCLUSIVE (wrong value: $bad, good trap: $good, other: $other; see run/h5_?.emu.log)"
fi
