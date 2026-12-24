#!/usr/bin/env bash
# Rebuild {bin,elf,disasm} for the four issue-7029 images from src/*.s.
# BIN uses the upstream clang-19 + llvm-objcopy-19 .text.init extraction so it
# can be checked byte-for-byte against the issue's SHA256SUMS. ELF is
# reconstructed by linking the same object with link.ld at 0x80000000.
set -euo pipefail

src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out_dir="${1:?usage: build.sh <output-dir>}"
clang_bin="${CLANG:-clang-19}"
llvm_objcopy="${LLVM_OBJCOPY:-llvm-objcopy-19}"
llvm_objdump="${LLVM_OBJDUMP:-llvm-objdump-19}"
link_driver="${RISCV_LD_DRIVER:-riscv64-unknown-elf-gcc}"

mkdir -p "${out_dir}"/{bin,elf,disasm}
out_dir="$(cd "${out_dir}" && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "${tmp_dir}"' EXIT

build_one() {
  local stem="$1" src="$2"
  local obj="${tmp_dir}/${stem}.o"
  "${clang_bin}" --target=riscv64-unknown-elf -march=rv64gc -mabi=lp64d -mno-relax \
    -x assembler-with-cpp -c "${src_dir}/${src}" -o "${obj}"
  "${llvm_objcopy}" -O binary --only-section=.text.init "${obj}" "${out_dir}/bin/${stem}.bin"
  "${link_driver}" -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -no-pie \
    -T "${src_dir}/link.ld" "${obj}" -o "${out_dir}/elf/${stem}.elf"
  (cd "${out_dir}/elf" && "${llvm_objdump}" -d "${stem}.elf" > "../disasm/${stem}.disasm")
}

build_one repro-fill71         repro-fill71.s
build_one control-fill70       control-fill70.s
build_one repro-2core-fill71   repro-2core-fill71.s
build_one control-2core-fill70 control-2core-fill70.s
