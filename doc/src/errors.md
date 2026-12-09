# Errors and exit codes

`tps` follows one rule: a message goes to stderr, data goes to stdout, and nothing waits for a key.

## Exit codes

| Code | Meaning                                       | Example                                         |
| :--- | :---                                          | :---                                            |
| 0    | Success.                                      | `tps popup work` opened the popup.              |
| 1    | The command could not do its job.             | The session does not exist.                     |
| 2    | The caller used the command in the wrong way. | A typo in an option, or a missing argument.     |
| 3    | A dependency is missing.                      | Reserved. No command of this version needs one. |
| 124  | `tps wait` reached its timeout.               | The target was killed.                          |

A script can tell a typo from a real failure: 2 means the call is wrong, 1 means the call was right and the state of tmux refused it. `tps wait` adds 124, and it also returns the exit code of the command in the window or the pane.

## Commands that need a client

A popup needs a tmux client, and `tps popup` opens the menu in the same popup path. So `popup` and `run` check for a client, and exit 1 from a plain shell:

```
tps: popup: not inside tmux; a popup needs a client
tps: run: not inside tmux; a popup needs a client
```

`close` also needs a client for the close itself, and exits 1 without one. `close --kill` works from anywhere, because the kill needs no client.

The commands that only read tmux, `list`, `status` and `wait`, work from any shell that can reach a tmux server.

## Messages

Every message starts with `tps: `:

```
tps: popup: no such session: work
tps: popup: bad size: 120
tps: run: give at least one command after --
tps: wait: no such pane: work:logs.9
tps: no such command: popupp
```

The text after the prefix names the command, then the problem. A message holds the name of the session or the window that failed, so a log line tells you what happened without the command line.

## Where the messages go

| Stream       | Holds                                                           |
| :---         | :---                                                            |
| stdout       | The data of `tps list`, `tps status` and `tps --version`.       |
| stderr       | The `tps: ` messages.                                           |
| the log file | A copy of each message and each action, when a log file is set. |

So `tps list >file` writes the table and leaves the messages on your screen.

## Nothing waits

`tps` never asks a question. There is no confirmation before `tps close --kill`, no retry after a failure, and no `--force` to skip a prompt.

```sh
tps close --kill work     # the session is gone, no question asked
```

## A binding has no screen

A `run-shell` binding has no terminal for stderr. A message from a binding goes to the log, when the binding sets one, and nowhere else. The exit code still goes back to tmux.

## What is not checked

- The name of a session is not checked for spaces. tmux accepts them, and so does `tps`.
- A window name is not checked for `:` or `.`, because tmux reads both as separators. Use an index when a name holds one.
- `tps` does not check the version of tmux. A tmux older than 3.4 gives its own error for `display-popup`.
