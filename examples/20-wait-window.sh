#!/usr/bin/env bash
# 20-wait-window.sh - wait for a window, and get the exit code of its command.
#
# What it shows: tps wait blocks until a window closes, then exits with the
#               code of the command that ran in that window.
# When to use it: a script starts a long job in a window and must know if it
#               passed.
# Expected result: tps wait returns 7, the code of the command in the window.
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

sess=tps-demo-wait
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'
tmx new-window -t "$sess" -n job 'sleep 1; exit 7'

echo "== waiting for $sess:job"
set +e
"$TPS" wait "$sess:job"
rc=$?
set -e

echo "== tps wait returned $rc (expected 7)"
[ "$rc" -eq 7 ] || {
  echo "tps: unexpected exit code" >&2
  exit 1
}
