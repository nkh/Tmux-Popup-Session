#!/usr/bin/env bash
# 04-popup-full-screen.sh - cover the whole terminal.
#
# What it shows: the word "full" as a size.
# When to use it: you want no other window on the screen, but you stay in tmux.
# Expected result: a popup that covers the whole client. Esc closes it.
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

sess=tps-demo-full
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== popup of $sess at full screen"
"$TPS" popup "$sess" --size full
