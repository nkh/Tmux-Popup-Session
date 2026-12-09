# State and options

`tps` keeps its data in tmux user options. It has no state file, no lock and no checksum. When a session dies, tmux drops its options with it, so there is nothing to clean up.

## The options

All options are session options. Read them with `tps list -l`, or with `tmux show-options -t NAME`. Write them with `tmux set-option -t NAME`. `tps list -l` prints the ones with the `@tum-` prefix, as `name=value` lines under the session.

| Option           | Written by                           | Meaning                                              |
| :---             | :---                                 | :---                                                 |
| `@tum-size`      | `tps popup`, `tps close --save-size` | Default popup size, `WxH` or `N%xN%`.                |
| `@tum-window`    | `tps popup`                          | Window to show when the popup opens.                 |
| `@tum-popped`    | `tps popup`                          | Epoch seconds of the last popup.                     |
| `@tum-last`      | `tps popup`, `tps run --size`        | Size of the last popup, for `--save-size`.           |
| `@tum-popup`     | the popup itself                     | TTY of the client that shows the popup now.          |
| `@tum-popup-pid` | the popup itself                     | Process number of the popup, the proof that it runs. |
| `@tum-keep`      | `tps run`                            | `on` or `off`: keep the session after a failure.     |
| `@tum-cmd`       | `tps run`                            | The command list of the run.                         |
| `@tum-rc`        | the run scripts                      | Exit code of the first failing command.              |
| `@tum-log`       | you                                  | Log file for the commands of this session.           |

`@tum-popup`, `@tum-popup-pid` and `@tum-rc` are short-lived: the first two go away when the popup closes, and the last when `tps run` reads it after the popup closes.

`tps close` trusts `@tum-popup-pid` only while that process runs and its command line holds `_popup-shell`. A leftover option from a crash, or from an old version, is not a popup, so `tps close --kill` never kills the session you are in because of it.

## Read them

```sh
tps list -l
```

```
work                     yes      1h02m    no    -
  @tum-popped=1765000000
  @tum-size=80%x60%
  @tum-window=1
```

A session with no `@tum-*` option shows no line under it. That is correct: a session that `tps` never touched is a normal tmux session.

## Set a size by hand

```sh
tmux set-option -t work @tum-size 80%x50%
tps popup work
```

The popup uses 80% of the width and 50% of the height. The next `tps popup work` uses the same size, because the option holds it.

## Clear the options

```sh
tmux set-option -tu work @tum-size
```

A session with no `@tum-*` option is a normal session. The first `tps popup` sets `@tum-size` and `@tum-window` again.

## Why options, not a file

A state file repeats what tmux already keeps, and it brings work: locking for two writers, checksums for a half-written file, and a cleanup step for sessions that ended. tmux already holds the same data, with the session life, so `tps` uses that.

Logs are the one file. They are data, so they go to `~/.local/state/tps/` when you ask for them. See [Logging](logging.md).

## The config file

`~/.config/tps/config` is optional. It holds `key=value` lines, and `#` starts a comment. `tps` reads four keys:

| Key       | Effect                                                              |
| :---      | :---                                                                |
| `size`    | Default popup size, after `--size` and `@tum-size`.                 |
| `log`     | Log file, when `--log` is absent and the session has no `@tum-log`. |
| `log_max` | Ceiling of the log file in bytes, when `--max-size` is absent.      |
| `poll`    | Seconds between two checks of `tps wait`, when `--poll` is absent.  |

```sh
# ~/.config/tps/config
size = 80%x60%
log = /home/me/.local/state/tps/tps.log
log_max = 1000000
poll = 0.2
```

Set `TPS_CONFIG_DIR` to read another directory, which is handy for a test or a demo:

```sh
TPS_CONFIG_DIR=/tmp/tps-demo tps popup work
```

## The bindings file

`~/.config/tps/bindings` is a tmux file, not a `tps` file. It holds `bind-key` lines, and your tmux configuration loads it with `source-file`. `tps` never reads it. See [Bindings](bindings.md).
