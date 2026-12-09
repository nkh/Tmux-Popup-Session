#!/usr/bin/env bash
# 02-popup-named-session.sh - show another session in a popup.
#
# What it shows: name a session, and tps shows that one instead of the current one.
# When to use it: you have a session in the background and want a look at it.
# Expected result: a popup with the session "tps-demo-named", window "work".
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

sess=tps-demo-named
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'
tmx new-window -t "$sess" -n logs 'sleep 600'

echo "== popup of $sess"
"$TPS" popup "$sess"

echo "== what tps wrote in the session:"
"$TPS" state "$sess"
