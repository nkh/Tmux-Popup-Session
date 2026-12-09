# Quick start

Two minutes from a clone to a popup.

## 1. Look at the sessions

```sh
tps list
```

```
SESSION                  ATTACHED AGE      POPUP LAST
work                     yes      1h02m    no    -
notes                    no       8m12s    no    -
```

The columns say which session you are in, how old it is, and whether a popup shows it now. `tps list -l` adds the `@tum-*` options of each session, one `name=value` line under it.

## 2. Show a session in a popup

Sit in any tmux session and run:

```sh
tps popup notes
```

A popup opens on the window in `@tum-window`, or the current window of `notes`. Close it with `prefix + Escape` or `tps close`, and the session keeps running.

With no argument, `tps` shows the only other session. When there are more, it opens the menu. It never shows the session you are in:

```sh
tps popup
```

A popup needs a tmux client. Outside tmux, `tps popup` exits 1 with a message.

## 3. Run a job in a popup

```sh
tps run -- 'make test' 'make install'
```

Each command runs in order, and a command starts only when the one before it exited with 0. The output stays on the screen. On a failure the popup stays open on a shell, so you can read the error and close the popup when you are done.

Two programs side by side need one flag:

```sh
tps run --split -- 'top' 'htop'
```

## 4. Add four keys

Put these lines in your tmux configuration and reload it:

```tmux
set-option -s escape-time 10
bind-key t run-shell "tps popup"
bind-key Escape run-shell "tps close"
bind-key X run-shell "tps close --kill"
```

Now `prefix + t` opens another session in a popup, or the menu of the other sessions when there are several. `prefix + Escape` closes the popup and keeps the session, and `prefix + X` closes it and kills the session. The `escape-time` line makes the Escape key quick: with the default of 500 ms, tmux waits half a second for ESC, and inside a popup it waits about a second. `run-shell` runs the command with the client that pressed the key, so the popup finds its client. Do not wrap these commands in `display-popup`: tmux allows one popup for each client.

The repository ships these keys in `tps-bindings.conf`. See [Bindings](bindings.md) and `man tps`.

That is the whole tool. The rest of this book covers one command at a time.
