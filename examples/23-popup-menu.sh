#!/usr/bin/env bash
# 23-popup-menu.sh - pick a session from a menu.
#
# What it shows: "tps popup" with no session name opens a menu when several
#               other sessions are open.
# When to use it: you cannot remember the session names, or you bind it to a key.
# Expected result: a menu of the three demo sessions; pick one for a popup.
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

cleanup() {
  for s in tps-demo-menu-a tps-demo-menu-b tps-demo-menu-c; do
    tmx kill-session -t "=$s" 2>/dev/null || true
  done
}
trap cleanup EXIT

tmx new-session -d -s tps-demo-menu-a -n work 'sleep 600'
tmx new-session -d -s tps-demo-menu-b -n build 'sleep 600'
tmx new-session -d -s tps-demo-menu-c -n logs 'sleep 600'

echo "== pick a session in the menu"
"$TPS" popup
echo "== popup closed"
