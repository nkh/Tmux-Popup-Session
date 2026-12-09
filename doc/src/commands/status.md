# tps status

Show the windows and panes of a session, with the command of each pane.

```sh
tps status work
```

```
session: work (2 windows, 3 panes)
WIN  PANE  TARGET               COMMAND          ACTIVE
0    0     work:0.0             bash             yes
0    1     work:0.1             vim              no
1    0     work:1.0             npm              yes
```

## The columns

| Column    | Meaning                                                                       |
| :---      | :---                                                                          |
| `WIN`     | Window index.                                                                 |
| `PANE`    | Pane index in the window.                                                     |
| `TARGET`  | The full target, `session:window.pane`. A target works in every tmux command. |
| `COMMAND` | The command that runs in the pane now.                                        |
| `ACTIVE`  | `yes` for the pane with the focus.                                            |

The `TARGET` column is the same text that `tmk targets` prints, so you can copy a line into `tmux send-keys -t`, `tmux capture-pane -t` or any other command.

## One call

`tps status` reads everything with one `tmux list-panes` call and a format string. It does not loop over the windows, so a session with many panes is cheap to inspect.

## No session

With no argument, `tps status` uses the session that tmux picks, which is the current session when you are inside tmux:

```sh
tps status
```

When tmux finds no session at all, `tps` asks for a name and exits 2.

## Errors

| Case                       | Message                                      | Exit code |
| :---                       | :---                                         | :---      |
| No session and no argument | `tps: status: name a session`                | 2         |
| No such session            | `tps: status: no such session: NAME`         | 1         |
| tmux refuses the query     | `tps: status: cannot read the panes of NAME` | 1         |
| Two sessions named         | `tps: status: one session only`              | 2         |
