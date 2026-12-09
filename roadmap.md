# tps — a tmux session in a popup

`tps` shows a tmux session in a popup. The session keeps running while the popup is closed, so you can hide work and come back to it. Close the popup before lunch, open it after lunch, and the shell, the windows and the panes are where you left them.

A popup is small by default. Make it full screen when you want that: ask for it with `--size full`, or store the size in the session.

Three rules keep `tps` small:

- **tmux is the source of truth.** `tps` asks tmux for every fact and keeps no list of sessions.
- **The data lives in the session.** The size, the window and the log path are tmux user options with the `@tum-` prefix. Kill the session and its data goes with it. No orphan files, no repair command.
- **Each command has one job.** A command that runs one tmux call belongs in `tmk`, not here.

`tps` is one bash script. A Perl version with the same command line can follow later without a change to the outside.

## Install

```bash
make install            # /usr/local/bin/tps, the completion and the bindings example
make test               # 286 checks, on a private tmux server
make book               # the mdbook site, see doc/
```

`make install` takes `PREFIX`, `DESTDIR`, `BASHCOMPDIR` and `MAN1DIR`, and it installs the manual page `doc/tps.1`. `make help` lists every target. It also copies `completion/tps.bash`, the bash completion, to the bash completion directory.

You need bash and tmux 3.4 or newer. Run `tps` inside tmux, because a popup needs a tmux client. A command that only reads, such as `tps list` or `tps status`, works from any shell.

## The commands

| Command                                                  | What it does                                                                         |
| :---                                                     | :---                                                                                 |
| `tps popup [session] [--window W] [--size S]`            | Show a session in a popup. No name: the only other session, or a menu of the others. |
| `tps run [options] -- <cmd>...`                          | Run commands in order in one pane, or side by side with `--split`.                   |
| `tps run --session S [--window W] [--layout L]`          | Add a window or panes to a session that is already there.                            |
| `tps close [--save-size] [--kill] [target]`              | Close the popup, a window (`s:w`) or a pane (`s:w.p`).                               |
| `tps flip`                                               | Show the newest run session in a popup, or close the open popup.                     |
| `tps list [-l]`                                          | One line per session; `-l` (or `--long`) adds the `@tum-*` options of each session.  |
| `tps status [session]`                                   | Windows, panes and the command that each pane runs.                                  |
| `tps wait <target> [--timeout N] [--grace N] [--poll S]` | Wait until a session, a window or a pane closes, then exit with its code.            |

`tps` on its own, `tps -h` and `tps --help` print the command list. Every command takes `--help`, and `--log <file>` and `--max-size <n>` for the log, before or after its own options.

## popup

`tps popup` shows the session you name. With no name it shows the only other session, and several sessions open the menu. It never puts the session you are in into the popup: a popup on that session attaches a second client to it and changes nothing on your screen.

A popup is a client, and tmux allows one popup for each client. So `tps popup` refuses to run inside a popup, and a key binding runs `tps popup` with `run-shell` and not `display-popup -E "tps popup"`.

It picks the size in this order:

1. `--size` on the command line. This one call only.
2. `@tum-size` of the session.
3. `size` in `~/.config/tps/config`.
4. `90%x90%`.

A size is `WxH` or `N%xN%`. `full` is short for `100%x100%`.

The popup opens on the last window that was shown, or on the current window. `--window W` picks another one, by index or by name.

The command writes `@tum-window`, `@tum-popped` and `@tum-last`, then opens the popup. It does not change `@tum-size`: that is the job of `tps close --save-size`.

## run

`tps run` puts the commands in a popup. There are two shapes.

A session of its own, when you give no `--session`. tps starts the session, shows it in a popup, and runs the commands one after the other in one pane. A command runs only when the one before it exited with 0.

```bash
tps run -- 'make test' 'make install' './check.sh'
```

- A failure stops the list. The session stays, with the error on the screen, so you can read it after the popup closes.
- `--no-keep` kills the session on a failure instead.
- `--split` gives each command its own pane. The commands then run at the same time. Use it for two programs that both need the screen, such as `top` and `htop`.
- `--layout L` arranges the panes: `even-horizontal`, `even-vertical`, `main-horizontal`, `main-vertical` or `tiled`.
- `--name N` names the session. The default is `tps-run-<pid>`.
- The exit code is the code of the failing command, or 0.

