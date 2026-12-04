#!/bin/bash
# 用 remote bitbang JTAG 跑一个依赖 Debug Module 的测试程序。
#
# usage: run_jtag_test.sh <emu> <img-rel-to-testcases> <out-log> [port]
# 例：tools/run_jtag_test.sh \
#       ../../build/emu-a4f86089... \
#       PR_BUG/pr3422-debug-trap-in-dmode/pr3422_repro.bin \
#       PR_BUG/pr3422-debug-trap-in-dmode/pr3422_repro.baseline.log 23334
#
# emu 以 `--enable-jtag --remote-jtag-port <port>` 启动，客户端是
# tools/jtag_dmi_client.py。客户端 resume 后保持连接空转，直到程序 halt、
# emu 自己退出（最多 240s），然后把客户端日志和 emu 日志合并写入 out-log。
set -u
EMU="$1"; IMG="$2"; OUT="$3"; PORT="${4:-23334}"
HERE=$(cd "$(dirname "$0")" && pwd)
TC=$(cd "$HERE/.." && pwd)
CLIENT="${JTAG_CLIENT:-$HERE/jtag_dmi_client.py}"
CLIENT_ARGS="${JTAG_CLIENT_ARGS:-}"
WAIT_TRIES="${JTAG_WAIT_TRIES:-480}"   # x0.5s，等 emu 自己退出的上限
EMULOG=$(mktemp /tmp/jtag_emu.XXXXXX)
CLILOG=$(mktemp /tmp/jtag_cli.XXXXXX)

# EMU_UNBUFFERED=1 时用 stdbuf 把 emu 的 stdout 改成行缓冲：Debug Mode
# 相关的程序跑到一半会被杀掉（hart 停在 DMode 里，emu 不会自己退），
# 默认块缓冲会把 UART 输出一起丢掉。
STDBUF=""
[ "${EMU_UNBUFFERED:-0}" = "1" ] && STDBUF="stdbuf -oL"

cd "$TC" || exit 1
# shellcheck disable=SC2086
$STDBUF "$EMU" -i "$IMG" --no-diff -C 20000000 --enable-jtag --remote-jtag-port "$PORT" \
    ${EMU_EXTRA_ARGS:-} > "$EMULOG" 2>&1 &
EPID=$!

for _ in $(seq 1 100); do
    ss -ltn 2>/dev/null | grep -q ":$PORT " && break
    sleep 0.2
done
if ! ss -ltn 2>/dev/null | grep -q ":$PORT "; then
    echo "emu did not open port $PORT" > "$OUT"
    cat "$EMULOG" >> "$OUT"
    kill "$EPID" 2>/dev/null
    rm -f "$EMULOG" "$CLILOG"
    exit 1
fi
echo "=== emu: $EMU (pid $EPID, jtag port $PORT) ===" > "$OUT"

# shellcheck disable=SC2086
python3 "$CLIENT" "$PORT" $CLIENT_ARGS > "$CLILOG" 2>&1
CRC=$?

# 等 emu 自己退出（程序 halt -> good trap）；最多 240s，之后强杀
for _ in $(seq 1 "$WAIT_TRIES"); do
    kill -0 "$EPID" 2>/dev/null || break
    sleep 0.5
done
if kill -0 "$EPID" 2>/dev/null; then
    echo "=== emu still alive after wait budget, killing ===" >> "$OUT"
    kill "$EPID" 2>/dev/null
fi
wait "$EPID" 2>/dev/null
ERC=$?

{
  echo "=== client (rc=$CRC) ==="
  cat "$CLILOG"
  echo "=== emu log (exit=$ERC) ==="
  grep -a -v '^\[PERF \]' "$EMULOG"
} >> "$OUT"

rm -f "$EMULOG" "$CLILOG"
exit $CRC
