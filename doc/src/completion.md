# Completion

`tps` comes with completion for bash. Each command completes its own options and its own kind of argument, so a window target is offered where a window goes, and not everywhere.

## Load it

```sh
source completion/tps.bash
```

Put that line in `~/.bashrc` to load it in every shell. `make install` also copies the file to the bash completion directory, `$PREFIX/share/bash-completion/completions/tps`, where bash reads it by itself. Set `BASHCOMPDIR` to install it in another place.

## What each command completes

| Word                      | What you get                                                                                       |
| :---                      | :---                                                                                               |
| First word                | The commands, `--version`, `--help`, `--log` and `--max-size`.                                     |
| `tps popup <TAB>`         | A session name.                                                                                    |
| `tps status <TAB>`        | A session name.                                                                                    |
| `tps close <TAB>`         | A session, a `session:window` target and a `session:window.pane` target.                           |
| `tps flip <TAB>`          | Its options only: the command takes no argument.                                                   |
| `tps wait <TAB>`          | A session, a window target and a pane target.                                                      |
| `tps run --session <TAB>` | A session name.                                                                                    |
| `tps run --window <TAB>`  | A window target. Limited to the session of `--session` when you gave one.                          |
| `tps run --layout <TAB>`  | The five layouts: `even-horizontal`, `even-vertical`, `main-horizontal`, `main-vertical`, `tiled`. |
| `tps --log <TAB>`         | A file name.                                                                                       |
| `tps popup --size <TAB>`  | Nothing: the size is a free value.                                                                 |
| `tps run -- <TAB>`        | Nothing: the words belong to the command in the popup.                                             |

`tps wait` takes a session, a window or a pane, so it offers all three forms, as `tps close` does. A pane target looks like `work:logs.1`.

Bare `tps` and `tps --help` print the usage and complete the command names. A command completes its own options after `tps <command> --`, and `tps <command> --help` prints its help.

## One argument for each command

Every command takes one argument, except `run`, which takes its commands after `--`. After the first argument the completion offers options and no new session:

```sh
tps popup work <TAB>      # the options of popup, no second session
```

## The options of each command

| Command  | Options                                                                                            |
| :---     | :---                                                                                               |
| `popup`  | `--window`, `--size`, `--log`, `--max-size`, `--help`                                              |
| `run`    | `--session`, `--window`, `--split`, `--layout`, `--size`, `--no-keep`, `--name`, `--log`, `--help` |
| `close`  | `--save-size`, `--kill`, `--log`, `--max-size`, `--help`                                           |
| `list`   | `-l`, `--long`, `--log`, `--max-size`, `--help`                                                    |
| `status` | `--log`, `--max-size`, `--help`                                                                    |
| `wait`   | `--timeout`, `--grace`, `--poll`, `--log`, `--max-size`, `--help`                                  |

The lists differ on purpose, and the tests check that they do: `close` has `--kill` and no `--window`, and `popup` has `--window` and no `--kill`.

`--log` and `--max-size` work before or after the command name, so the completion offers them both times.

## Where the words come from

The session names come from `tps list`, so the completion also works with a socket from `TPS_SOCKET`. The window and pane targets come from `tmux list-windows` and `tmux list-panes`, on the same server, through `TPS_SOCKET` and `TPS_TMUX_BIN`.

## zsh and fish

The file is bash completion. zsh reads it too when its bash completion support is on. fish does not read it.

The full text of every command is in the man page: `man tps`.
