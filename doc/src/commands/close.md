# tps close

Close the popup, or close a window or a pane of a session. The session keeps running.

```sh
tps close [--save-size] [--kill] [target]
```

| Option        | Effect                                          |
| :---          | :---                                            |
| None          | Close the popup. The session keeps running.     |
| `--save-size` | Copy the size of the last popup to `@tum-size`. |
| `--kill`      | Kill the session too. A bare session only.      |

The close behaviours:

```sh
tps close                        # hide the session
tps close --save-size            # hide it, and keep this size for the next popup
tps close --kill work            # remove the session
tps close work:logs.1            # close one pane
tps close work:logs              # close one window
```

## The target

The target says what to close. Its form chooses the action:

| Target                | What tmux closes                      | `--kill` needed    |
| :---                  | :---                                  | :---               |
| `session`             | Nothing, or the session with `--kill` | yes, with `--kill` |
| `session:window`      | The window                            | no                 |
| `session:window.pane` | The pane                              | no                 |

`session` is the name of a session. `window` is a window index, a window name or a window id (`@1`). `pane` is a pane index or a pane id (`%3`).

`tps` checks the target before it acts. A missing session stops with `tps: close: no such session: S`. A missing window or pane stops with `tps: close: no such window or pane: TARGET`.

The closed window or pane is the one you name, and only that one. `tps` uses `kill-window` and `kill-pane`, so a window or a pane closes with or without `--kill`.

A bare session name still needs `--kill`, as before: a plain `tps close work` closes the popup and keeps the session. That rule keeps a key binding from ending the session you work in.

## Close the popup, keep the session

A popup holds a tmux client that is attached to the session. Close the popup and that client goes away. The session and its programs keep running.

There are two places to run `tps close`, and `tps` tells them apart by the client that runs it:

| Where             | What `tps` does                                                                   |
| :---              | :---                                                                              |
| Inside the popup  | Detaches the client of the popup. The popup closes and the session keeps running. |
| Outside the popup | Asks tmux to close the popup of this client, with `display-popup -C`.             |

Inside the popup you are in a client of your own, so `display-popup -C` there closes nothing: the popup belongs to the client that opened it. `tps` finds the popup client in `@tum-popup` and detaches it with `tmux detach-client -t <tty>`. The attach in the popup ends, and with it the popup. The session stays. The close takes about 50 ms.

`tps` knows that it is inside a popup from `@tum-popup-pid`: the process number of the popup, which must still run and must still be a `tps _popup-shell` process. A leftover option is not enough. That check is why `tps close --kill` cannot kill the session you are in by mistake.

These also close the popup, from inside:

| Way       | What to do                                                        |
| :---      | :---                                                              |
| A key     | `prefix + Escape`, when you load the keys of `tps-bindings.conf`. |
| tmux      | Run `tmux detach-client` in a shell inside the popup.             |
| The shell | Exit the shell or the program that the popup shows.               |

The key `prefix + X` is the other one: it closes the popup and kills the session. Read the title of the popup, `tps: <session>`, before you press it.

`prefix + Escape` can take about one second, because tmux waits `escape-time` for ESC, and inside a popup two clients wait. The bindings file sets `escape-time 10`, which makes the close take about 15 ms. Read [Bindings](../bindings.md) for the numbers.

## Saving a size

`tps popup --size 120x40` uses that size for one popup and leaves `@tum-size` alone. When 120x40 is the size you want every time, close the popup with:

```sh
tps close --save-size
```

`tps close --save-size` copies `@tum-last` to `@tum-size`. A later `tps popup` with no `--size` starts at 120x40.

If the session has no `@tum-last`, `tps close` prints `tps: close: no popup size to save for NAME` and goes on with the close.

## Outside a popup

In tmux, when no popup is open on your client, `tps close` does nothing and exits 0. A key binding that calls it is then harmless.

From a plain shell, outside tmux, there is no client. `tps` prints `tps: close: not inside tmux; no popup to close` and exits 1. `--kill NAME` works there, because it only needs the session.

## Killing

```sh
tps close --kill work
tps close --kill             # inside the popup: kills the session it shows
```

`--kill` on a session needs a session: the name you give, or the session of the popup that you are in. A bare `tps close --kill` outside a popup stops with `tps: close: --kill needs a session when no popup is open` and kills nothing. Without that rule, a key that calls it would kill the session you work in.

With a name, `tps close` checks that the session exists before it kills it, and exits 1 when the kill fails.

## Errors

| Case                      | Message                                                    | Exit code |
| :---                      | :---                                                       | :---      |
| No such session           | `tps: close: no such session: NAME`                        | 1         |
| No such window or pane    | `tps: close: no such window or pane: TARGET`               | 1         |
| Outside tmux, no `--kill` | `tps: close: not inside tmux; no popup to close`           | 1         |
| Unknown option            | `tps: close: unknown option: --x`                          | 2         |
| Two targets named         | `tps: close: one target only`                              | 2         |
| `--kill` with no session  | `tps: close: --kill needs a session when no popup is open` | 1         |
| The popup would not close | `tps: close: cannot close the popup on TTY`                | 1         |
| The popup has no client   | `tps: close: cannot find the client of the popup on NAME`  | 1         |
| The session kill failed   | `tps: close: cannot kill the session: NAME`                | 1         |
| The window kill failed    | `tps: close: cannot kill the window: TARGET`               | 1         |
| The pane kill failed      | `tps: close: cannot kill the pane: TARGET`                 | 1         |
