#!/usr/bin/env bash
# Rebuild case/programs/{bin,elf,disasm}/vset_rd.* from case/programs/src/vset_rd.s.
# Compiles to an explicit object file and invokes objdump with a basename so the
# rebuilt ELF and disassembly are deterministic/byte-identical across directories.
set -euo pipefail

src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out_dir="${1:?usage: build.sh <output-dir>}"
default_toolchain_bin="${HOME}/xs_workspace/TASK/Simular/riscv-toolchain/bin"
path_toolchain_bin=""
if command -v riscv64-unknown-elf-gcc >/dev/null 2>&1; then
  path_toolchain_bin="$(dirname "$(command -v riscv64-unknown-elf-gcc)")"
fi
if [ -n "${RISCV_TOOLCHAIN_BIN:-}" ]; then
  toolchain_bin="${RISCV_TOOLCHAIN_BIN}"
elif [ -n "${path_toolchain_bin}" ] \
  && [ -x "${path_toolchain_bin}/riscv64-unknown-elf-gcc" ] \
  && [ -x "${path_toolchain_bin}/riscv64-unknown-elf-objcopy" ] \
  && [ -x "${path_toolchain_bin}/riscv64-unknown-elf-objdump" ]; then
  toolchain_bin="${path_toolchain_bin}"
else
  toolchain_bin="${default_toolchain_bin}"
fi
gcc="${toolchain_bin}/riscv64-unknown-elf-gcc"
objcopy="${toolchain_bin}/riscv64-unknown-elf-objcopy"
objdump="${toolchain_bin}/riscv64-unknown-elf-objdump"

mkdir -p "${out_dir}"
out_dir="$(cd "${out_dir}" && pwd)"
"${gcc}" -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles \
  -c "${src_dir}/vset_rd.s" -o "${out_dir}/vset_rd.o"
"${gcc}" -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles \
  -Ttext=0x80000000 "${out_dir}/vset_rd.o" -o "${out_dir}/vset_rd.elf"
"${objcopy}" -O binary "${out_dir}/vset_rd.elf" "${out_dir}/vset_rd.bin"
(cd "${out_dir}" && "${objdump}" -d vset_rd.elf > vset_rd.disasm)
