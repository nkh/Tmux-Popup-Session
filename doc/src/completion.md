# Completion

Bash completion for every command, option, and **`-t` / `--target`** value.

```sh
source completion/tps.bash
```

After `make install`, new shells load it from the bash completion directory.

## Behaviour

| You type | Completes |
|----------|-----------|
| `tps <TAB>` | Commands and global options |
| `tps popup -<TAB>` | Options for `popup` (including `-t`) |
| `tps popup -t <TAB>` | Session names |
| `tps popup -t work:<TAB>` | Windows (`work:0`, `work:logs`, …) |
| `tps popup -t work:1.<TAB>` | Panes (`work:1.0`, …) |
| `tps wait -t <TAB>` | Same target progression |
| `tps run --layout <TAB>` | Layout names |
| `tps run -- <TAB>` | (stops; commands are free text) |

Targets are completed **only** after `-t` or `--target`. There are no positional targets, so session names are never offered as bare words after the command.

## Implementation notes

- Sessions come from `tps list` (TSV, first column).
- Windows and panes come from tmux (`TPS_SOCKET` / `TPS_TMUX_BIN` are honoured).
- Window completion includes both index and name (`session:1` and `session:logs`).
