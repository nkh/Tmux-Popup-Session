#!/usr/bin/env bash
# 22-wait-exit-code.sh - tell a good and a bad window apart.
#
# What it shows: two windows, two codes: tps wait gives the code of each one.
# When to use it: a script starts a job in a window and must know if it passed.
# Expected result: the first wait returns 0, the second one returns 5.
#
# Start the wait right after the window starts. tps wait asks tmux to keep the
# pane of a finished command, and that works only while the window still exists.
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

sess=tps-demo-codes
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== the good window"
tmx new-window -t "$sess" -n good 'sleep 2; exit 0'
set +e
"$TPS" wait "$sess:good"
good=$?
set -e
echo "   code: $good (expected 0)"

echo "== the bad window"
tmx new-window -t "$sess" -n bad 'sleep 2; exit 5'
set +e
"$TPS" wait "$sess:bad"
bad=$?
set -e
echo "   code: $bad (expected 5)"

[ "$good" -eq 0 ] && [ "$bad" -eq 5 ] || {
  echo "tps: unexpected exit codes" >&2
  exit 1
}
