# tps exec

Run commands inside an **existing** session or window.

```sh
tps exec -t work -- 'make test'
tps exec -t work:logs -- 'tail -f app.log'
tps exec -t api --split -- 'top' 'htop'
```

## Rules

- **`-t TARGET` is required** (`session` or `session:window`).
- Session only → new window named `run`.
- `session:window` → panes in that window when using `--split`.
- Commands after `--`.

| Option | Meaning |
|--------|---------|
| `-t TARGET` | Existing session or window |
| `--split` | One pane per command |
| `--layout L` | Layout after splits |
| `--size S` | Popup size when a popup is opened |

Does not accept `--name` or `--no-keep` (those belong to `tps run`).
