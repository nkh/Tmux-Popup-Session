#!/bin/bash

# The session name is passed as the first argument from main.sh
SESSION="$1"

# 1. Open a third window 'C' showing a 5 seconds count down
# When the bash command finishes, the window will automatically close.
tmux new-window -t "$SESSION" -n C "bash -c 'for i in 5 4 3 2 1; do echo \"Countdown: \$i\"; sleep 1; done'"

# Wait for window C to actually close before proceeding
# This is more robust than a hardcoded 'sleep 5'
while tmux list-windows -t "$SESSION" -F "#{window_name}" | grep -q "^C$"; do
    sleep 0.2
done

# 2. Display the list of windows in Window B
echo "=== List of Windows in Session '$SESSION' ==="
tmux list-windows -t "$SESSION"
echo "============================================="

# 3. Wait for a key press
read -n 1 -s -r -p "Press any key to close Window A and exit the session..."
echo # Print a newline after the key press

# 4. Close Window A
tmux kill-window -t "$SESSION:A"

# 5. Close Window B and the session
# Killing the session will automatically close Window B and end the popup.
tmux kill-session -t "$SESSION"