#!/usr/bin/env bash
# 09-close-popup.sh - close the popup and keep the session.
#
# What it shows: the popup is one client; "tps close" ends that client only.
# When to use it: you are done with the popup but the work must go on.
# Expected result: the popup closes when you type "tps close" in it, and the
#                  session is still there afterwards.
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

sess=tps-demo-close
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== a popup opens. In its shell, type: tps close"
"$TPS" popup "$sess"

echo "== the popup is gone. The session is still running:"
if tmx has-session -t "=$sess" 2>/dev/null; then
  echo "yes: $sess is alive"
else
  echo "no: $sess is gone"
  exit 1
fi
