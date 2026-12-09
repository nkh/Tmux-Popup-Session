#!/bin/bash

# Ensure we are running inside an existing tmux session
if [ -z "$TMUX" ]; then
    echo "Error: This script must be run from inside an existing tmux session."
    exit 1
fi

SESSION="popup_demo"
# Get the directory of this script to locate window_b.sh
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
B_SCRIPT="$DIR/window_b.sh"

# Clean up any existing session with the same name
tmux kill-session -t "$SESSION" 2>/dev/null

# 1. Create a new detached session with the first window named 'A'
# We use 'sleep infinity' to keep window A alive in the background
tmux new-session -d -s "$SESSION" -n A "sleep infinity"

tmux new-window -t "$SESSION" -n hide_statusbar "tmux set-option status off"

# 2. Create the second window named 'B' and run our B script in it
tmux new-window -t "$SESSION" -n B "bash '$B_SCRIPT' '$SESSION'"

# 3. Open a tmux popup and attach to the newly created session
# Note: 'display-popup' requires tmux 3.2 or newer. 
# The '-E' flag makes the popup expand to the full size of the terminal.
tmux display-popup -E "tmux attach-session -t '$SESSION'"
