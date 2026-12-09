# tps help

Built-in help. Every command has a page, and every command answers `--help`.

```sh
tps help              # the list of commands
tps help popup        # the page of one command
tps popup --help      # the same page
tps --help            # the same list as "tps help"
tps --version         # the version of the script
```

## The command list

```
tps - show a tmux session in a popup

Usage: tps <command> [arguments]

Commands:
  popup [session] [--window W] [--size S]  Show a session in a popup.
  run [options] -- <cmd>...                Run commands in a popup, in order.
  ...
```

## A case that catches people

`tps --version` works, and so does `tps version`. A command that `tps` does not know exits 2:

```
tps: no such command: popupp
try: tps help
```

The exit code is 2, not 1, because the caller named a command that does not exist. A script can tell a typo from a real failure.

## Short options

`-h` prints the help of a command, as `--help` does. `-V` prints the version. `tps` has no other short option.
