# tps state

Print the `@tum-*` options of a session.

```sh
tps state work
```

```
@tum-last=90%x90%
@tum-popped=1765543121
@tum-size=90%x90%
@tum-window=1
```

The lines are sorted and hold `name=value`, one option per line. This is the format of the `config` and `bindings` files, so the output is easy to compare and easy to script.

## A session with no options

A session that `tps popup` never touched has no `@tum-*` option. `tps state` prints nothing and exits 0. That is not an error: a session with no options is a normal tmux session, and `tps` sets the defaults on the first `tps popup`.

## In a script

```sh
size=$(tps state work | sed -n 's/^@tum-size=//p')
echo "the next popup of work opens at $size"
```

## The same data from tmux

```sh
tmux show-options -t work | grep '^@tum-'
```

`tps state` is a thin layer over that call, with a stable order and no tmux noise.

## Errors

| Case                       | Message                      | Exit code |
| :---                       | :---                         | :---      |
| No session and no argument | `tps: state: name a session` | 2         |

With no argument, `tps state` uses the session that tmux picks. When tmux finds none, it asks for a name and exits 2.
| No such session    | `tps: state: no such session: NAME` | 1   |
| ---                | ---                                 | --- |
| Two sessions named | `tps: state: one session only`      | 2   |

See [State and options](../state-options.md) for the meaning of each option.
