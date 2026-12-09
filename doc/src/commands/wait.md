# tps wait

Wait until a target closes, then exit with its code.

```sh
tps wait work:build
tps wait work:build --timeout 300 --grace 10
tps wait work:build.1
tps wait work
```

## The target

The form of the target chooses what `tps` waits for:

| Target                | Waits until         | Exit code                             |
| :---                  | :---                | :---                                  |
| `session`             | The session is gone | 0                                     |
| `session:window`      | The window closes   | The code of the command in the window |
| `session:window.pane` | The pane closes     | The code of the command in the pane   |

The window part is an index or a name, as in every tmux command. The pane part is an index or a pane id such as `%3`.

`work` is a session target. A session ends when its last window or its last pane is gone, or when you kill it.

## Options

| Option        | Meaning                                   | Default |
| :---          | :---                                      | :---    |
| `--timeout N` | Stop the wait after N seconds.            | 60      |
| `--grace N`   | Seconds between the timeout and the kill. | 5       |
| `--poll S`    | Seconds between two checks.               | 0.2     |

`--poll` takes a number, and a fraction is fine: `--poll 1` checks once a second, and `--poll 0.05` checks twenty times a second.

The `poll` key of `~/.config/tps/config` sets the same value for every call. A short poll finds the end of a short command at once; a long poll costs less on a slow machine:

```sh
tps wait work:build --poll 1
```

## The exit code

`tps wait` exits with the code of the command that ran in the window or the pane:

```sh
tps wait work:build
echo "build exited with $?"
```

To read that code, the pane must stay after its command ends. `tps wait` sets `remain-on-exit on` on the window, reads `#{pane_dead_status}`, then closes the pane or the window. The target disappears at the end, as the caller expects.

Set this option before the command ends. A window or a pane that is already gone gives `tps: wait: no such window: TARGET` or `tps: wait: no such pane: TARGET`, and exit 1, because there is no code left to read.

A session target needs no code. It exits 0 as soon as tmux no longer has the session.

## A timeout

A long build can hang, and the caller should not hang with it. On a timeout, `tps`:

1. Prints `tps: wait: timeout after 60s; killing work:build in 5s`.
2. Sleeps for the grace period, so you can look at the target or stop it.
3. Kills the target: `kill-session`, `kill-window` or `kill-pane`.
4. Exits with 124, the usual code for a timeout.

```sh
tps wait work:build --timeout 5 --grace 1 || case $? in
  124) echo "the build took too long" ;;
  *)   echo "the build failed" ;;
esac
```

## Why the poll

tmux has no command that waits for a target to close, and no event that a shell can wait on. `tmux wait-for` waits for a channel, but the command itself must signal that channel, so it does not fit a window that someone else started.

So `tps` asks tmux for the state of the target, and it stops at the first answer. The loop is small, and the poll interval is yours: `--poll` on the command line, or `poll` in the config file.

The proof of concept in `demo_poc/` uses the same loop.

## Errors

| Case                     | Message                                                                | Exit code |
| :---                     | :---                                                                   | :---      |
| No target                | `tps: wait: name a session, a window (session:window) or a pane (...)` | 2         |
| Bad `--timeout`          | `tps: wait: --timeout takes a number of seconds`                       | 2         |
| Bad `--grace`            | `tps: wait: --grace takes a number of seconds`                         | 2         |
| Bad `--poll`             | `tps: wait: --poll takes a number of seconds`                          | 2         |
| `--poll` without a value | `tps: wait: --poll needs a value`                                      | 2         |
| Two targets named        | `tps: wait: one target only`                                           | 2         |
| No such session          | `tps: wait: no such session: NAME`                                     | 1         |
| No such window           | `tps: wait: no such window: TARGET`                                    | 1         |
| No such pane             | `tps: wait: no such pane: TARGET`                                      | 1         |
| Timeout                  | `tps: wait: timeout after Ns; killing TARGET in Ns`                    | 124       |
