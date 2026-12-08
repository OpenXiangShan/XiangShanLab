#!/usr/bin/env bash
# 编译一个测试用例。
#
# usage: tool/build_one.sh <case-dir> [<name>]
#
# 支持两种布局：
#   本仓库：<case-dir>/testcase/<name>.S，common.inc 与 link.ld 也在 testcase/
#   旧布局：<case-dir>/<name>.S，头文件与 link.ld 在 <case-dir>/../_harness/
#
# 不给 <name> 时取 testcase/（或 case-dir/）下唯一的 .S 文件名。
# 输出写到源码同目录：<name>.elf、<name>.bin、<name>.disasm.txt。
set -euo pipefail

d=$1
if [ -d "$d/testcase" ]; then
    tc=$d/testcase
    inc=$tc
    ld=$tc/link.ld
else
    tc=$d
    root=$(cd "$(dirname "$0")/.." && pwd)
    inc=$root/_harness
    ld=$inc/link.ld
fi

if [ $# -ge 2 ]; then
    name=$2
else
    src=$(find "$tc" -maxdepth 1 -name '*.S' | sort | head -1)
    [ -n "$src" ] || { echo "no .S under $tc" >&2; exit 1; }
    name=$(basename "$src" .S)
fi

src=$tc/$name.S
[ -f "$src" ] || { echo "missing $src" >&2; exit 1; }
[ -f "$ld" ] || { echo "missing $ld" >&2; exit 1; }

# 裸机交叉工具链默认用 riscv64-unknown-elf-*。它不一定在 PATH 中：
# 可用 RISCV_TOOLCHAIN_BIN 指向工具链的 bin/，或直接设置 GCC/OBJCOPY/OBJDUMP。
if [ -n "${RISCV_TOOLCHAIN_BIN:-}" ]; then
    PATH=$RISCV_TOOLCHAIN_BIN:$PATH
    export PATH
fi

GCC=${GCC:-riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-riscv64-unknown-elf-objcopy}
OBJDUMP=${OBJDUMP:-riscv64-unknown-elf-objdump}

for tool in "$GCC" "$OBJCOPY" "$OBJDUMP"; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "missing $tool" >&2
        echo "add the RISC-V bare-metal toolchain to PATH, or set" >&2
        echo "RISCV_TOOLCHAIN_BIN=/path/to/toolchain/bin" >&2
        exit 1
    }
done

$GCC -nostdlib -nostartfiles -T "$ld" -I "$inc" \
     -march=rv64gcv -mabi=lp64d -fno-pie -no-pie -mcmodel=medany -O2 \
     -o "$tc/$name.elf" "$src"
$OBJCOPY -O binary "$tc/$name.elf" "$tc/$name.bin"
$OBJDUMP -d "$tc/$name.elf" > "$tc/$name.disasm.txt"
echo "built $tc/$name.{elf,bin,disasm.txt}"
