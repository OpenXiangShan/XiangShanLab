#!/usr/bin/env bash
# Update and incrementally rebuild our own XiangShan KMHv2 emulator.
# Source: /tmp/act4-xs/src/XiangShan (symlink ~/act4-xs/src/XiangShan)
# Binary: ~/act4-xs/bin/emu-<commit>-<sha12> + symlink ~/act4-xs/bin/emu
set -euo pipefail
export PATH="~/.local/bin:~/.local/opt/graalvm-community-openjdk-21.0.2+13.1/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:${PATH:-}"

ROOT="${ACT4_XS_ROOT:-$HOME/act4-xs}"
SRC="${XIANGSHAN_SRC:-/tmp/act4-xs/src/XiangShan}"
BRANCH="${XIANGSHAN_BRANCH:-kunminghu-v2}"
CONFIG="${XIANGSHAN_CONFIG:-KunminghuV2Config}"
TRACE="${EMU_TRACE:-fst}"
JOBS="${BUILD_JOBS:-128}"
BIN_DIR="$ROOT/bin"
EMU="$BIN_DIR/emu"
META="$ROOT/emulator.json"

echo "[$(date -Is)] build start: branch=$BRANCH config=$CONFIG trace=$TRACE jobs=$JOBS"
mkdir -p "$BIN_DIR" "$(dirname "$SRC")"

if [ ! -d "$SRC/.git" ]; then
  git clone --depth 1 --branch "$BRANCH" https://github.com/OpenXiangShan/XiangShan.git "$SRC"
else
  cd "$SRC"
  git fetch --depth 1 origin "$BRANCH"
  git checkout --detach FETCH_HEAD
fi

cd "$SRC"
git submodule sync >/dev/null 2>&1 || true
make init-force

# Verilator outputs are shared across EMU_TRACE settings; regenerate them when
# the requested waveform configuration differs from the existing build.
VERILATOR_DIR="$SRC/build/verilator-compile"
if [ -f "$VERILATOR_DIR/VSimTop_classes.mk" ]; then
  WANT_TRACE=0
  WANT_FST=0
  case "$TRACE" in
    1|vcd|VCD) WANT_TRACE=1 ;;
    fst|FST) WANT_TRACE=1; WANT_FST=1 ;;
  esac
  if ! grep -q "^VM_TRACE = $WANT_TRACE$" "$VERILATOR_DIR/VSimTop_classes.mk" || \
     ! grep -q "^VM_TRACE_FST = $WANT_FST$" "$VERILATOR_DIR/VSimTop_classes.mk"; then
    echo "[$(date -Is)] waveform config changed (trace=$TRACE); regenerating Verilator outputs"
    rm -rf "$VERILATOR_DIR"
  fi
fi

NOOP_HOME="$SRC" make emu \
  CONFIG="$CONFIG" EMU_THREADS=0 EMU_TRACE="$TRACE" CXX=clang++ LINK=clang++ -j"$JOBS"

DIFFTEST_COMMIT="$(git -C "$SRC/difftest" rev-parse HEAD 2>/dev/null || true)"
READY_TO_RUN_COMMIT="$(git -C "$SRC/ready-to-run" rev-parse HEAD 2>/dev/null || true)"
NEMU_REF_COMMIT="$(grep -oE 'NEMU/commit/[0-9a-f]{40}' "$SRC/ready-to-run/README.md" 2>/dev/null | head -1 | sed 's#.*/##' || true)"
if [ -n "$NEMU_REF_COMMIT" ] && [ -x "$ROOT/build_nemu_ref.sh" ]; then
  bash "$ROOT/build_nemu_ref.sh" "$NEMU_REF_COMMIT" >> "$ROOT/build-nemu-ref.log" 2>&1
fi
NEMU_REF_SHA256="$(python3 -c "import json; print(json.load(open('$ROOT/nemu-ref.json')).get('sha256',''))" 2>/dev/null || true)"

BUILT="$SRC/build/verilator-compile/emu"
if [ ! -x "$BUILT" ]; then
  echo "built emulator not found at $BUILT" >&2
  exit 1
fi

COMMIT="$(git -C "$SRC" rev-parse HEAD)"
SHA256="$(sha256sum "$BUILT" | awk '{print $1}')"
VERSIONED="$BIN_DIR/emu-$COMMIT-${SHA256:0:12}"
REUSED=false
if [ -f "$VERSIONED" ]; then
  REUSED=true
else
  cp -L "$BUILT" "$VERSIONED.new"
  chmod 0755 "$VERSIONED.new"
  mv -f "$VERSIONED.new" "$VERSIONED"
fi
ln -sfn "$(basename "$VERSIONED")" "$BIN_DIR/emu.link"
mv -Tf "$BIN_DIR/emu.link" "$EMU"

python3 - "$META" "$VERSIONED" "$EMU" "$COMMIT" "$BRANCH" "$CONFIG" "$SHA256" "$REUSED" "$DIFFTEST_COMMIT" "$NEMU_REF_COMMIT" "$READY_TO_RUN_COMMIT" "$NEMU_REF_SHA256" "$TRACE" <<'PY'
import json, os, sys
from datetime import datetime, timezone
path, versioned, link, commit, branch, config, sha, reused, difftest, nemu_ref, ready, nemu_sha, trace = sys.argv[1:]
now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
old = {}
try:
    old = json.load(open(path))
except Exception:
    pass
same = old.get("path") == versioned and old.get("sha256") == sha
waveform = trace in ("1", "vcd", "VCD", "fst", "FST")
data = {
    "path": versioned,
    "symlink": link,
    "commit": commit,
    "branch": branch,
    "config": config,
    "sha256": sha,
    "builtAt": old.get("builtAt", now) if same else now,
    "checkedAt": now,
    "reused": reused == "true" or same,
    "waveform": waveform,
    "trace": trace,
    "difftestCommit": difftest,
    "nemuRefCommit": nemu_ref,
    "nemuRefSha256": nemu_sha,
    "readyToRunCommit": ready,
}
tmp = path + ".tmp"
with open(tmp, "w") as handle:
    json.dump(data, handle, indent=2)
    handle.write("\n")
os.replace(tmp, path)
print(json.dumps(data))
PY

# Keep recent immutable binaries; never delete the currently linked binary.
CURRENT="$(basename "$(readlink -f "$EMU")")"
ls -1t "$BIN_DIR"/emu-* 2>/dev/null | while read -r f; do
  [ "$(basename "$f")" = "$CURRENT" ] && continue
  echo "$f"
done | tail -n +11 | xargs -r rm -f
echo "[$(date -Is)] build complete: $COMMIT $SHA256 reused=$REUSED"
