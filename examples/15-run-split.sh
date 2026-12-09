#!/usr/bin/env bash
# 15-run-split.sh - give each command its own pane.
#
# What it shows: --split puts the commands in separate panes of one session.
# When to use it: two programs that must run at the same time, such as a
#               monitor next to a test run.
# Expected result: a popup with two panes. Detach with your prefix key and d,
#                  or close the popup with "tps close" from another shell.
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

name=tps-demo-split
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run --split: a clock in one pane, a disk report in the other"
"$TPS" run --name "$name" --split -- \
  'while :; do date +%T; sleep 1; done' \
  'df -h .'

echo
echo "== the panes are gone with the session"
