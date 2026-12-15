#!/usr/bin/env bash
# 11-status-session.sh - look inside a session before you show it.
#
# What it shows: tps status prints every window and pane, with the command of
#               each pane and the active pane of each window.
# When to use it: a popup is empty or you forgot where a command runs.
# Expected result: one header line and three pane rows for the demo session.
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

sess=tps-demo-status
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n shell 'sleep 600'
tmx split-window -t "$sess:shell.0" 'sleep 600'
tmx new-window -t "$sess" -n build 'sleep 600'
tmx select-pane -t "$sess:shell.0" -T 'the shell'

echo "== tps status $sess"
"$TPS" status "$sess"

echo
echo "== one list-panes call gives all of this"
