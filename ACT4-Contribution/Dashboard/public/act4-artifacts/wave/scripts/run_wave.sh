#!/bin/bash
set -u
EMU="$HOME/act4-xs/bin/emu-b9764a813920b83b3e93794ea1b592835b3adad9-85216a7841cf"
REF="$HOME/act4-xs/bin/nemu-ref-940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401-5d4cbbdaf8b9.so"
ELF="$1"
TAG="$2"
B="$3"
E="$4"
C="$5"
MODE="$6"
DIR="${ACT4_XS_WORK:-/var/tmp/${HOME##*/}/act4-xs}/wave-evidence/$TAG"
LOGS="$(realpath -m "${ACT4_XS_ROOT:-$HOME/act4-xs}")/logs"
mkdir -p "$DIR" "$LOGS" || exit 1
LOG="$LOGS/wave-${TAG##*/}.process.log"
cd "$DIR"
WAVE="$DIR/$TAG.fst"
rm -f "$WAVE" "$DIR/wave.time"
if [ "$MODE" = "diff" ]; then
  DIFF="--diff $REF"
else
  DIFF="--no-diff"
fi
START=$(date +%s)
/usr/bin/time -f "TIME elapsed=%e user=%U sys=%S maxrss=%M" "$EMU" -i "$ELF" $DIFF -C "$C" -b "$B" -e "$E" --dump-wave-full --wave-path="$WAVE" > "$LOG" 2>&1
RC=$?
END=$(date +%s)
SIZE=$(stat -c %s "$WAVE" 2>/dev/null || echo 0)
echo "RC=$RC ELAPSED=$((END-START)) WALL=$((END-START)) SIZE=$SIZE B=$B E=$E C=$C MODE=$MODE HOST=$(hostname)" > "$DIR/wave.meta"
cat "$DIR/wave.meta"
