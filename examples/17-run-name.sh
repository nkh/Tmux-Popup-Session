#!/usr/bin/env bash
# 17-run-name.sh - choose the name of the run session.
#
# What it shows: --name gives the session a name you can find again.
# When to use it: you start a long command and want to return to it later.
# Expected result: a session named tps-demo-named-run; after the command ends
#                  the session is gone.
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

name=tps-demo-named-run
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run --name $name"
"$TPS" run --name "$name" -- 'echo named run; sleep 2'

echo
echo "== the name is free again, so the default name stays simple"
