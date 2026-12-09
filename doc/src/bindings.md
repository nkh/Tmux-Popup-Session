# Bindings

A binding runs a `tps` command, so you can open or close a popup without leaving the session you work in.

## Four keys

Put these lines in `~/.tmux.conf`, then reload the file with `tmux source-file ~/.tmux.conf`:

```tmux
set-option -s escape-time 10
bind-key t run-shell "tps popup"
bind-key F run-shell "tps flip"
bind-key Escape run-shell "tps close"
bind-key X run-shell "tps close --kill"
```

| Key               | What it does                                                    |
| :---              | :---                                                            |
| `prefix + t`      | `tps popup`: another session in a popup; several open the menu. |
| `prefix + F`      | `tps flip`: show the newest run session, or close the popup.    |
| `prefix + Escape` | `tps close`: close the popup, keep the session.                 |
| `prefix + X`      | `tps close --kill`: close the popup and kill the session.       |

A menu is not a command: `tps popup` with no session name opens it when more than one other session exists.

## Why escape-time

`prefix + Escape` was slow: about one second to close the popup. The cause is in tmux, not in `tps`.

tmux waits `escape-time` after an ESC before it acts on it. The wait lets tmux tell a plain ESC from the start of a key sequence. The default is 500 ms. Inside a popup two clients decode the ESC: the client that owns the popup and the client of the popup, so the wait happens twice.

These numbers come from tmux 3.4, measured with a real client:

| Key                          | `escape-time` | Time until the binding runs |
| :---                         | :---          | :---                        |
| `prefix + q` (any plain key) | 500           | 5 ms                        |
| `prefix + Escape`            | 500           | 504 ms                      |
| `prefix + Escape`            | 10            | 15 ms                       |

`set-option -s escape-time 10` makes the close take about 15 ms. The `-s` flag writes a server option, so the line changes the whole tmux server. The only effect on other keys is a shorter wait for ESC: a terminal sends an escape sequence in one piece, so tmux still reads it as one key.

`tps-bindings.conf` starts with that line. Add it to `~/.tmux.conf` yourself when you write the keys by hand.

## Why run-shell

Each key runs `tps`, and `tps` opens the popup or the menu itself. Do not wrap the command in `display-popup`. tmux allows one popup for each client, so `display-popup -E "tps popup"` opens a popup that then fails to open the one you asked for.

`run-shell` runs the command with the client that pressed the key, so `tps` finds the client and opens its popup there. `prefix + t` opens `tps popup` with no session name: `tps` shows the only other session, or the menu when there are more. It never puts the session you are in into the popup.

A binding has no terminal of its own, so a message from `tps` has no screen to go to. Give the binding a log file when you want to see what happened:

```tmux
bind-key t run-shell "tps --log ~/.local/state/tps/bindings.log popup"
```

## Your own keys

Any free key works:

```tmux
bind-key b run-shell "tps popup build --window logs --size 80%x50%"
bind-key a run-shell "tps run --session build -- 'make test'"
bind-key Q run-shell "tps close build:logs"
bind-key W run-shell "tps wait build:logs.0"
```

The first opens the `logs` window of the `build` session in a popup at half the screen. The second adds a window with `make test` to the `build` session. The third closes one window. The fourth waits for the first pane of that window.

## A file for the bindings

The repository ships `tps-bindings.conf`, four keys ready to load, and the `escape-time` line. Put it in place and source it from `~/.tmux.conf`:

```sh
mkdir -p ~/.config/tps
cp /usr/local/share/tps/tps-bindings.conf ~/.config/tps/bindings
```

```tmux
source-file ~/.config/tps/bindings
```

This file is a tmux file: one command per line, and `#` starts a comment. `tps` does not read it; tmux does, when you source it.

## Inside the popup

The popup shows a session, so it has the same prefix key as the session. `prefix + Escape` closes the popup and leaves the session, which is a safe way out.

`prefix + X` closes the popup and kills the session of the popup. Check the name in the popup title, `tps: <session>`, before you press it.

The full text of every command is in the man page: `man tps`.
