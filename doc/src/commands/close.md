# tps close

Close the popup, or a window / pane.

```sh
tps close
tps close -t work:logs
tps close -t work:logs.1
tps close --save-size
tps close --kill -t work
tps close --force -t work
```

## Options

| Option | Meaning |
|--------|---------|
| `-t TARGET` | Session, window, or pane to close |
| `--save-size` | Write last popup size to `@tum-size` |
| `--kill` | Kill the session as well |
| `--force` | Allow closing the content shown in the popup, or the session you are in |

Without `--force`, tps refuses to close the target currently displayed in the popup (that would leave the popup empty) and refuses to close the session you are working in.

Without `-t`, closes the popup for this client.
