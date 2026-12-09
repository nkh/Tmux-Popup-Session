#!/usr/bin/env bash
# 03-popup-size.sh - give the popup a fixed size.
#
# What it shows: --size takes WxH in cells.
# When to use it: you want a small window that leaves the rest of the screen free.
# Expected result: a popup 120 cells wide and 40 cells high.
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

sess=tps-demo-size
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== popup of $sess, 120x40"
"$TPS" popup "$sess" --size 120x40
