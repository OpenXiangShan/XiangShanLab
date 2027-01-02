#!/usr/bin/env bash
# Reproduce ACT4 case: priv/Ssstrict/Ssstrict_S_VectorInstr-04
# ACT4 upstream commit: 5cea4c08876c1844c827a878987c8d2f8b8cd305 (official act4)
# emu: b9764a813920b83b3e93794ea1b592835b3adad9 / sha256 85216a7841cf338dae924cb8b4ae29ba16c1e5b66648da64c9757cd86635c77a
set -euo pipefail
ROOT="${ACT4_XS_ROOT:-$HOME/act4-xs}"
REV="5cea4c08876c1844c827a878987c8d2f8b8cd305"
ELF="$ROOT/generated/act4-${REV}/xiangshan-kmhv2/elfs/priv/Ssstrict/Ssstrict_S_VectorInstr-04.elf"
if [ ! -f "$ELF" ]; then echo "missing ELF: $ELF" >&2; exit 1; fi
EXPECTED_SHA256="e16a7abf26c8bd221a52769d75757c60c9b856ba62f3065327f77bfa9dfb151d"
ACTUAL_SHA256="$(sha256sum "$ELF" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]; then echo "ELF sha256 mismatch: $ACTUAL_SHA256" >&2; exit 1; fi

# 1) Reproduce with difftest enabled (default campaign command; failed/error is expected for this case)
"$ROOT/bin/emu" -i "$ELF" --diff "$ROOT/bin/riscv64-nemu-interpreter-so" -C 20000000

# 2) Optional: run self-check without difftest
# "$ROOT/bin/emu" -i "$ELF" --no-diff -C 20000000

# 3) Optional: recapture FST waveform for Ssstrict_S_VectorInstr-04 (~266s on capture host)
# "$ROOT/bin/emu" -i "$ELF" --diff "$ROOT/bin/riscv64-nemu-interpreter-so" -C 18514 -b 15004 -e 18504 \
#   --dump-wave-full --wave-path=/tmp/act4-wave-Ssstrict_S_VectorInstr-04.fst

# Official Spike reference result is recorded in the dashboard detail; official
# Spike config ELFs were rebuilt separately because this ELF uses the XiangShan ACT4 env.