A session that is already there, with `--session S`. tps adds the commands to `S`.

- Without `--window`, tps makes a new window named `run` in `S` and runs the commands in order in it. With `--split`, each command gets a pane in that new window.
- With `--window W`, each command gets a new pane in window `W`, and the commands run at the same time. `--layout` arranges those panes.
- tps sets no `@tum-*` option on a session that it did not start, and exits 0 when the popup closes.
- `--name` and `--no-keep` are for a new session, so tps refuses them together with `--session`.

## close

| Flag          | Effect                                                |
| :---          | :---                                                  |
| none          | Close the popup. The session keeps running.           |
| `--save-size` | Also write the size of the last popup to `@tum-size`. |
| `--kill`      | Also kill the session.                                |

`tps close` works in two places. Inside the popup it detaches the client of the popup, which ends the attach and closes the popup. Outside the popup it calls `display-popup -C`. A popup belongs to the client that opened it, so the first case needs `@tum-popup`: the tty of the popup client.

"Inside a popup" needs proof, not a guess. `tps` reads the session of its own pane from `TMUX_PANE`, and trusts `@tum-popup-pid` only while that process runs and its command line holds `_popup-shell`. A stale option, or a slow tmux, cannot make `tps close --kill` kill the session you are in.

`--kill` needs a session, either a name or the session of the popup you are in. A bare `tps close --kill` outside a popup kills nothing: a key that calls it must not kill the session you work in.

## flip

`tps flip` is the key for one popup that comes and goes. It looks at two things:

1. A popup is open here: `tps flip` closes it.
2. No popup is open: `tps flip` shows the newest session that `tps run` started.

With no popup and no run session, `tps flip` closes the popup of this client, or exits 1 with an error.
A run session holds `@tum-cmd`, so `tps` finds the run sessions with one `list-sessions` call and picks the newest one.
The binding is `prefix + F`.

## list and status

`tps list` prints one line per session:

- `ATTACHED`: a client shows the session.
- `AGE`: the time since tmux created the session.
- `POPUP`: a popup shows the session now.
- `LAST`: the time of the last `tps popup`, or `-`.

`tps list -l` adds the data of the session: the `@tum-*` options, one `name=value` line under the session, in sorted order. A session with no `@tum-*` option shows no extra line. This is the way to read the options; tps has no separate command for them.

`tps status <session>` prints one line per pane, from one `tmux list-panes` call: window index, pane index, target, the running command and a mark for the active pane. With no name it uses the current session.

## wait

```bash
tps wait work:build --timeout 120 --grace 5
tps wait work:logs.1 --poll 1
```

`tps wait` blocks until the target closes, then exits with the code of the command that ran in it. The target is a session (`work`), a window (`work:build`) or a pane (`work:logs.1`). tmux accepts a name or an index.

- For a window or a pane, `tps` sets `remain-on-exit on`, so the exit code is readable after the command ends. It then removes the target.
- For a session, `tps wait` exits with 0 when the session is gone.
- `--timeout N` stops the wait after N seconds, default 60.
- `--grace N` is the pause before the kill, default 5 seconds.
- `--poll S` is the pause between two checks, default 0.2 seconds. The config key `poll` sets the default.
- After a timeout, `tps wait` prints a message, waits the grace period, kills the target and exits with 124.

tps polls, because tmux has no command that waits for a target to close. `tmux wait-for` waits for a channel, and the command must signal that channel itself, so it cannot watch a target that already runs.

## Where the data lives

Session options, `tmux set-option -t <session>`:

| Option           | Meaning                                          | Default        |
| :---             | :---                                             | :---           |
| `@tum-size`      | Popup size, `WxH` or `N%xN%`.                    | `90%x90%`      |
| `@tum-window`    | Window to show when the popup opens.             | Current window |
| `@tum-popped`    | Epoch seconds of the last popup.                 | Not set        |
| `@tum-last`      | Size of the last popup, for `close --save-size`. | Not set        |
| `@tum-popup`     | TTY of the client that shows the popup now.      | Not set        |
| `@tum-popup-pid` | Process number of the popup.                     | Not set        |
| `@tum-keep`      | Keep a `tps run` session after a failure.        | `on`           |
| `@tum-rc`        | Exit code of a failed `tps run` command.         | Not set        |
| `@tum-cmd`       | The command list of a `tps run` session.         | Not set        |
| `@tum-log`       | Log file of this session.                        | Not set        |

