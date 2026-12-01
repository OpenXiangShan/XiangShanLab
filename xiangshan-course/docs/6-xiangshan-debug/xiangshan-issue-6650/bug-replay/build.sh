#!/usr/bin/env bash
set -euo pipefail

NOOP_HOME=${NOOP_HOME:?set NOOP_HOME to an XiangShan checkout}
JOBS=${JOBS:-32}
BASE_COMMIT=${BASE_COMMIT:-d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d}

actual_commit=$(git -C "$NOOP_HOME" rev-parse HEAD)
if [[ "$actual_commit" != "$BASE_COMMIT" ]]; then
  printf 'expected %s, got %s\n' "$BASE_COMMIT" "$actual_commit" >&2
  exit 2
fi

export NOOP_HOME
make -C "$NOOP_HOME" -j"$JOBS" emu \
  CONFIG=DefaultConfig \
  NUM_CORES=1 ISSUE=E.b \
  DISABLE_PERF=1 \
  DISABLE_ALWAYSDB=1 \
  EMU_THREADS=16 \
  OPT_FAST=-O3
