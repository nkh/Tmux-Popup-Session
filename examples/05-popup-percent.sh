#!/usr/bin/env bash
# 05-popup-percent.sh - size the popup as a part of the terminal.
#
# What it shows: --size takes N%xN% too, so the popup follows the client size.
# When to use it: you work on screens of different sizes.
# Expected result: a popup 80% wide and 60% high.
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

sess=tps-demo-percent
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== popup of $sess at 80%x60%"
"$TPS" popup "$sess" --size 80%x60%
