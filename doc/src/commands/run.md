# tps run

Create a **new** ephemeral session, run commands, show it in a popup.

```sh
tps run -- 'make test' 'make install'
tps run --split -- 'top' 'htop'
tps run --name build --no-keep -- 'make -j4'
tps run --size full -- 'htop'
```

## Options

| Option | Meaning |
|--------|---------|
| `--name N` | Session name (default `tps-run-<pid>`) |
| `--split` | One pane per command; run in parallel |
| `--layout L` | tmux layout after splits (`tiled`, …) |
| `--size S` | Popup size for this call |
| `--no-keep` | Kill the session on failure (default: keep) |

Commands go after `--`. Escape closes the popup (`display-popup -EE`).

The user command is stored in `@tum-pane-cmd` so `tps status` shows it instead of the wrapper shell.

## Related

- **`tps exec`** — same idea inside an *existing* session (`-t` required).
- Multi-pane layouts from a `.layout` file will use the shared layout DSL when that project is integrated.
