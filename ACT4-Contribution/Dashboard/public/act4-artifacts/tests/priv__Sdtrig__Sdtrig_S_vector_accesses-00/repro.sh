#!/usr/bin/env bash
# Reproduce ACT4 case: priv/Sdtrig/Sdtrig_S_vector_accesses-00
# ACT4 upstream commit: 5cea4c08876c1844c827a878987c8d2f8b8cd305 (official act4)
# emu: b9764a813920b83b3e93794ea1b592835b3adad9 / sha256 85216a7841cf338dae924cb8b4ae29ba16c1e5b66648da64c9757cd86635c77a
set -euo pipefail
ROOT="${ACT4_XS_ROOT:-$HOME/act4-xs}"
REV="5cea4c08876c1844c827a878987c8d2f8b8cd305"
ELF="$ROOT/generated/act4-${REV}/xiangshan-kmhv2/elfs/priv/Sdtrig/Sdtrig_S_vector_accesses-00.elf"
if [ ! -f "$ELF" ]; then echo "missing ELF: $ELF" >&2; exit 1; fi
EXPECTED_SHA256="376dbdffa1b74b998bed369b948fbf1553fb85266ee29274c958374f83819aec"
ACTUAL_SHA256="$(sha256sum "$ELF" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]; then echo "ELF sha256 mismatch: $ACTUAL_SHA256" >&2; exit 1; fi

# 1) Reproduce with difftest enabled (default campaign command; failed/error is expected for this case)
"$ROOT/bin/emu" -i "$ELF" --diff "$ROOT/bin/riscv64-nemu-interpreter-so" -C 20000000

# 2) Optional: run self-check without difftest
# "$ROOT/bin/emu" -i "$ELF" --no-diff -C 20000000

# 3) Optional: recapture FST waveform for Sdtrig_S_vector_accesses-00 (~208s on capture host)
# "$ROOT/bin/emu" -i "$ELF" --diff "$ROOT/bin/riscv64-nemu-interpreter-so" -C 21014 -b 18004 -e 21004 \
#   --dump-wave-full --wave-path=/tmp/act4-wave-Sdtrig_S_vector_accesses-00.fst

# Official Spike reference result is recorded in the dashboard detail; official
# Spike config ELFs were rebuilt separately because this ELF uses the XiangShan ACT4 env.
