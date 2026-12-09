#!/usr/bin/env bash
# 14-run-chain.sh - run a list of commands, in order.
#
# What it shows: tps run stops at the first failure, so a list works like "&&".
# When to use it: build, test, install: a small pipeline you want to watch.
# Expected result: three lines in the popup, then the popup closes with 0.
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

name=tps-demo-chain
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run with three commands"
"$TPS" run --name "$name" -- \
  'echo step 1: configure' \
  'sleep 1' \
  'echo step 3: done'

echo
echo "== a list runs in order, and each command needs exit code 0"
