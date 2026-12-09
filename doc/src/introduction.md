# Introduction

`tps` shows a tmux session in a popup. The session keeps running while the popup is closed, so you can hide a long job and come back to it later.

One popup shows one session, and any session works. `tps` keeps no list of sessions: it asks tmux for every fact, every time. If a session is gone, it is gone from `tps` too.

The settings of a session live in the session itself, as tmux user options with the prefix `@tum-`. A killed session leaves nothing behind, so there is no file to clean up and no state to repair.

A popup is full screen only when you ask for it. The default is a normal popup, `90%x90%` of the terminal.

## What `tps` does

| Command      | Job                                                                 |
| :---         | :---                                                                |
| `tps popup`  | Show a session in a popup, or pick one from a menu.                 |
| `tps run`    | Run a list of commands in a popup, or in a session that exists.     |
| `tps close`  | Close the popup, a window or a pane, and kill a session on request. |
| `tps flip`   | Show the newest run session in a popup, or close the open popup.    |
| `tps list`   | List the sessions, and with `-l` their `@tum-*` options.            |
| `tps status` | Show the windows, the panes and their commands.                     |
| `tps wait`   | Wait for a session, a window or a pane, and return its exit code.   |

Bare `tps`, `tps --help` and `tps <command> --help` print the help. There is no `tps help` command.

## What `tps` does not do

`tps` does not send keys, split a pane or capture a pane. Those jobs are one tmux command each, and they live in `tmk`, the command line of the tmuxkit library. `tps` makes one session, the session of a run, and nothing else.

`tps` does not ask questions. There is no prompt, no confirmation and no retry. A command either does its job or exits with an error.

## Where to start

- [Install](install.md) puts the script on your PATH.
- [Quick start](quick-start.md) shows the first popup.
- [Commands](commands/popup.md) has one page for each command.
- [Examples](examples.md) has 30 scripts that run on their own.

The specification of the tool is in `roadmap.md` at the root of the repository. The proof of concept is in `demo_poc/`.
