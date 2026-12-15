#!/usr/bin/env bash
# 25-log-to-file.sh - keep a log of what tps does.
#
# What it shows: --log adds one line per action to a file.
# When to use it: a binding hides the error messages, so the log keeps them.
# Expected result: a log file with one line per command, printed at the end.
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

sess=tps-demo-log
log="${TMPDIR:-/tmp}/tps-demo-log.$$"
cleanup() {
  tmx kill-session -t "=$sess" 2>/dev/null || true
  rm -f "$log"
}
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== three commands, all with --log $log"
"$TPS" list --log "$log" >/dev/null
"$TPS" state "$sess" --log "$log"
"$TPS" status "$sess" --log "$log" >/dev/null

echo
if [ -s "$log" ]; then
  echo "== the log:"
  sed 's/^/    /' "$log"
  echo
  echo "== each line starts with a timestamp and the process id"
else
  echo "tps wrote no log file at $log" >&2
  echo "tps must write one line for each command that acts" >&2
  exit 1
fi
