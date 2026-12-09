# Design

`tps` is small on purpose. Three rules keep it small.

## 1. No registry

Any tmux session is a workspace, and `tps` keeps no list of them. `tps list` asks tmux for the sessions, and `tps popup` asks tmux for the session it names. There is nothing to register, nothing to adopt, and nothing to clean up after a crash.

The proof is easy: kill a session with `tmux kill-session`, and it is gone from `tps` in the same moment. No file remembers it.

## 2. The settings live in the session

The options `@tum-*` hold the size, the window, the time of the last popup and the code of a failed run. tmux drops a session option when the session goes, so the life of the data is the life of the session.

A state file would bring work with it: two writers need a lock, a half-written file needs a check, and a dead session leaves a file to find and remove. tmux already does all of that for its own options.

## 3. One tmux command is not a `tps` command

A command that runs one tmux command is not a `tps` command. `new`, `kill`, `send`, `capture` and their neighbours belong to `tmk`, the shared command line of the tmuxkit library. `tps` holds the popup jobs: show, run, close, wait. A menu is not a job of its own: `tps popup` opens it when several sessions exist.

This keeps the two tools apart. A user who needs `tmux send-keys` with a shorter name installs `tmk`; a user who needs a popup installs `tps`.

## One script

`tps` is one bash file with no library and no include. A reader can open it and see every tmux call it makes; the calls all go through `tps_tmux`.

A Perl script will do the same job later, with the same command line, the same options and the same exit codes. The two implementations share the option names and the help text, so a user can change from one to the other and see no difference.

## The parts

| Part           | Job                                                                   |
| :---           | :---                                                                  |
| `tps_tmux`     | The one place that calls tmux, with `TPS_SOCKET` and `TPS_TMUX_BIN`.  |
| option helpers | Read, write and remove the `@tum-*` options.                          |
| `cmd_*`        | One function for each command: popup, run, close, list, status, wait. |
| help text      | One function for each command, printed by `--help`.                   |
| `main`         | Reads the global options, then starts one command.                    |

## Facts, not events

tmux has no event that a shell can wait on, so `tps wait` polls five times a second by default. `--poll` and the `poll` key of the config file change that interval. The loop reads the state of the target, and it stops at the first answer. Five queries a second cost almost nothing, and the code stays short enough to read in one screen.

The same choice sets the shape of `tps run`: the script of the run writes its failure code to `@tum-rc`, and `tps` reads that option after the popup closes. No daemon, no pipe, no wait for a child process.

A split run writes one small script for each pane, splits the window, and sets `remain-on-exit on`. tmux holds the output and the code of each pane, and `tps` reads the code from `@tum-rc`.

## Errors are cheap

Every command checks the session before it acts, and then lets tmux report the rest. A failure prints one line and exits with a code that says what went wrong. Nothing retries, because a retry hides the second failure.

## What a daemon would add

Nothing that a user needs today. A daemon would hold the list of open popups and watch for a popup that closes. `tps` finds the same facts in the options and in the client list of tmux, so the daemon stays out of the plan.
