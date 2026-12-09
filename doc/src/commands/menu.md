# tps menu

Pick a session from a menu and show it in a popup.

```sh
tps menu
```

The menu lists the other sessions of the tmux server. Select one and `tps` runs `tps popup` for it. A cancel closes the menu and leaves everything as it was.

The session that your client shows stays out of the menu: a popup on it would only show the screen you are on, with a second client attached to it.

`tps menu` builds the menu with `tmux display-menu`, so it needs a client. Run it from a shell inside tmux or from a key binding, not from a script outside tmux.

## The menu

```
┌ tps: sessions ─────────┐
│ work                   │
│ notes                  │
│ build                  │
└────────────────────────┘
```

Each line is a session name. The menu title is `tps: sessions`. A pick runs the full path of the `tps` script with `popup` and the session name, so the popup opens from your client.

A menu item is a tmux command, and a plain path is not one. So each item is a `run-shell` command that runs the shell script. This works for a path with a space and for a session name with a space or a quote.

## Errors

| Case                  | Message                                             | Exit code |
| :---                  | :---                                                | :---      |
| No other session      | `tps: menu: no other session`                       | 1         |
| No tmux server        | `tps: menu: no other session`                       | 1         |
| Outside tmux          | `tps: menu: not inside tmux; a menu needs a client` | 1         |
| The menu did not open | `tps: menu: the menu did not open`                  | 1         |
| Extra argument        | `tps: menu: unknown argument: X`                    | 2         |

## A key for it

```tmux
bind-key T run-shell "tps menu"
```

`prefix + T` opens the menu, and a pick opens the popup. See [Bindings](../bindings.md) for the other keys.
