# tps run

Run a list of commands in a popup. The commands go into a new session, or into a session that already runs.

```sh
tps run [--session S] [--window W] [--split] [--layout L] [--size S] [--no-keep] [--name N] -- <cmd>...
```

```sh
tps run -- 'make test' 'make install' './check.sh'
```

## Two modes

`tps run` has two modes, and the mode decides whether the commands run one after the other or at the same time.

| Mode                | When           | Order of the commands                     |
| :---                | :---           | :---                                      |
| A new session       | No `--session` | One after the other, in one pane.         |
| An existing session | `--session S`  | In order, or at the same time. See below. |

A window has one pane for each command, or one pane for the whole list.

- A new session, with no `--split`: one pane, and the commands run one after the other.
- A new session, with `--split`: one pane for each command, and the commands run at the same time.
- `--session S`, with no `--window`: a new window named `run` in `S`. It runs the commands one after the other, or in one pane for each command with `--split`.
- `--session S --window W`: one new pane for each command in window `W`. The commands run at the same time. `--split` is implied, and `--layout` arranges the panes.

So: the commands run one after the other, unless you ask for panes. `--split` asks for panes in a new session, and `--window` asks for panes in a session that exists.

A command runs only when the command before it exited with 0. `tps run` prints the command before it runs it:

```
[tps] make test
...
[tps] make install
```

## Options

| Option        | Meaning                                                                                       |
| :---          | :---                                                                                          |
| `--session S` | Add the commands to the existing session `S`. Default: a new session.                         |
| `--window W`  | With `--session`: the window that gets the new panes. Without it: the window the popup shows. |
| `--layout L`  | Arrange the panes with a tmux layout. The five names are below.                               |
| `--size S`    | Popup size, `WxH` or `N%xN%`. Default: the `size` key of the config, then `90%x90%`.          |
| `--split`     | Run every command in a pane of its own, at the same time.                                     |
| `--name N`    | Session name. Default `tps-run-<pid>`.                                                        |
| `--no-keep`   | Kill the session when a command fails. A new session only.                                    |

The session name cannot hold `:` or `.`, because tmux uses both as separators.

`tps run` needs a tmux client, because it opens a popup. From a plain shell it prints `tps: run: not inside tmux; a popup needs a client` and exits 1.

## A new session

`tps run` creates a detached session, then shows it in a popup. The name of the session is `tps-run-<pid>`, or the name from `--name`.

In the normal mode, the session runs one small script. `tps` writes the script to a temporary directory, and each command of the list becomes one call in it. The script prints the command, runs it, and stops at the first failure.

`tps` also writes the options `@tum-keep` (`on` or `off`) and `@tum-cmd` (the list of commands) on the session. `--size` goes to `@tum-last`.

## An existing session

`--session S` puts the commands into a session that runs already, and the popup shows that session:

```sh
tps run --session api -- 'make test'
```

With no `--window`, `tps` adds one new window named `run` to `S`. That window holds one pane, and the commands run there one after the other. Add `--split` to give each command its own pane in that window:

```sh
tps run --session api --split -- 'tail -f app.log' 'htop'
```

With `--window W`, `tps` adds one new pane for each command to window `W` of `S`, and the commands run at the same time:

```sh
tps run --session work --window logs -- 'tail -f app.log' 'htop'
```

This splits the `logs` window in two and runs one command in each new pane.

`tps` does not set any `@tum-*` option on a session that it did not start. It sets `remain-on-exit on` on the window, so a pane stays after its command ends and you can read its output. The window and its panes keep running; `tps run` exits 0 when the popup closes.

`--name` and `--no-keep` belong to a new session, so both stop the command with a usage error when `--session` is there.

## Layouts

`--layout L` runs `tmux select-layout` on the window that got the panes, after they exist. This is how you shape the panes into a layout that you choose:

| Layout            | What you get                                             |
| :---              | :---                                                     |
| `even-horizontal` | The panes side by side, each the same width.             |
| `even-vertical`   | The panes one above the other, each the same height.     |
| `main-horizontal` | One main pane on top, the other panes below it.          |
| `main-vertical`   | One main pane on the left, the other panes on the right. |
| `tiled`           | The panes in a grid that fills the window.               |

```sh
tps run --split --layout tiled -- 'top' 'htop' 'watch -n1 df'
tps run --session work --window logs --layout main-vertical -- 'tail -f app.log' 'htop'
```

Any other name is a usage error: `tps: run: bad layout: L`, exit 2.

A layout needs two panes to do something. With one pane the window looks the same.

## A failure

On a failure, the script prints the code and the command, writes the code to the `@tum-rc` option and starts an interactive shell. The popup stays open, the error is on the screen, and the session keeps running.

When you close the popup, `tps run` reads `@tum-rc` and exits with that code. A run with no failure exits 0.

With `--no-keep`, the script exits at once and `tps` kills the session.

A failed command in an existing session prints its code in its pane and exits there. `tps` wrote no option, so it cannot read the code back, and `tps run` exits 0.

## A split

`--split` gives each command its own pane, and the commands run at the same time. A run of `top` and `htop` shows both, side by side:

```sh
tps run --split -- 'top' 'htop'
```

In this mode, `tps` writes one small script for each pane and splits the window once for each command after the first. It sets `remain-on-exit on`, so a pane stays after its command ends and you can read its output. A failing command writes its code to `@tum-rc`, and `tps run` exits with the first code it finds.

## The exit code

```sh
tps run -- 'make test' || echo "the tests failed: $?"
```

The exit code of the last failing command comes back to your shell. This works because `tps` waits for the popup to close before it reads the code. A run with `--session` exits 0, because the window stays in a session that `tps` does not own.

## Errors

| Case                         | Message                                                      | Exit code |
| :---                         | :---                                                         | :---      |
| No command after `--`        | `tps: run: give at least one command after --`               | 2         |
| A command before `--`        | `tps: run: put the commands after --`                        | 2         |
| Bad size                     | `tps: run: bad size: S`                                      | 2         |
| Bad layout                   | `tps: run: bad layout: L`                                    | 2         |
| Name with `:` or `.`         | `tps: run: the name cannot hold ':' or '.'`                  | 2         |
| `--name` with `--session`    | `tps: run: --name is for a new session; --session names one` | 2         |
| `--no-keep` with `--session` | `tps: run: --no-keep is for a session that tps run starts`   | 2         |
| Outside tmux                 | `tps: run: not inside tmux; a popup needs a client`          | 1         |
| The name is taken            | `tps: run: a session already has the name: N`                | 1         |
| No such session              | `tps: run: no such session: S`                               | 1         |
| No such window               | `tps: run: no such window: S:W`                              | 1         |
| No temporary directory       | `tps: run: cannot make a temporary directory`                | 1         |
| tmux refuses the session     | `tps: run: cannot start the session: N`                      | 1         |
| tmux refuses the window      | `tps: run: cannot add a window to S`                         | 1         |
| tmux refuses the split       | `tps: run: cannot split the window: S:W`                     | 1         |
| tmux refuses the layout      | `tps: run: cannot set the layout: L`                         | 1         |
| The popup did not open       | `tps: run: the popup did not open`                           | 1         |
