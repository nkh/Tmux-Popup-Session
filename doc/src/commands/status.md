# tps status

List panes. Without `-t`, **every session** is included.

```sh
tps status
tps status -t work
tps status -t work:build
tps status -t work:build.1
```

On a terminal the columns are aligned automatically. When stdout is not a
TTY (pipe or redirect), the output is raw TSV so tools keep working:

```sh
tps status | awk -F'\t' '$5 ~ /htop/'
tps status | column -t
```

## Columns

| Column    | Meaning |
|-----------|---------|
| `session` | Session name |
| `window`  | Window index |
| `pane`    | Pane index |
| `target`  | Full target (`session:window.pane`) |
| `command` | What runs in the pane (see below) |
| `active`  | `yes` if the pane has focus in its window |
| `here`    | `yes` if this is the pane where `status` itself runs |

## How the command column is chosen

1. **`@tum-pane-cmd`** — set by `tps run` / `tps exec` for the user command.
2. Else **`pane_current_command`** from tmux.
3. If that is a shell (`bash`, `sh`, `zsh`, …), tps looks for a **child process** under the pane PID and shows its command line when possible.

## Filters

| Argument | Scope |
|----------|--------|
| (none) | All sessions |
| `-t session` | That session |
| `-t session:window` | That window |
| `-t session:window.pane` | That pane only |
