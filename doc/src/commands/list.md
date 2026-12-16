# tps list

Sessions as a table (aligned on a terminal; raw TSV when piped).

```sh
tps list
tps list -l
tps list | awk -F'\t' '$4 == "yes"'
```

## Columns

| Column | Meaning |
|--------|---------|
| `session` | Name |
| `attached` | `yes` if a client is attached |
| `age` | Time since the session was created |
| `popup` | `yes` if a popup shows this session now |
| `last` | Time of the last `tps popup`, or `-` |

With **`-l` / `--long`**, each `@tum-*` option is an extra row:

```
session  @tum-size  90%x90%
```
