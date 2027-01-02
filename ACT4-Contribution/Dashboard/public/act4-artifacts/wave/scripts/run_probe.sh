#!/bin/bash
set -u
EMU="$HOME/act4-xs/bin/emu-b9764a813920b83b3e93794ea1b592835b3adad9-85216a7841cf"
REF="$HOME/act4-xs/bin/nemu-ref-940bf3a2398c1d6e3ad3fc8aaf4b8f5717b3e401-5d4cbbdaf8b9.so"
ELF="$1"
PAT="$2"
MAXC="$3"
TAG="$4"
HOST=$(hostname)
DIR="${ACT4_XS_WORK:-/var/tmp/${HOME##*/}/act4-xs}/wave-evidence/$TAG"
LOGS="$(realpath -m "${ACT4_XS_ROOT:-$HOME/act4-xs}")/logs"
mkdir -p "$DIR" "$LOGS" || exit 1
LOG="$LOGS/probe-${TAG##*/}.process.log"
cd "$DIR"
START=$(date +%s)
"$EMU" -i "$ELF" --diff "$REF" -C "$MAXC" -D 1000 --dump-commit-trace 2>&1 | \
awk -v pat="$PAT" -v out="$DIR/probe.res" -v filt="$LOG" '
BEGIN{prev=-1; matched=0}
/\[PERF \]/ { if (match($0, /time= *([0-9]+)/, m)) { t=m[1]+0; if (t!=prev) prev=t } ; next }
{ print > filt }
$0 ~ pat { print "MATCH:" $0 >> out; print "BRACKET:" prev >> out; fflush(out); matched=1; exit 0 }
END { if (!matched) { print "NO_MATCH" >> out; print "BRACKET:" prev >> out } }
'
RC=$?
END=$(date +%s)
echo "RC=$RC ELAPSED=$((END-START)) HOST=$HOST" >> "$DIR/probe.res"
exit 0
