#!/usr/bin/env bash
# 18-run-size.sh - choose the size of a run popup.
#
# What it shows: --size works for tps run as it does for tps popup.
# When to use it: a build needs width, a log viewer needs height.
# Expected result: a popup 140x30 that runs the command and closes.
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

name=tps-demo-run-size
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run at 140x30"
"$TPS" run --name "$name" --size 140x30 -- 'ls -l'
