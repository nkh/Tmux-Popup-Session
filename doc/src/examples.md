# Examples

The `examples/` directory holds 30 scripts. Each one shows one job of `tps` and runs on its own. Each script makes the sessions it needs and removes them at the end.

```sh
./examples/01-hello-popup.sh
```

The first comment lines of a script say what it shows, when to use it, and the result to expect. The scripts find `tps` at `../tps` and honour the `TPS` variable.

## What you need

- tmux 3.4 or newer, and a shell.
- The `tps` script of this repository.

A script that opens a popup needs a tmux client, so run it inside tmux. The other scripts work from any shell, as long as a tmux server runs.

## The 30 examples

| Example                     | What it shows                                         | Needs a client |
| :---                        | :---                                                  | :---           |
| `01-hello-popup.sh`         | The smallest call: popup, then close.                 | yes            |
| `02-popup-named-session.sh` | Popup a session by name, then read its options.       | yes            |
| `03-popup-size.sh`          | `--size 120x40`, a fixed size in cells.               | yes            |
| `04-popup-full-screen.sh`   | `--size full`, the whole terminal.                    | yes            |
| `05-popup-percent.sh`       | `--size 80%x60%`, a size that follows the client.     | yes            |
| `06-popup-window.sh`        | `--window logs`, and `@tum-window` remembers it.      | yes            |
| `07-popup-default-size.sh`  | `@tum-size` as the default of a session.              | yes            |
| `08-save-size.sh`           | `tps close --save-size` keeps the size you used.      | yes            |
| `09-close-popup.sh`         | `tps close` ends the popup, not the session.          | yes            |
| `10-list-sessions.sh`       | `tps list`: attached, age, popup, last popup.         | no             |
| `11-status-session.sh`      | `tps status`: windows, panes, commands.               | no             |
| `12-list-long.sh`           | `tps list -l`: the `@tum-*` options of a session.     | no             |
| `13-run-one.sh`             | `tps run` with one command.                           | yes            |
| `14-run-chain.sh`           | A list of commands, in order.                         | yes            |
| `15-run-split.sh`           | `--split`: two commands in two panes.                 | yes            |
| `16-run-no-keep.sh`         | `--no-keep`: a failure kills the session.             | yes            |
| `17-run-name.sh`            | `--name`: choose the session name.                    | yes            |
| `18-run-size.sh`            | `--size` for a run popup.                             | yes            |
| `19-run-failure.sh`         | A failing step, its code, and its message.            | yes            |
| `20-wait-window.sh`         | `tps wait` returns the code of the window.            | no             |
| `21-wait-timeout.sh`        | `--timeout 2 --grace 1`, then exit 124.               | no             |
| `22-wait-exit-code.sh`      | Two windows, two codes: 0 and 5.                      | no             |
| `23-popup-menu.sh`          | `tps popup` with no name: a menu of the sessions.     | yes            |
| `24-bindings-install.sh`    | The four keys and `escape-time`, on a private server. | no             |
| `25-log-to-file.sh`         | `--log`: one line per action.                         | no             |
| `26-log-max-size.sh`        | `--max-size 300`: the log stops growing.              | no             |
| `27-tmk-companion.sh`       | `tmk` makes the session, `tps` shows it.              | yes            |
| `28-multi-session.sh`       | One popup, three sessions, in turn.                   | yes            |
| `29-cleanup.sh`             | `tps close --kill`, with no prompt.                   | no             |
| `30-bad-size.sh`            | Exit code 2 for a typo, 1 for a real error.           | no             |

## The split example

`15-run-split.sh` runs two commands in one window, one pane each. The pane stays after its command ends, because `--split` sets `remain-on-exit on`. The popup shows both commands at the same time.

## The two log examples

`25-log-to-file.sh` and `26-log-max-size.sh` put `--log` before or after the command name. Both forms work, and the log line appears for every command that writes one:

```sh
tps --log FILE --max-size 300 status my-session
```

The `--max-size` ceiling stops the writes at 300 bytes. The file stays as it is, and `tps` does not rotate it.

## A private tmux server

Keep your own sessions and keys out of an example: give the example a server of its own.

```sh
TPS_SOCKET=demo ./examples/10-list-sessions.sh
tmux -L demo kill-server
```

`tps` reads `TPS_SOCKET`, and so do the examples that set up sessions. The test suite of the repository uses the same trick.

## Read them in order

The list follows the order of the book: the popup commands first, then the read-only commands, then `run`, then `wait`, then the bindings, the log and the cleanup. A reader who starts at 01 meets each idea before the next one.

## The scripts are bash

An example is a plain bash script:

```bash
#!/usr/bin/env bash
# 01-hello-popup.sh - the smallest call: popup, then close.
set -eu
...
```

Copy one, change the session name or the size, and you have your own command.
