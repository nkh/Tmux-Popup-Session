# tps popup

Show a session in a popup.

```sh
tps popup [session] [--window W] [--size S]
```

Name the session. With no name, `tps` shows the only other session; when there are more, it opens the menu. The menu is not a command of its own: it is what `tps popup` does when several sessions exist.

`tps` never puts the session you are in into the popup. A popup on that session attaches a second client to it, and the screen you already see does not change.

## Never the current session

`tps popup` with no name looks for a session other than the one of your client:

```sh
tps popup            # the only other session, or the menu
tps popup work       # the session you name
```

With no other session, `tps popup` stops with `tps: popup: no other session; name one`. To show the session you are in, add its name: `tps popup "$(tmux display-message -p '#{session_name}')"`.

Without a client, `tps` cannot tell which session you see, so it does not guess. `tps popup` then stops with `tps: popup: no client here; name a session`.

## One popup per client

tmux allows one popup for each client. Inside a popup, a second `tps popup` cannot open, so `tps` stops at once:

```
tps: popup: a popup is open here, on work; run 'tps close' first
```

This is why a key binding runs `tps popup` and not `display-popup -E "tps popup"`. The second form opens a popup that then fails to open the one you asked for. See [Bindings](../bindings.md).

## Options

| Option       | Meaning                                                                                             |
| :---         | :---                                                                                                |
| `--window W` | Window to show. Default: the window in `@tum-window`, then the current window of the session.       |
| `--size S`   | Popup size, `WxH` or `N%xN%`. Default: `@tum-size`, then `size` in the config file, then `90%x90%`. |

`--size full` is a shortcut for `100%x100%`, the whole terminal. `--window` needs a session name on the same line.

## Size

A size is a number of cells (`120x40`) or a percentage of the client (`80%x60%`). A percentage follows the client when the terminal changes size, so it is a good default for a laptop.

`tps` takes the size from the first place that has one: the `--size` flag, the `@tum-size` option of the session, the `size` key of `~/.config/tps/config`, then the built-in `90%x90%`.

The popup is full screen only when you ask: `--size full`, `--size 100%x100%`, or `@tum-size` set to one of them.

## Window

`tps popup` shows the window in `--window`, then the window in `@tum-window`, then the current window of the session. It checks that the window exists before it opens the popup.

## What it writes

| Option        | Value                                                         |
| :---          | :---                                                          |
| `@tum-size`   | `90%x90%` when the session had none. An existing value stays. |
| `@tum-window` | The window that the popup shows.                              |
| `@tum-popped` | Epoch seconds of this popup.                                  |
| `@tum-last`   | The size of this popup, for `tps close --save-size`.          |

`--size` does not change `@tum-size`. The size of the call goes to `@tum-last`, and `tps close --save-size` copies it to `@tum-size`.

`tps` writes these options before it opens the popup, so a failed popup still records the window and the time.

## A client is needed

The popup is a tmux client feature, so `tps popup` must run inside tmux. From a plain shell it prints `tps: popup: not inside tmux; a popup needs a client` and exits 1.

If tmux refuses the popup, `tps` prints `tps: popup: the popup did not open` and exits 1.

## Example

```sh
tps popup work --window logs --size 120x40
```

```sh
tps --log /tmp/tps.log popup work    # log line: popup: session=work window=1 size=120x40
```

## Inside the popup

The popup runs `tps _popup-shell <session> <window>`. That internal command records the tty of the popup client in `@tum-popup` and its own process number in `@tum-popup-pid`, attaches to the session window, and removes both options when the attach ends. `tps list` uses `@tum-popup` to say whether a popup shows the session now, and `tps close` uses both options to find the popup from inside.

You never type the internal command. It is not in the help text.

## Errors

| Case                       | Message                                                            | Exit code |
| :---                       | :---                                                               | :---      |
| No other session           | `tps: popup: no other session; name one`                           | 1         |
| No client tty              | `tps: popup: no client here; name a session`                       | 1         |
| Already in a popup         | `tps: popup: a popup is open here, on NAME; run 'tps close' first` | 1         |
| No such session            | `tps: popup: no such session: NAME`                                | 1         |
| No such window             | `tps: popup: no such window: NAME:W`                               | 1         |
| Outside tmux               | `tps: popup: not inside tmux; a popup needs a client`              | 1         |
| The popup did not open     | `tps: popup: the popup did not open`                               | 1         |
| Bad size                   | `tps: popup: bad size: S`                                          | 2         |
| Unknown option             | `tps: popup: unknown option: --x`                                  | 2         |
| Two sessions named         | `tps: popup: one session only`                                     | 2         |
| `--size` without a value   | `tps: popup: --size needs a value`                                 | 2         |
| `--window` without a value | `tps: popup: --window needs a value`                               | 2         |
| `--window` without session | `tps: popup: --window needs a session`                             | 2         |
