#!/usr/bin/env bash
# 10-list-sessions.sh - see every session at a glance.
#
# What it shows: tps list prints the sessions, with age, popup state and the
#               time of the last popup.
# When to use it: before you pick a session, or in a status line script.
# Expected result: a table with three rows, one for each demo session.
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

sess_a=tps-demo-list-a
sess_b=tps-demo-list-b
sess_c=tps-demo-list-c
cleanup() {
  for s in "$sess_a" "$sess_b" "$sess_c"; do
    tmx kill-session -t "=$s" 2>/dev/null || true
  done
}
trap cleanup EXIT

tmx new-session -d -s "$sess_a" -n work 'sleep 600'
tmx new-session -d -s "$sess_b" -n build 'sleep 600'
tmx new-session -d -s "$sess_c" -n logs 'sleep 600'
tmx set-option -t "$sess_b" @tum-popped 1765000000

echo "== all sessions"
"$TPS" list

echo
echo "== the columns: SESSION ATTACHED AGE POPUP LAST"
echo "   attached=yes needs a client, popup=yes needs an open tps popup"
