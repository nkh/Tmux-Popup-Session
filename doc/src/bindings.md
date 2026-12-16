# Bindings

Load the shipped file or copy the lines into `~/.tmux.conf`.

```sh
mkdir -p ~/.config/tps
cp tps-bindings.conf ~/.config/tps/bindings
echo 'source-file ~/.config/tps/bindings' >> ~/.tmux.conf
```

## Default keys

| Key | Command | Effect |
|-----|---------|--------|
| `prefix + t` | `tps popup` | Other session in a popup (menu if several) |
| `prefix + F` | `tps flip` | Show or hide the newest `tps run` session |
| `prefix + Escape` | `tps close` | Close popup, keep session |
| `prefix + X` | `tps close --kill` | Close popup and kill its session |

Use **`run-shell`**, not `display-popup`. tmux allows one popup per client; `tps` opens the popup itself with `-EE` (Escape closes it).

## escape-time

Default `escape-time` is 500 ms. Inside a popup two clients decode ESC, so close felt slow. The bindings file sets:

```tmux
set-option -s escape-time 10
```

## Custom examples

```tmux
bind-key b run-shell "tps popup -t build --size 80%x50%"
bind-key s run-shell "tps status"
bind-key e run-shell "tps exec -t work -- 'make test'"
bind-key W run-shell "tps wait -t build:logs.0"
```

Note the **`-t`** form for targets. Positional targets are not accepted.
