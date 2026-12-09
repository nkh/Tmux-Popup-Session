# tps list

List the sessions of the tmux server.

```sh
tps list
tps list -l
```

```
SESSION                  ATTACHED AGE      POPUP LAST
work                     yes      1h02m    no    -
notes                    no       8m12s    no    -
build                    no       2d01h    yes   12-12 13:09
```

## The columns

| Column     | Meaning                                                                |
| :---       | :---                                                                   |
| `SESSION`  | The session name.                                                      |
| `ATTACHED` | `yes` when at least one client shows the session.                      |
| `AGE`      | Time since tmux created the session: `45s`, `8m12s`, `1h02m`, `2d01h`. |
| `POPUP`    | `yes` when a popup shows the session now.                              |
| `LAST`     | Local time of the last `tps popup`, or `-` when there was none.        |

The `POPUP` column comes from `@tum-popup`: the popup records the tty of its client, and `tps list` compares that tty with the clients of the server. When the popup closes, the option goes away, and the column shows `no` again.

## The long form

`-l` or `--long` adds the `@tum-*` options of each session, one `name=value` line under its session:

```sh
tps list -l
```

```
SESSION                  ATTACHED AGE      POPUP LAST
work                     yes      1h02m    no    -
  @tum-popped=1765000000
  @tum-size=80%x60%
  @tum-window=1
notes                    no       8m12s    no    -
```

The lines are sorted. A session with no `@tum-*` option shows no line, which is correct: a session that `tps` never touched is a normal tmux session.

This is the data that `tps` keeps, in the place where it keeps it. Read one value with a filter:

```sh
tps list -l | sed -n '/^work /,/^[^ ]/s/^  @tum-size=//p'
```

The plain form is the summary. The long form is the summary and the options; `tps status` shows the windows and panes of one session.

## Reading it in a script

`tps list` prints a table for a person, and the widths are fixed for a readable screen. For a script, ask tmux directly:

```sh
tmux list-sessions -F '#{session_name}'
```

`tps list` sends data to stdout and messages to stderr, so a redirect gives you the table alone:

```sh
tps list >sessions.txt
```

## Errors

| Case           | Message                          | Exit code |
| :---           | :---                             | :---      |
| No tmux server | `tps: list: no tmux server`      | 1         |
| No session     | `tps: list: no session`          | 1         |
| Extra argument | `tps: list: unknown argument: X` | 2         |
