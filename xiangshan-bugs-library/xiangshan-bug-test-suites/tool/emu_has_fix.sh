#!/usr/bin/env bash
# List already-built per-PR emulators whose RTL baseline already contains a fix.
# usage: tool/emu_has_fix.sh <fix-sha> [repo] [manifest]
#   repo      default: ~/xs_build/ws0 (any XiangShan worktree with full history)
#   manifest  must be supplied as the 3rd arg or via MANIFEST=<path>
# Prints "<baseline-sha>  <emu-path>" for each match.  These emus make good
# "fixed side" cross-checks: the same repro program should PASS on them.
set -uo pipefail
FIX=$1
REPO=${2:-$HOME/xs_build/ws0}
MANIFEST=${3:-${MANIFEST:-}}
[ -n "$MANIFEST" ] || { echo "usage: $0 <fix-sha> [repo] <manifest.tsv>" >&2; exit 2; }
BUILD=$(cd "$(dirname "$MANIFEST")" && pwd)
[ -f "$MANIFEST" ] || { echo "no manifest: $MANIFEST" >&2; exit 2; }
awk -F'\t' 'NR>1 && $3 ~ /^[0-9a-f]{40}$/ {print $3}' "$MANIFEST" | sort -u |
while read -r sha; do
  if git -C "$REPO" -c safe.directory='*' merge-base --is-ancestor "$FIX" "$sha" 2>/dev/null; then
    [ -x "$BUILD/emu-$sha" ] && echo "$sha  $BUILD/emu-$sha"
  fi
done
