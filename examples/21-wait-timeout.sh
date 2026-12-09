#!/usr/bin/env bash
# 21-wait-timeout.sh - stop waiting, then kill the window.
#
# What it shows: --timeout ends the wait, --grace leaves time for a TERM to
#               work, and tps wait then kills the window and exits 124.
# When to use it: a job must not hang a script forever.
# Expected result: tps wait returns 124 after about 3 seconds, and the window
#                  is gone.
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

sess=tps-demo-timeout
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'
tmx new-window -t "$sess" -n slow 'sleep 60'

echo "== waiting for $sess:slow, timeout 2s, grace 1s"
start=$(date +%s)
set +e
"$TPS" wait "$sess:slow" --timeout 2 --grace 1
rc=$?
set -e
elapsed=$(( $(date +%s) - start ))

echo "== tps wait returned $rc after ${elapsed}s (expected 124 after 3s)"
[ "$rc" -eq 124 ] || {
  echo "tps: unexpected exit code" >&2
  exit 1
}

if tmx list-windows -t "$sess" -F '#{window_name}' | grep -qx slow; then
  echo "the window is still here, but the timeout must kill it"
  exit 1
fi
echo "== the window is gone, the session is still here"
