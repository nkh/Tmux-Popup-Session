#!/usr/bin/env bash
# 16-run-no-keep.sh - do not keep the session when a command fails.
#
# What it shows: --no-keep kills the session as soon as a command fails.
# When to use it: a command that must not leave a broken session behind.
# Expected result: the popup closes, tps run exits 1, and no session is left.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
TPS="${TPS:-$here/../tps}"
[ -x "$TPS" ] || {
  echo "tps: no tps script at $TPS" >&2
  exit 1
}

tmx() {
  if [ -n "${TPS_SOCKET:-}" ]; then tmux -L "$TPS_SOCKET" "$@"; else tmux "$@"; fi
}

[ -n "${TMUX:-}" ] || {
  echo "tps: run this example inside tmux" >&2
  exit 1
}

name=tps-demo-nokeep
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run --no-keep with a command that fails"
set +e
"$TPS" run --name "$name" --no-keep -- 'echo before' 'exit 1'
rc=$?
set -e

echo
echo "== tps run exited with $rc (expected 1)"
[ "$rc" -eq 1 ] || {
  echo "tps: unexpected exit code" >&2
  exit 1
}

if tmx has-session -t "=$name" 2>/dev/null; then
  echo "the session is still here, which --no-keep should prevent"
  exit 1
fi
echo "== the session is gone, as asked"
