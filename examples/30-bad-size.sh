#!/usr/bin/env bash
# 30-bad-size.sh - what tps does with bad input.
#
# What it shows: a bad size exits 2 (usage), a missing session exits 1 (error),
#               and the message goes to stderr with the "tps:" prefix.
# When to use it: when a script must tell a typo from a real failure.
# Expected result: two messages on stderr and the two codes 2 and 1.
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

sess=tps-demo-bad
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s "$sess" -n work 'sleep 600'

echo "== a size with no height"
set +e
"$TPS" popup "$sess" --size 120x
size_rc=$?
set -e
echo "   exit code: $size_rc (expected 2)"

echo "== a session that does not exist"
set +e
"$TPS" state tps-demo-nosuch
sess_rc=$?
set -e
echo "   exit code: $sess_rc (expected 1)"

[ "$size_rc" -eq 2 ] && [ "$sess_rc" -eq 1 ] || {
  echo "tps: unexpected exit codes" >&2
  exit 1
}
echo "== usage errors and real errors have different codes"