A session with no `@tum-*` option is a normal tmux session. Any tmux session works with `tps`; nothing marks it as adopted.

## Config and bindings

Two files can live in `~/.config/tps/`. Both are optional.

`config` holds the defaults, one `key=value` per line, `#` for comments:

```text
size = 80%x60%
log = ~/.local/state/tps/tps.log
log_max = 100000
poll = 0.5
```

`TPS_CONFIG_DIR` points `tps` at another directory. A command line flag always wins over the config file.

`bindings` holds tmux `bind-key` lines. Your tmux config loads it:

```text
source-file ~/.config/tps/bindings
```

`make install` writes an example to `$PREFIX/share/tps/tps-bindings.conf`. The defaults are `prefix + t` for another session in a popup, `prefix + F` to flip the popup, `prefix + Escape` to close, and `prefix + X` to close and kill the session. `tps-bindings.conf` has the full file. The keys call `run-shell`, so `tps` opens the popup and the menu itself.

## Logging

`tps` writes no log unless you ask for one. Three ways to ask:

- `--log <file>` on any command.
- `log` in the config file.
- `@tum-log` on the session, which beats the config file for that session.

`--max-size <n>` stops the writing when the file reaches n bytes. `tps` never rotates a log.

## Errors and exit codes

| Code | Meaning                                                                   |
| :--- | :---                                                                      |
| 0    | The command did the job.                                                  |
| 1    | An error: no session, no window, no popup, no client.                     |
| 2    | A usage error: an unknown command or option, a missing value, a bad size. |
| 3    | A missing dependency. Reserved; no command uses it today.                 |
| 124  | `tps wait` reached its timeout and killed the window.                     |

Messages go to stderr with the `tps:` prefix. Data goes to stdout. A tmux binding has no stderr, so a command that runs from a binding prints nothing: read the log instead.

Nothing prompts and nothing retries. `tps` has no `--force` flag; a broadcast to many panes needs none.

## tmk

`tmk` is the command line for single tmux calls: `new`, `kill`, `send`, `capture`, `split`, `log` and the rest. It lives in [Tmux-Wrapper-Simple](https://github.com/nkh/Tmux-Wrapper-Simple).

`tps` does not call `tmk`. Its commands do work that needs more than one tmux call: a popup, a wait, a table, an option. A command that only wraps one tmux call goes to `tmk` and stays out of `tps`. When `tps` needs such a command, the command lives here until it is merged into `tmk`.

`make install` prints a note when `tmk` is not on `PATH`. It does not stop the install.

## Limits

`tps` does not rotate a log, add a picker such as fzf, preview a session in the list, keep JSON state, or run a daemon. It does not lock files, because it has no state file to lock. Each of these is a job for another tool, or for a much larger program.

## Examples and docs

`examples/` holds 30 scripts that each show one command. Start at `examples/01-hello-popup.sh`, or read the table in `examples/README.md`. Every script creates the sessions it needs and removes them at the end.

`doc/` holds the mdbook: install, quick start, one chapter per command, state, bindings, errors, logging, examples, design and testing. `make book` builds it, `make book-serve` serves it on port 3000.

`demo_poc/` holds the first proof of concept, `main.sh` and `window_b.sh`. It shows the popup, the hidden status bar and a window that closes itself. `tps` repeats that behaviour without the hardcoded names and the timers.

## Tests

`make test` runs its checks on a private tmux server, so your own sessions are safe. The checks cover the help of every command, the exit codes, `list`, `list -l`, `status`, `wait`, `popup`, `run`, `close`, `flip`, the log, the config file, and the bash completion. The `run` checks add a window and panes to an existing session and apply a layout; the `close` checks close one pane and one window; the `wait` checks wait for a session, a window and a pane; the completion checks that each command has its own options and its own kind of argument. Two checks use a fake tmux to see the session that `tps popup` picks when you name none, and the client that `tps close` detaches inside a popup.

`bash test/test.sh <group>` runs one group: `version`, `list`, `status`, `wait`, `popup`, `run`, `close`, `log`, `config` or `completion`.
