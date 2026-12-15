#!/usr/bin/env bash
# 28-multi-session.sh - one popup, many sessions.
#
# What it shows: tps has no list of its own, so any session works, one after
#               the other.
# When to use it: you move between two or three jobs all day.
# Expected result: three popups in a row, one per demo session.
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

sessions="tps-demo-one tps-demo-two tps-demo-three"
cleanup() {
  for s in $sessions; do
    tmx kill-session -t "=$s" 2>/dev/null || true
  done
}
trap cleanup EXIT

for s in $sessions; do
  tmx new-session -d -s "$s" -n work 'sleep 600'
done

for s in $sessions; do
  echo "== popup of $s (close it to go on)"
  "$TPS" popup "$s"
done

echo
echo "== all three sessions are still here:"
"$TPS" list | grep tps-demo || true
