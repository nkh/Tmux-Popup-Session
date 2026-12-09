#!/usr/bin/env bash
# 24-bindings-install.sh - put tps on keys.
#
# What it shows: the four default bindings, as tmux bind-key lines.
# When to use it: once, in your tmux config, so tps opens without a typed command.
# Expected result: the bindings are in a private tmux server, and list-keys
#                  shows them. Your own tmux server is not touched.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
TPS="${TPS:-$here/../tps}"
[ -x "$TPS" ] || {
  echo "tps: no tps script at $TPS" >&2
  exit 1
}

# A private server keeps your own keys as they are.
export TPS_SOCKET="${TPS_SOCKET:-tps-demo-bind}"
tmx() { tmux -L "$TPS_SOCKET" "$@"; }
cleanup() { tmx kill-server 2>/dev/null || true; }
trap cleanup EXIT

tmx new-session -d -s bind-demo 'sleep 600'

echo "== binding: prefix + T, prefix + t, prefix + Escape, prefix + X"
# Escape is slow by default: tmux waits "escape-time" (500 ms) for ESC, and
# inside a popup two clients wait, so closing takes about one second. A short
# wait closes the popup at once.
tmx set-option -s escape-time 10
# run-shell, not display-popup: tps opens the popup itself, and tmux allows
# one popup per client.
tmx bind-key T run-shell "$TPS menu"
tmx bind-key t run-shell "$TPS popup"
tmx bind-key Escape run-shell "$TPS close"
tmx bind-key X run-shell "$TPS close --kill"

echo
echo "== the keys of this private server:"
tmx list-keys -T prefix | grep -E "prefix[[:space:]]+(F|t|Escape|X)" || true

echo
echo "== put the same lines in ~/.tmux.conf to keep them:"
cat <<EOF
# Escape is slow unless escape-time is short.
set-option -s escape-time 10
bind-key T run-shell "$TPS menu"
bind-key t run-shell "$TPS popup"
bind-key Escape run-shell "$TPS close"
bind-key X run-shell "$TPS close --kill"
EOF
