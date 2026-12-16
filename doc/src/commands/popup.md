# tps popup

Show a target in a popup.

```sh
tps popup -t work
tps popup -t work:build
tps popup -t work:build.1
tps popup --size full -t logs
tps popup                    # only other session, or a menu
```

## Behaviour

| Situation | Result |
|-----------|--------|
| Already showing this target | Do nothing |
| Popup open on something else | Switch inside the existing popup |
| No popup | Open one (`display-popup -EE`: Escape closes) |

- **Window** in the target → select that window.
- **Pane** in the target → select and **zoom** so only that pane is visible.
- Target must already exist.

Without `-t`, tps shows the only *other* session, or opens a menu when there are several. It never puts the session of the current client into the popup by default.

## Options

| Option | Meaning |
|--------|---------|
| `-t`, `--target TARGET` | `session`, `session:window`, or `session:window.pane` |
| `--size S` | `WxH` or `N%xN%`; `full` = whole screen |

Size precedence: `--size` → `@tum-size` → config → `90%x90%`.

Writes `@tum-window`, `@tum-popped`, `@tum-last`. Persist size with `tps close --save-size`.
