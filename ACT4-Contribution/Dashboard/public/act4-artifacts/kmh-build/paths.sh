# Shared by the Bash entry points in scripts/.
SCRIPT_DIR="$(dirname "${BASH_SOURCE[0]}")"
ROOT="$(realpath -m "${ACT4_XS_ROOT:-$HOME/act4-xs}")"
export ACT4_XS_ROOT="$ROOT"
WORK="$(realpath -m "${ACT4_XS_WORK:-/var/tmp/${HOME##*/}/act4-xs}")"
export ACT4_XS_WORK="$WORK"
REPO="$(realpath -m "${ACT4_REPO:-$HOME/riscv-arch-test}")"
XS_REPO="$(realpath -m "${XIANGSHAN_REPO:-$HOME/XiangShan}")"
SAIL_BIN="$(realpath -m "${ACT4_SAIL_BIN:-$ROOT/sail-0.17.1/bin}")"
export ACT4_REPO="$REPO" ACT4_SAIL_BIN="$SAIL_BIN"
RUNTIME="$ROOT/runtime"
LOCKS="$RUNTIME/locks"
LOGS="$ROOT/logs"
mkdir -p "$LOCKS" "$LOGS"

check_worktree() {
  local repo="$1" checkout="$2"
  local repo_common checkout_common
  if [ ! -f "$checkout/.git" ] ||
     ! repo_common="$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)" ||
     ! checkout_common="$(git -C "$checkout" rev-parse --path-format=absolute --git-common-dir)" ||
     [ "$checkout_common" != "$repo_common" ] ||
     [ "$(realpath "$checkout")" = "$(realpath "$repo")" ]; then
    echo "Expected a separate worktree of $repo: $checkout" >&2
    return 1
  fi
}
