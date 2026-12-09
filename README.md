# tps — a tmux session in a popup

`tps` shows a tmux session in a popup. The session keeps running while the popup is closed, so you can hide work and come back to it.

```bash
tps popup work       # another session, in a popup
tps popup            # the only other session, or the menu
tps run -- 'make test' 'make install'
```

## Install

```bash
git clone https://github.com/nkh/Tmux-Popup-Session.git
cd Tmux-Popup-Session
make test               # 286 checks, on a private tmux server
make install            # /usr/local/bin/tps, PREFIX=/usr/local by default
man tps                 # the full manual page, installed by make install
```

You need bash and tmux 3.4 or newer. Run `tps` inside tmux: a popup needs a client.

## The commands

| Command                                                      | What it does                                             |
| :---                                                         | :---                                                     |
| `tps popup [session] [--window W] [--size S]`                | Show a session in a popup.                               |
| `tps run [--session S] [--split] [--layout L] -- <cmd>...`   | Run commands in a popup or a window.                     |
| `tps close [--save-size] [--kill] [session[:window[.pane]]]` | Close the popup, a window or a pane.                     |
| `tps flip`                                                   | Show or hide the newest run session.                     |
| `tps list [-l]`                                              | All sessions, one line each; `-l` adds `@tum-*` options. |
| `tps status [session]`                                       | Windows and panes of a session.                          |
| `tps wait <target> [--timeout N] [--poll S]`                 | Wait for a session, window or pane, get its exit code.   |

`tps` on its own, `tps -h` and `tps --help` print the command list. `tps <command> --help` prints the help of one command. `tps list --long` is the same as `tps list -l`.

`tps` keeps no registry and no state file. The settings of a session are tmux user options that start with `@tum-`, so they live and die with the session. Kill the session and nothing is left behind.

## Size

A popup is small by default. Ask for the whole screen:

```bash
tps popup --size full
tps popup --size 80%x60%
```

A size from the command line lasts for that call. `tps close --save-size` writes it to `@tum-size`, so the next popup uses it too.

## Commands in a popup

`tps run` starts a session, shows it in a popup, and runs the commands in order in one pane. A failure stops the list, and the session stays so you can read the error.

`--split` gives each command its own pane, for programs that both need the screen. The commands then run at the same time:

```bash
tps run --split -- 'top' 'htop'
```

`--no-keep` kills the session when a command fails. `--layout` arranges the panes.

`--session S` adds the commands to a session that is already there, instead of starting a new one. Without `--window`, tps makes a new window named `run` in `S` and runs the commands in order there. With `--window W`, each command gets a new pane in window `W`, and the commands run at the same time:

```bash
tps run --session api --window logs --layout tiled -- 'tail -f app.log' 'htop'
```

`tps close` takes a target too, so it can close one window or one pane:

```bash
tps close 'api:logs.1'     # one pane
tps close api:logs         # one window
tps close --kill api       # the session
```

## Key bindings

`tps-bindings.conf` has the defaults. Copy it and load it from your tmux config:

```bash
mkdir -p ~/.config/tps
cp tps-bindings.conf ~/.config/tps/bindings
printf 'source-file ~/.config/tps/bindings\n' >> ~/.tmux.conf
```

`prefix + t` opens another session in a popup; when several sessions are there, it opens a menu of them. `prefix + F` flips the popup: it shows the newest run session, or closes the popup. `prefix + Escape` closes the popup and keeps the session, and `prefix + X` closes it and kills the session. The keys run `tps` itself with `run-shell`, not `display-popup`: tmux allows one popup for each client.

The file also sets `escape-time` to 10 ms. With the default of 500 ms, `prefix + Escape` waits half a second, and inside a popup it waits about a second, because two clients decode the ESC.

## Completion

Bash completion finishes each command on its own: sessions for `popup` and `status`, sessions, windows and panes for `close` and `wait`, and the options of each command for all of them. `run` completes `--session`, `--window` and `--layout`.

```bash
source completion/tps.bash     # now: tps popup <TAB>
```

`make install` puts the file in the bash completion directory. See `doc/src/completion.md`.

## Documentation

- `man tps` or `make man` shows the manual page, `doc/tps.1`. It covers every command, option, exit code, tmux option, file and example.
- `roadmap.md` is the specification: commands, options, data, errors and limits.
- `doc/` is the mdbook: one chapter per command, plus install, quick start, bindings, logging and testing. Run `make book`, or `make book-serve` for a local site.
- `examples/` holds 30 runnable scripts, one per feature. `examples/README.md` lists them.
- `demo_poc/` holds the first proof of concept: `main.sh` and `window_b.sh`.

## Tests

```bash
make test                    # every group
bash test/test.sh wait       # one group
make check                   # syntax check of the script, examples and tests
```

The tests start their own tmux server, so they do not touch your sessions.

## Development

`tps` is one bash script with no dependency outside bash and tmux. The popup runs `tps _popup-shell`, an internal command; it is not in the help.

`tmk`, the command line for single tmux calls, lives in [Tmux-Wrapper-Simple](https://github.com/nkh/Tmux-Wrapper-Simple). `tps` does not call it, and it does not copy it.
