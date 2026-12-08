#!/usr/bin/env bash
# 运行一个已编译测试（必须显式给 EMU）。
#
# usage: EMU=<emu> [LABEL=baseline|fixed] [DIFF=<nemu.so>] \
#          tool/run_one.sh <case-dir> [<name>] [max_cycles] [wave_cycles]
#
# 布局：
#   本仓库：<case-dir>/testcase/<name>.bin，日志写 <case-dir>/log/<name>.<LABEL>.log
#   旧布局：<case-dir>/<name>.bin，日志写 <case-dir>/<name>.<LABEL>.log
#
# 不给 <name> 时取 testcase/（或 case-dir/）下唯一的 .bin 文件名。
# 不设 DIFF 时用 --no-diff 跑 marker；设 DIFF 时带 --diff=<nemu.so>，
# 日志改写到 <name>.<LABEL>.difftest.log。
# wave_cycles > 0 时再跑一次，dump 最后 wave_cycles 周期的 VCD；
# 默认输出到 /tmp/wave/<name>/<name>.<LABEL>.vcd，可用 WAVE_DIR 覆盖。
set -euo pipefail
EMU=${EMU:?请显式指定目标 emu，例如 EMU=/path/to/build/emu-<SHA>}
DIFF=${DIFF:-}

d=$1
if [ -d "$d/testcase" ]; then
    tc=$d/testcase
    logdir=$d/log
    mkdir -p "$logdir"
else
    tc=$d
    logdir=$d
fi

if [ $# -ge 2 ] && [ -n "${2:-}" ]; then
    name=$2
else
    bin=$(find "$tc" -maxdepth 1 -name '*.bin' | sort | head -1)
    [ -n "$bin" ] || { echo "no .bin under $tc" >&2; exit 1; }
    name=$(basename "$bin" .bin)
fi

bin=$tc/$name.bin
[ -f "$bin" ] || { echo "missing $bin" >&2; exit 1; }

label=${LABEL:-nowave}
maxc=${3:-500000}
wc=${4:-0}

if [ -n "$DIFF" ]; then
    log=$logdir/$name.$label.difftest.log
    diff_opt=(--diff="$DIFF")
else
    log=$logdir/$name.$label.log
    diff_opt=(--no-diff)
fi

$EMU -i "$bin" "${diff_opt[@]}" -C "$maxc" --force-dump-result > "$log" 2>&1 || true
grep -aE 'different at pc|PASS|FAIL|BUG|HIT GOOD|ABORT|EXCEEDING|instrCnt|cycleCnt' "$log" | tail -10 || true

if [ "$wc" -gt 0 ]; then
    cend=$(grep -ao 'cycleCnt = [0-9,]*' "$log" | tail -1 | tr -dc '0-9')
    if [ -z "$cend" ]; then echo "no cycleCnt in $log" >&2; exit 2; fi
    b=$(( cend > wc ? cend - wc : 0 ))
    e=$(( cend + 10 ))
    wavedir=${WAVE_DIR:-/tmp/wave/$name}
    mkdir -p "$wavedir"
    vcd=$wavedir/$name.$label.vcd
    $EMU -i "$bin" --no-diff -C "$e" --dump-wave --wave-path "$vcd" -b "$b" -e "$e" \
         > "$logdir/$name.$label.wave.log" 2>&1 || true
    echo "wave: $vcd  window=[$b,$e]  size=$(du -h "$vcd" | cut -f1)"
fi
