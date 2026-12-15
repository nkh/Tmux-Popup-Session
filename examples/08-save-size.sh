#!/usr/bin/env bash
# 08-save-size.sh - keep the size of the popup you just used.
#
# What it shows: a --size on the command line lasts for one popup only.
#               "tps close --save-size" writes it to @tum-size.
# When to use it: you found a size you like and want it every time.
# Expected result: after the close, @tum-size is 120x40.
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

sess=tps-demo-save
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== popup of $sess at 120x40"
"$TPS" popup "$sess" --size 120x40

echo "== popup closed; saving that size as the session default"
"$TPS" close --save-size

echo "== the options of $sess now:"
"$TPS" state "$sess" | grep '^@tum-size='
