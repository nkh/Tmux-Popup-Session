#!/usr/bin/env bash
# 07-popup-default-size.sh - keep a size in the session itself.
#
# What it shows: @tum-size is the default of the popup, and tps reads it first.
# When to use it: one session is always wide, another one is always small.
# Expected result: a popup at 60%x50%, with no --size on the command line.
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

sess=tps-demo-default
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'
tmx set-option -t "$sess" @tum-size 60%x50%

echo "== the options of $sess:"
"$TPS" state "$sess"

echo "== popup of $sess, with the session default"
"$TPS" popup "$sess"
