# tps wait

Block until a target closes.

```sh
tps wait -t work:build
tps wait -t work:logs.1 --timeout 120 --grace 5
```

**`-t TARGET` is required** (`session`, `session:window`, or `session:window.pane`).

| Option | Default | Meaning |
|--------|---------|---------|
| `--timeout N` | 60 | Seconds before giving up |
| `--grace N` | 5 | Wait after timeout before kill |
| `--poll S` | 0.2 | Seconds between checks |

Exit code: the command’s status for a window/pane, or `0` when a session is gone. On timeout: message, grace wait, kill target, exit **124**.
