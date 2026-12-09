# tps flip

```sh
tps flip
```

`tps flip` is the key for one popup that comes and goes. It looks at two things in this order:

1. A popup is open here: `tps flip` closes it.
2. No popup is open: `tps flip` shows the newest session that `tps run` started.

So one key shows a run session and hides it again.

With no popup and no run session, `tps flip` closes the popup that this client opened, or prints an error and exits 1.

## How it finds the run session

A session that `tps run` started holds `@tum-cmd`, the list of commands of that session. `tps` reads the sessions with one `list-sessions` call and takes the newest one that has `@tum-cmd`.

A session that `tps run --session` added work to holds no such option, because `tps` does not change a session that it did not start. So `tps flip` never picks it.

## A limitation

tmux allows one popup for each client. When a popup is open on another session, `tps flip` closes that popup. Press the key again to get the run session. It cannot open a second popup next to the first one.

## The binding

`tps-bindings.conf` binds it to `prefix + F`:

```tmux
bind-key F run-shell "tps flip"
```

`tps flip` needs a tmux client, like the other commands that show a popup. From a plain shell it exits 1.
