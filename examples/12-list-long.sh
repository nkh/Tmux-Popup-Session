#!/usr/bin/env bash
# 12-list-long.sh - read the @tum-* options of a session.
#
# What it shows: tps keeps its data in tmux user options, and "tps list -l"
#               prints them under the line of each session.
# When to use it: you want to see or change what tps remembers.
# Expected result: the session line, then one line for each option.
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

sess=tps-demo-long
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== a new session has no tps data:"
"$TPS" list -l | grep -A1 "^$sess " || true
echo "   (no option line under it is correct)"

tmx set-option -t "$sess" @tum-size 100x30
tmx set-option -t "$sess" @tum-window 0
tmx set-option -t "$sess" @tum-popped 1765000000
tmx set-option -t "$sess" @tum-keep on
tmx set-option -t "$sess" @tum-log /tmp/tps-demo.log

echo "== after the options are set:"
"$TPS" list -l | grep -A6 "^$sess "

echo "== a tmux user option belongs to the session, so a killed session"
echo "   leaves no file behind"
