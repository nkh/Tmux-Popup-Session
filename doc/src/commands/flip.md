# tps flip

Toggle the newest session started by **`tps run`**. No target argument.

```sh
tps flip
```

| State | Result |
|-------|--------|
| Popup open | Close it |
| Popup closed, a run session exists | Open that session in a popup |
| Neither | Error |

Typical binding: `prefix + F`.
