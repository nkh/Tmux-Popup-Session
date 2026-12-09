# tps examples

Thirty small scripts. Each one shows one job of `tps` and runs on its own.

Run an example from the root of the repository:

```sh
./examples/01-hello-popup.sh
```

Each script prints a title, runs `tps`, and removes the sessions it made. Its
first comment lines say what it shows, when to use it, and the result to expect.

## What you need

- tmux 3.4 or newer, and a shell.
- The `tps` script of this repository. The examples find it at `../tps` and
  honour `TPS` when you set it.

The examples that open a popup need a tmux client, so run them inside tmux. The others work from any shell, as long as a tmux server runs.

## The examples

| Example                     | What it shows                                     | Needs a client |
| :---                        | :---                                              | :---           |
| `01-hello-popup.sh`         | The smallest call: popup, then close.             | yes            |
| `02-popup-named-session.sh` | Popup a session by name, then read its options.   | yes            |
| `03-popup-size.sh`          | `--size 120x40`, a fixed size in cells.           | yes            |
| `04-popup-full-screen.sh`   | `--size full`, the whole terminal.                | yes            |
| `05-popup-percent.sh`       | `--size 80%x60%`, a size that follows the client. | yes            |
| `06-popup-window.sh`        | `--window logs`, and `@tum-window` remembers it.  | yes            |
| `07-popup-default-size.sh`  | `@tum-size` as the default of a session.          | yes            |
| `08-save-size.sh`           | `tps close --save-size` keeps the size you used.  | yes            |
| `09-close-popup.sh`         | `tps close` ends the popup, not the session.      | yes            |
| `10-list-sessions.sh`       | `tps list`: attached, age, popup, last popup.     | no             |
| `11-status-session.sh`      | `tps status`: windows, panes, commands.           | no             |
| `12-list-long.sh`           | `tps list -l`: the `@tum-*` options of a session. | no             |
| `13-run-one.sh`             | `tps run` with one command.                       | yes            |
| `14-run-chain.sh`           | A list of commands, in order.                     | yes            |
| `15-run-split.sh`           | `--split`: two commands in two panes.             | yes            |
| `16-run-no-keep.sh`         | `--no-keep`: a failure kills the session.         | yes            |
| `17-run-name.sh`            | `--name`: choose the session name.                | yes            |
| `18-run-size.sh`            | `--size` for a run popup.                         | yes            |
| `19-run-failure.sh`         | A failing step, its code, and its message.        | yes            |
| `20-wait-window.sh`         | `tps wait` returns the code of the window.        | no             |
| `21-wait-timeout.sh`        | `--timeout 2 --grace 1`, then exit 124.           | no             |
| `22-wait-exit-code.sh`      | Two windows, two codes: 0 and 5.                  | no             |
| `23-popup-menu.sh`          | `tps popup` with no name: a menu of the sessions. | yes            |
| `24-bindings-install.sh`    | The four keys, on a private tmux server.          | no             |
| `25-log-to-file.sh`         | `--log`: one line per action.                     | no             |
| `26-log-max-size.sh`        | `--max-size 300`: the log stops growing.          | no             |
| `27-tmk-companion.sh`       | `tmk` makes the session, `tps` shows it.          | yes            |
| `28-multi-session.sh`       | One popup, three sessions, in turn.               | yes            |
| `29-cleanup.sh`             | `tps close --kill`, with no prompt.               | no             |
| `30-bad-size.sh`            | Exit code 2 for a typo, 1 for a real error.       | no             |

## Examples 25 and 26

These two show the log options. They use `--log` and `--max-size` before the
command name:

```sh
tps --log FILE --max-size 300 status my-session
```

They stop with a message when `tps` writes no log line for the command.

## A private tmux server

To keep your sessions and your keys out of it, give the examples a server of
their own:

```sh
TPS_SOCKET=demo ./examples/10-list-sessions.sh
tmux -L demo kill-server
```

`tps` itself reads `TPS_SOCKET`, and so do the examples that set up sessions.
