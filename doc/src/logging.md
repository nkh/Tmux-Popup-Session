# Logging

`tps` writes no log until you ask for one. There is no default file and no silent writing.

## Ask for a log

Put `--log` before or after the command name:

```sh
tps --log /tmp/tps.log popup work
tps list --log /tmp/tps.log
```

Each action writes one line:

```
2026-12-12T13:09:01 tps[48213]: popup: session=work window=1 size=120x40
2026-12-12T13:09:44 tps[48215]: list: 3 sessions
```

The line holds the time, the process, and the action with its values. An error goes to the log as well, with the prefix `error:`.

`tps` makes the directory of the log file when it is missing, so a first `--log ~/.local/state/tps/tps.log` works on a fresh machine.

## A default file

Two places give a log file without a flag:

- the `log` key of `~/.config/tps/config`, for every command;
- the `@tum-log` option of a session, for the commands that name that session.

```sh
tmux set-option -t work @tum-log /tmp/work.log
tps status work                    # writes to /tmp/work.log
```

The order is `--log`, then the config file, then `@tum-log`. `tps list` names no session, so it uses the first two only.

## Stop the file from growing

`--max-size N` sets a ceiling in bytes:

```sh
tps --log /tmp/tps.log --max-size 4096 list
```

When the file holds N bytes or more, `tps` stops writing to it. It never rotates the file, and it never deletes one. A file at its ceiling stays at its ceiling, and a new log file is your job:

```sh
mv /tmp/tps.log /tmp/tps.log.1
```

The `log_max` key of the config file sets the same ceiling for every command.

## Logs are data

Logs go to `~/.local/state/tps/`, not `~/.config/tps/`. Configuration describes how the tool behaves; a log describes what it did. The XDG directories keep the two apart.

## The log of a binding

A `run-shell` binding has no stderr. Give the binding a log and the message survives:

```tmux
bind-key t run-shell "tps --log ~/.local/state/tps/bindings.log popup"
```

```sh
tail -5 ~/.local/state/tps/bindings.log
```

## What is in the log

| Command  | Lines                                                                                               |
| :---     | :---                                                                                                |
| `popup`  | `popup: session=NAME window=W size=S`, or `popup: menu of N sessions`                               |
| `run`    | `run: session=NAME window=W layout=L` and `run: session=NAME rc=CODE`                               |
| `close`  | `close: saved size S for NAME`, `close: closed the popup`, `close: killed NAME`                     |
| `list`   | `list: N sessions`                                                                                  |
| `status` | `status: session=NAME`                                                                              |
| `wait`   | `wait: TARGET (KIND ID) timeout=N grace=N poll=S`, then `wait: TARGET exited C` or the timeout line |
| any      | `error: MESSAGE` for a failure                                                                      |
