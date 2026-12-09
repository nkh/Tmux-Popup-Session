# Testing

The repository ships a test suite that runs against a private tmux server. Your own sessions, your keys and your options are not touched.

```sh
make test
```

The Makefile target runs `test/test.sh`. The script starts a tmux server named `tps-test-$$`, where `$$` is the process number of the script, sets `TPS_SOCKET` to that name, and removes the server at the end.

## Why a private socket

`tps` sends every tmux call through one function, and that function adds `-L "$TPS_SOCKET"` when the variable is set. One line in the test script moves the whole tool to its own server. A test can then create, kill and rename sessions as much as it likes.

The same variable is useful outside the tests:

```sh
TPS_SOCKET=demo ./tps list
tmux -L demo kill-server
```

## The groups

The suite runs in groups, in this order:

| Group        | What it checks                                                                                                                                       |
| :---         | :---                                                                                                                                                 |
| `version`    | The usage of bare `tps`, `-h`, `--help` and `--version`, `--help` of each command, an unknown command.                                               |
| `list`       | The five columns, two sessions, the empty `LAST` value, the long form with the option lines, a bad argument.                                         |
| `status`     | The window and pane table, the target text, the active pane, a missing session.                                                                      |
| `wait`       | A window by name and by index, a pane, a session, the exit codes 7, 5 and 0, `--poll`, the timeout with 124, a bad target.                           |
| `popup`      | The size and window rules, the option writes, the errors, the session it picks, the menu with several sessions, the refusal inside a popup.          |
| `run`        | The command list, `--name`, a taken name, `--split` with two panes, `--no-keep`, `--session` with a new window in order and with panes, `--layout`.  |
| `close`      | `--save-size` copying `@tum-last`, `--kill`, the message outside tmux, the detach inside a popup, a stale option, a window target and a pane target. |
| `flip`       | The newest run session opens, no run session and no popup is an error, a popup inside a popup closes.                                                |
| `log`        | `--log` before and after the command, `@tum-log`, `--max-size`, a new directory.                                                                     |
| `config`     | `size` from the config file, the `log` key, and a flag that beats both.                                                                              |
| `completion` | The command names, the options of each command, the session names, the window and pane targets.                                                      |

A test prints its name, and the suite prints a count at the end:

```
ok N/N
```

The number is the count of checks. It changes when a check is added.

A failure prints the case and the two values:

```
not ok: popup last size (want [100x20], got [90%x90%])
```

## Run one group

The script takes the name of a group:

```sh
bash test/test.sh wait
```

With no argument it runs every group. The exit code is 0 when every check passed, and 1 when one failed.

## What needs a client

`display-popup` and `display-menu` need a tmux client, and a test process has none. The suite runs these commands with `TMUX` set to a fake value, so `tps` takes the popup path and fails at the tmux call. That checks the arguments, the options and the message; the popup itself stays for a person at a terminal.

The `popup` and `close` groups also use a fake tmux that answers from variables. It gives `tps` a client tty and a session list, so the test sees which session `tps popup` picks, whether it opens the menu, and whether `tps close` detaches the client of the popup or calls `display-popup -C`. The fake is a stub, not a test of tmux.

## Other checks

```sh
make check          # bash -n on tps, the examples and the test script
```

## Manual checks

Two behaviours need a terminal and a pair of eyes:

```sh
tps popup work                 # a popup opens on the window of work
tps close                      # the popup closes, work keeps running
tmux list-sessions             # work is still in the list
```

The examples in `examples/` are a longer manual check, one job each.
