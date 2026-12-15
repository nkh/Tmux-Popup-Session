#!/usr/bin/env bash
# 27-tmk-companion.sh - use tmk next to tps.
#
# What it shows: tmk runs one tmux command; tps shows a whole session.
# When to use it: a script needs a session and a popup, nothing more.
# Expected result: tmk makes the session, tps shows it in a popup.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
TPS="${TPS:-$here/../tps}"
[ -x "$TPS" ] || {
  echo "tps: no tps script at $TPS" >&2
  exit 1
}

if ! command -v tmk >/dev/null 2>&1; then
  cat <<'EOF'
tmk is not installed, so this example stops here.
Install it from https://github.com/nkh/Tmux-Wrapper-Simple :

    git clone https://github.com/nkh/Tmux-Wrapper-Simple
    cd Tmux-Wrapper-Simple
    make install

Then run this example again.
EOF
  exit 0
fi

tmx() {
  if [ -n "${TPS_SOCKET:-}" ]; then tmux -L "$TPS_SOCKET" "$@"; else tmux "$@"; fi
}

[ -n "${TMUX:-}" ] || {
  echo "tps: run this example inside tmux" >&2
  exit 1
}

sess=tps-demo-tmk
cleanup() { tmx kill-session -t "=$sess" 2>/dev/null || true; }
trap cleanup EXIT

echo "== tmk new: one session, one command"
tmk new "$sess" 'date; sleep 600'

echo "== tmk targets: the panes of the session"
tmk targets | grep "$sess" || true

echo "== tps popup: the whole session in one popup"
"$TPS" popup "$sess"

echo "== tmk kill: one command, no popup"
tmk kill "$sess"
