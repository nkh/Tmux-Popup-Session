# tps current-popup

Print what this client’s popup is showing.

```sh
tps current-popup          # e.g. work:1 or work:1.0  (or empty)
tps current-popup -q       # exit 0 if a popup is open, 1 otherwise
```

Output is a target string: `session`, `session:window`, or `session:window.pane` when a pane is zoomed. Empty when no popup is open.
