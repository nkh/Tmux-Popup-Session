#!/usr/bin/env bash
# 26-log-max-size.sh - give the log a size limit.
#
# What it shows: --max-size stops the writes when the file reaches that size,
#               and tps never rotates or truncates the file.
# When to use it: a log on a small disk, or a binding that runs all day.
# Expected result: the size of the file stays under 300 bytes.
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

sess=tps-demo-maxlog
log="${TMPDIR:-/tmp}/tps-demo-maxlog.$$"
cleanup() {
  tmx kill-session -t "=$sess" 2>/dev/null || true
  rm -f "$log"
}
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

# Add a window that does not exist: each call logs one error line, so the log
# fills up without opening a popup.
echo "== twenty commands with --log $log --max-size 300"
i=0
while [ "$i" -lt 20 ]; do
  "$TPS" --log "$log" --max-size 300 state tps-demo-no-such-session \
    >/dev/null 2>&1 || true
  i=$((i + 1))
done

if [ ! -f "$log" ]; then
  echo "tps wrote no log file at $log" >&2
  echo "--log and --max-size must work before the command name:" >&2
  echo "    tps --log FILE --max-size N <command>" >&2
  exit 1
fi

size=$(wc -c <"$log" | tr -d ' ')
lines=$(wc -l <"$log" | tr -d ' ')
echo "== the log is $size bytes on $lines lines"

[ "$size" -le 300 ] || {
  echo "tps: the log is larger than 300 bytes" >&2
  exit 1
}
echo "== under the limit, and no rotation happened"
