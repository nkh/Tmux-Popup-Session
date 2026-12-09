#!/usr/bin/env bash
# 06-popup-window.sh - choose the window that the popup shows first.
#
# What it shows: --window picks a window, and tps keeps it in @tum-window.
# When to use it: a session has many windows and you want one of them at once.
# Expected result: a popup on window "logs"; a later popup of this session opens it again.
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

sess=tps-demo-window
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n shell 'sleep 600'
tmx new-window -t "$sess" -n logs 'sleep 600'

echo "== popup of $sess, window logs"
"$TPS" popup "$sess" --window logs

echo "== tps remembered the window:"
"$TPS" state "$sess" | grep '^@tum-window='
