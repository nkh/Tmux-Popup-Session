#!/usr/bin/env bash
# 19-run-failure.sh - see what a failure looks like.
#
# What it shows: the failing command stops the list, the error stays on the
#               screen, and tps run returns the exit code of that command.
# When to use it: you want the real code of a failed step in a script.
# Expected result: a popup with the error; type "exit" in it, and tps run
#                  returns 1.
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

name=tps-demo-fail
cleanup() { tmx kill-session -t "=$name" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tps run: the second command fails"
set +e
"$TPS" run --name "$name" -- 'echo step 1 is fine' 'ls /no/such/file' 'echo never runs'
rc=$?
set -e

echo
echo "== tps run exited with $rc (expected 1, the code of ls)"
[ "$rc" -eq 1 ] || {
  echo "tps: unexpected exit code" >&2
  exit 1
}
