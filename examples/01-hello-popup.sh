#!/usr/bin/env bash
# 01-hello-popup.sh - show a session in a popup.
#
# What it shows: the smallest useful tps call: popup, then close.
# When to use it: you are inside tmux and want a session in a popup.
# Expected result: a popup with the session "tps-demo-hello", and a shell in it.
#                  Close it with prefix + Escape, or type "tps close" in it.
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

sess=tps-demo-hello
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n shell 'sleep 600'

echo "== popup of $sess"
"$TPS" popup "$sess"
echo "== the popup is closed, $sess is still here"
