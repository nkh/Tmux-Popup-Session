#!/usr/bin/env bash
# 13-run-one.sh - run one command in a popup.
#
# What it shows: tps run makes a session, shows it, and runs the command in it.
# When to use it: a command needs the whole screen, and you want your session
#               untouched while it runs.
# Expected result: a popup with the version of make; it closes by itself.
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

name=tps-demo-run-one
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run: make --version"
"$TPS" run --name "$name" -- 'make --version'

echo
echo "== tps run returned 0: every command passed"
