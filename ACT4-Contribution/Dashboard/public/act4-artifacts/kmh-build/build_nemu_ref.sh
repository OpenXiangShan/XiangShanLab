#!/usr/bin/env bash
# Install the single-core NEMU reference pinned by XiangShan's ready-to-run submodule.
set -euo pipefail
export PATH="$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:${PATH:-}"

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/paths.sh"
SRC="${XIANGSHAN_SRC:-$WORK/src/XiangShan}"
READY="$SRC/ready-to-run"
READY_COMMIT="$(git -C "$SRC" rev-parse HEAD:ready-to-run)"
if [ "$(git -C "$READY" rev-parse HEAD)" != "$READY_COMMIT" ]; then
  echo "ready-to-run does not match the XiangShan revision" >&2
  exit 1
fi
git -C "$READY" diff --exit-code HEAD -- README.md riscv64-nemu-interpreter-so >/dev/null
PIN="$(grep -oE 'NEMU/commit/[0-9a-f]{40}' "$READY/README.md" | head -1 | sed 's#.*/##' || true)"
COMMIT="${1:-${NEMU_COMMIT:-$PIN}}"
CONFIG="${NEMU_CONFIG:-riscv64-xs-kmhv2-ref_defconfig}"
BIN_DIR="$ROOT/bin"
META="$RUNTIME/nemu-ref.json"

if [[ ! "$PIN" =~ ^[0-9a-f]{40}$ || "$COMMIT" != "$PIN" || "$CONFIG" != riscv64-xs-kmhv2-ref_defconfig ]]; then
  echo "Requested reference does not match the single-core library pinned by XiangShan" >&2
  exit 1
fi
BUILT="$READY/riscv64-nemu-interpreter-so"
if [ ! -f "$BUILT" ]; then
  echo "NEMU ref missing: $BUILT" >&2
  exit 1
fi
mkdir -p "$BIN_DIR"
SHA256="$(sha256sum "$BUILT" | awk '{print $1}')"
VERSIONED="$BIN_DIR/nemu-ref-$COMMIT-${SHA256:0:12}.so"
if [ ! -f "$VERSIONED" ] || ! cmp -s "$BUILT" "$VERSIONED"; then
  cp "$BUILT" "$VERSIONED.new"
  chmod 0755 "$VERSIONED.new"
  mv -f "$VERSIONED.new" "$VERSIONED"
fi
ln -sfn "$(basename "$VERSIONED")" "$BIN_DIR/riscv64-nemu-interpreter-so.link"
mv -Tf "$BIN_DIR/riscv64-nemu-interpreter-so.link" "$BIN_DIR/riscv64-nemu-interpreter-so"
python3 - "$META" "$VERSIONED" "$BIN_DIR/riscv64-nemu-interpreter-so" "$COMMIT" "$SHA256" "$CONFIG" "$READY_COMMIT" <<'PY'
import json, os, sys
from datetime import datetime, timezone
path, versioned, link, commit, sha, config, ready_commit = sys.argv[1:]
data = {
    "path": versioned,
    "symlink": link,
    "commit": commit,
    "config": config,
    "source": "ready-to-run",
    "readyToRunCommit": ready_commit,
    "sha256": sha,
    "builtAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
}
tmp = path + ".tmp"
open(tmp, "w").write(json.dumps(data, indent=2) + "\n")
os.replace(tmp, path)
print(json.dumps(data))
PY
