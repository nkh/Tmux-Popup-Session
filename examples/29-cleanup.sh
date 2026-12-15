#!/usr/bin/env bash
# 29-cleanup.sh - close the popup and remove the session.
#
# What it shows: tps close --kill does both jobs, with no prompt.
# When to use it: a temporary session has no value any more.
# Expected result: the session is gone, and tps list no longer shows it.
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

sess=tps-demo-kill

tmx new-session -d -s "$sess" -n work 'sleep 600'
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

echo "== $sess exists:"
tmx has-session -t "=$sess" && echo "yes"

echo "== tps close --kill $sess"
"$TPS" close --kill "$sess"

if tmx has-session -t "=$sess" 2>/dev/null; then
  echo "the session is still here" >&2
  exit 1
fi
echo "== the session is gone"
