#!/usr/bin/env bash
# tps - show a tmux session in a popup.
#
# tps keeps no registry: every fact comes from tmux, and every setting lives in
# the @tum-* user options of the session. See roadmap.md and the mdbook in doc/.

set -u

TPS_VERSION="0.1.0"
TPS_TMUX_BIN="${TPS_TMUX_BIN:-tmux}"
TPS_DEFAULT_SIZE="90%x90%"
TPS_WAIT_POLL="0.2"
TPS_LOG=""
TPS_LOG_MAX=""
TPS_CONF_SIZE=""
TPS_CONF_LOG=""
TPS_CONF_LOG_MAX=""
TPS_CONF_POLL=""

# --------------------------------------------------------------------------
# path of this script, so a popup can run tps again
# --------------------------------------------------------------------------
tps_self() {
  if [ -n "${TPS_SELF:-}" ]; then
    printf '%s\n' "$TPS_SELF"
    return 0
  fi
  local src="${BASH_SOURCE[0]}"
  case $src in
    */*) printf '%s/%s\n' "$(cd "$(dirname "$src")" && pwd)" "${src##*/}" ;;
    *) command -v "$src" 2>/dev/null || printf '%s\n' "$src" ;;
  esac
}

# Quote a value for the shell: one word, single quotes.
tps_shquote() {
  local s=$1
  s=${s//\'/\'\\\'\'}
  printf "'%s'" "$s"
}

# Quote a shell command for a tmux command string inside double quotes.
# A menu item is a tmux command, so the shell command must survive two
# readers: the tmux parser and then the shell. tmux reads ", \ and #{}.
tps_tmux_shquote() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//\$/\\\$}
  s=${s//#/##}
  printf '%s' "$s"
}

# --------------------------------------------------------------------------
# tmux access
# --------------------------------------------------------------------------
# Every tmux call goes through this function. TPS_SOCKET selects another tmux
# server, which the tests use. TPS_TMUX_BIN selects another tmux binary.
tps_tmux() {
  if [ -n "${TPS_SOCKET:-}" ]; then
    "$TPS_TMUX_BIN" -L "$TPS_SOCKET" "$@"
  else
    "$TPS_TMUX_BIN" "$@"
  fi
}

tps_in_tmux() {
  [ -n "${TMUX:-}" ]
}

# --------------------------------------------------------------------------
# messages and log
# --------------------------------------------------------------------------
tps_log() {
  local file="${TPS_LOG:-}" line size max
  [ -n "$file" ] || return 0
  if [ -n "$TPS_LOG_MAX" ] && [ -f "$file" ]; then
    size=$(wc -c <"$file" 2>/dev/null | tr -d ' ')
    if [ -n "$size" ] && [ "$size" -ge "$TPS_LOG_MAX" ]; then
      return 0
    fi
  fi
  line="$(date '+%Y-%m-%dT%H:%M:%S') tps[$$]: $*"
  mkdir -p "$(dirname "$file")" 2>/dev/null || return 0
  printf '%s\n' "$line" >>"$file" 2>/dev/null || true
}

tps_err() {
  printf 'tps: %s\n' "$*" >&2
  tps_log "error: $*"
}

tps_note() {
  printf 'tps: %s\n' "$*"
  tps_log "$*"
}

tps_die() {
  local code=$1
  shift
  tps_err "$@"
  exit "$code"
}

tps_usage_die() {
  tps_die 2 "$@"
}

# --------------------------------------------------------------------------
# session options
# --------------------------------------------------------------------------
tps_session_exists() {
  tps_tmux has-session -t "=$1" 2>/dev/null
}

tps_opt_get() {
  tps_tmux show-options -qv -t "$1" "$2" 2>/dev/null
}

tps_opt_set() {
  tps_tmux set-option -q -t "$1" "$2" "$3" 2>/dev/null
}

tps_opt_unset() {
  tps_tmux set-option -qu -t "$1" "$2" 2>/dev/null
}

tps_current_session() {
  tps_tmux display-message -p '#{session_name}' 2>/dev/null
}

tps_current_window() {
  tps_tmux display-message -p '#{window_index}' 2>/dev/null
}

# The tty of the client that runs tps, or nothing.
tps_client_tty() {
  tps_tmux display-message -p '#{client_tty}' 2>/dev/null
}

# The session that client tty $1 shows, or nothing. The tty names the
# client, so two clients on one session never confuse this.
tps_session_of_client() {
  local tty=$1
  [ -n "$tty" ] || return 0
  tps_tmux list-clients -F '#{client_tty} #{client_session}' 2>/dev/null |
    awk -v t="$tty" '$1 == t { print $2; exit }'
}

# The session of the pane that runs tps, or nothing. TMUX_PANE names the
# pane, so this is exact: two clients on one session never confuse it.
tps_here_session() {
  local pane=${TMUX_PANE:-} tty
  if [ -n "$pane" ]; then
    tps_tmux display-message -p -t "$pane" '#{session_name}' 2>/dev/null
    return 0
  fi
  # No pane, for example in a run-shell job: use the client tty.
  tty=$(tps_client_tty)
  tps_session_of_client "$tty"
}

# True while $1 is a live "tps _popup-shell" process. A dead pid, or a pid
# that belongs to another program, is not a popup. This is the proof that
# tps is inside a popup, so a stale option or a slow tmux cannot fake it.
tps_popup_pid_alive() {
  local pid=$1 args
  case $pid in
    ''|*[!0-9]*) return 1 ;;
  esac
  args=$(ps -p "$pid" -o args= 2>/dev/null) || return 1
  case $args in
    *_popup-shell*) return 0 ;;
  esac
  return 1
}

# Print the session of the popup that runs here, or nothing.
tps_popup_here() {
  local sess pid
  sess=$(tps_here_session)
  [ -n "$sess" ] || return 0
  pid=$(tps_opt_get "$sess" '@tum-popup-pid')
  tps_popup_pid_alive "$pid" || return 0
  printf '%s\n' "$sess"
}

# The session names other than $1, one per line.
tps_other_sessions() {
  local skip=$1 name
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    [ "$name" = "$skip" ] && continue
    printf '%s\n' "$name"
  done < <(tps_tmux list-sessions -F '#{session_name}' 2>/dev/null)
}

tps_now() {
  date +%s
}

# --------------------------------------------------------------------------
# small helpers
# --------------------------------------------------------------------------
tps_valid_size() {
  case $1 in
    full) return 0 ;;
    *x*) : ;;
    *) return 1 ;;
  esac
  local w=${1%x*} h=${1#*x}
  case $w in
    ''|*[!0-9%]*) return 1 ;;
  esac
  case $h in
    ''|*[!0-9%]*) return 1 ;;
  esac
  return 0
}

# A size from the user, with "full" as a shortcut for the whole screen.
tps_normalise_size() {
  case $1 in
    full) printf '100%%x100%%\n' ;;
    *) printf '%s\n' "$1" ;;
  esac
}

tps_window_exists() {
  tps_tmux list-windows -t "$1" -F '#{window_index}' 2>/dev/null |
    grep -qx -- "$2"
}

# 3725 -> 1h2m, 90 -> 1m30s, 90061 -> 1d1h
tps_age() {
  local s=$1
  [ -n "$s" ] || {
    printf '?'
    return 0
  }
  if ! [ "$s" -ge 0 ] 2>/dev/null; then
    printf '?'
    return 0
  fi
  if [ "$s" -lt 60 ]; then
    printf '%ds' "$s"
  elif [ "$s" -lt 3600 ]; then
    printf '%dm%02ds' $((s / 60)) $((s % 60))
  elif [ "$s" -lt 86400 ]; then
    printf '%dh%02dm' $((s / 3600)) $(((s % 3600) / 60))
  else
    printf '%dd%02dh' $((s / 86400)) $(((s % 86400) / 3600))
  fi
}

# Epoch seconds -> local time, or "-" when the value is empty.
tps_stamp() {
  local s=$1
  if [ -z "$s" ] || ! [ "$s" -ge 0 ] 2>/dev/null; then
    printf -- '-'
    return 0
  fi
  date -d "@$s" '+%m-%d %H:%M' 2>/dev/null || printf -- '-'
}

# --------------------------------------------------------------------------
# config file
# --------------------------------------------------------------------------
tps_config_file() {
  printf '%s/config\n' "${TPS_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/tps}"
}

# Read one key from the config file. Keys: size, log, log_max, poll.
tps_config_get() {
  local file key=$1
  file=$(tps_config_file)
  [ -f "$file" ] || return 0
  sed -n "s/^[[:space:]]*$key[[:space:]]*=[[:space:]]*//p" "$file" 2>/dev/null |
    tail -1
}

tps_read_config() {
  TPS_CONF_SIZE=$(tps_config_get size)
  TPS_CONF_LOG=$(tps_config_get log)
  TPS_CONF_LOG_MAX=$(tps_config_get log_max)
  TPS_CONF_POLL=$(tps_config_get poll)
  [ -n "$TPS_LOG_MAX" ] || TPS_LOG_MAX=$TPS_CONF_LOG_MAX
  [ -n "$TPS_CONF_POLL" ] && TPS_WAIT_POLL=$TPS_CONF_POLL
  return 0
}

# The session option @tum-log gives the log file when --log is absent.
tps_session_log() {
  [ -z "$TPS_LOG" ] || return 0
  local file
  file=$(tps_opt_get "$1" '@tum-log')
  [ -n "$file" ] && TPS_LOG=$file
  return 0
}

# --------------------------------------------------------------------------
# help text
# --------------------------------------------------------------------------
tps_usage() {
  cat <<'EOF'
tps - show a tmux session in a popup

Usage: tps [--help] [--version]
       tps <command> [arguments]

Commands:
  popup [session] [--window W] [--size S]  Show a session in a popup.
  run [options] -- <cmd>...                Run commands in a popup.
  close [--save-size] [--kill] [target]    Close the popup, a window or a pane.
  flip                                     Show or hide the newest run session.
  list [-l|--long]                         List the sessions.
  status [session]                         Windows, panes and commands.
  wait <target> [--timeout N] [--grace N]  Wait for a session, window or pane.

Options for every command:
  --log <file>       Write a log line for each action.
  --max-size <n>     Stop writing to the log at n bytes.

Sizes are WxH or N%xN%, for example 120x40 or 80%x60%. "full" means the
whole screen. Environment: TPS_TMK, TPS_SOCKET, TPS_TMUX_BIN, TPS_LOG.

"tps <command> --help" prints the help of one command.

Exit codes: 0 success, 1 error, 2 usage error, 3 missing dependency.
EOF
}

tps_help_popup() {
  cat <<'EOF'
tps popup [session] [--window W] [--size S]

Show a session in a popup. Name the session. Without a name, tps shows the
only other session; when there are more, it opens the menu. tps never puts
the session you are in into the popup by default.

  --window W   Window to show. Default: the last window seen, then the
               current window.
  --size S     Popup size, WxH or N%xN%. Default: @tum-size, then 90%x90%.
               The popup is full screen only when you ask: "full" or
               100%x100%.

tps writes @tum-window, @tum-popped and @tum-last. It does not change
@tum-size: use "tps close --save-size" to keep a new size.

A popup is a client, and tmux allows one popup per client. So tps refuses
to open a popup from inside a popup.
EOF
}

tps_help_run() {
  cat <<'EOF'
tps run [--session S] [--window W] [--split] [--layout L] [--size S]
        [--no-keep] [--name N] -- <cmd>...

Run commands in a popup. The commands go in one of two places.

A new session, when you give no --session. The commands run in one pane,
one after the other. A command runs only when the command before it
exited with 0.

  --split      Give each command its own pane. They run at the same time.
  --layout L   Arrange the panes with a tmux layout: even-horizontal,
               even-vertical, main-horizontal, main-vertical or tiled.
  --no-keep    Kill the session when a command fails.
  --name N     Session name. Default: tps-run-<pid>.

An existing session, when you give --session S.

  no --window  A new window named run in S runs the commands one after the
               other, or in one pane for each command with --split.
  --window W   Each command gets a new pane in window W, and the commands
               run at the same time. --layout arranges the panes.

tps run exits with the code of the failing command, or 0. On a failure the
session stays, with the error on its screen; "tps close" closes it.
tps sets no @tum-* option on a session that it did not start, and exits 0
when the popup closes.
EOF
}

tps_help_close() {
  cat <<'EOF'
tps close [--save-size] [--kill] [target]

Close the popup. The session keeps running. It works from inside the popup
and from the client that opened the popup.

The target names what to close:

  session            The popup, and with --kill the session.
  session:window     The window. tmux accepts an index or a name.
  session:w.pane     The pane. tmux accepts an index or a pane id (%%3).

  --save-size  Write the size of the last popup to @tum-size.
  --kill       Kill the session too. Give a session, or run it in a popup.

A window or a pane closes with or without --kill. A bare session name
needs --kill, so a plain "tps close" never ends the session you work in.
EOF
}

tps_help_flip() {
  cat <<'EOF'
tps flip

Flip the popup. When a popup is open here, tps closes it. When no popup is
open, tps shows the newest session that "tps run" started in a popup.

With no popup and no run session, tps closes the popup that this client
opened, or prints an error and exits 1.

A key binding runs it, so one key shows the work in a popup and hides it
again.
EOF
}

tps_help_list() {
  cat <<'EOF'
tps list [-l|--long]

One line per session: name, attached, age, popup, last popup.

  attached  "yes" when a client shows the session.
  age       Time since tmux created the session.
  popup     "yes" when a popup shows the session now.
  last      Time of the last "tps popup", or "-".

  -l, --long  Add the @tum-* options of the session, as name=value lines
              under the session. A session with no option shows none.
EOF
}

tps_help_status() {
  cat <<'EOF'
tps status <session>

Print the windows and the panes of a session, with the command of each pane.
One "list-panes" call gets all the data.
EOF
}

tps_help_wait() {
  cat <<'EOF'
tps wait <target> [--timeout N] [--grace N] [--poll S]

Wait until a target closes. A target is a session (work), a window
(work:build) or a pane (work:build.1). tmux accepts an index or a name for
the window, and an index or an id for the pane.

  --timeout N  Stop the wait after N seconds. Default: 60.
  --grace N    Seconds between the timeout and the kill. Default: 5.
  --poll S     Seconds between two checks. Default: 0.2.

tps wait exits with the exit code of the command that ran in the window or
the pane. A session exits with 0 when it is gone. On a timeout tps prints a
message, waits the grace period, kills the target and exits with 124.

tps polls, because tmux has no command that waits for a target to close.
"tmux wait-for" waits for a channel, and the command must signal it. A short
--poll checks often; a long one costs less.
EOF
}

# --------------------------------------------------------------------------
# tps popup
# --------------------------------------------------------------------------
cmd_popup() {
  local session="" window="" size="" arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_popup
        return 0
        ;;
      --window)
        [ $# -ge 2 ] || tps_usage_die "popup: --window needs a value"
        window=$2
        shift 2
        ;;
      --size)
        [ $# -ge 2 ] || tps_usage_die "popup: --size needs a value"
        size=$2
        shift 2
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      --)
        shift
        break
        ;;
      -*)
        tps_usage_die "popup: unknown option: $arg"
        ;;
      *)
        [ -z "$session" ] || tps_usage_die "popup: one session only"
        session=$arg
        shift
        ;;
    esac
  done

  # A popup holds a client of its own, and tmux allows one popup per client.
  # So tps refuses to start a popup from inside a popup: that second popup
  # never opens, and the first one hides the shell that asked for it.
  local cur="" owner=""
  if tps_in_tmux; then
    cur=$(tps_here_session)
    owner=$(tps_popup_here)
    [ -z "$owner" ] ||
      tps_die 1 "popup: a popup is open here, on $owner; run 'tps close' first"
  fi

  # No session argument: show another session, never the one the client is
  # attached to. One other session goes straight to the popup, and several
  # open the menu.
  if [ -z "$session" ]; then
    [ -z "$window" ] || tps_usage_die "popup: --window needs a session"
    # No client tty means no way to tell which session the caller sees.
    # A guess could put that very session into the popup, so stop.
    [ -n "$cur" ] ||
      tps_die 1 "popup: no client here; name a session"
    local -a others=()
    local other
    while IFS= read -r other; do
      [ -n "$other" ] && others+=("$other")
    done < <(tps_other_sessions "$cur")
    case ${#others[@]} in
      0) tps_die 1 "popup: no other session; name one" ;;
      1) session=${others[0]} ;;
      *)
        tps_log "popup: ${#others[@]} other sessions; opening the menu"
        tps_pick_session
        return
        ;;
    esac
  fi

  tps_session_log "$session"
  tps_session_exists "$session" ||
    tps_die 1 "popup: no such session: $session"

  local saved_size saved_window
  saved_size=$(tps_opt_get "$session" '@tum-size')
  saved_window=$(tps_opt_get "$session" '@tum-window')

  local use_size=${size:-${saved_size:-${TPS_CONF_SIZE:-$TPS_DEFAULT_SIZE}}}
  use_size=$(tps_normalise_size "$use_size")
  tps_valid_size "$use_size" ||
    tps_usage_die "popup: bad size: ${size:-$saved_size}"

  if [ -z "$window" ]; then
    window=$saved_window
  fi
  if [ -z "$window" ]; then
    window=$(tps_tmux display-message -p -t "$session" '#{window_index}' 2>/dev/null)
  fi
  [ -n "$window" ] || window=0
  tps_window_exists "$session" "$window" ||
    tps_die 1 "popup: no such window: $session:$window"

  tps_opt_set "$session" '@tum-size' "${saved_size:-$TPS_DEFAULT_SIZE}"
  tps_opt_set "$session" '@tum-window' "$window"
  tps_opt_set "$session" '@tum-popped' "$(tps_now)"
  tps_opt_set "$session" '@tum-last' "$use_size"
  tps_log "popup: session=$session window=$window size=$use_size"

  tps_in_tmux ||
    tps_die 1 "popup: not inside tmux; a popup needs a client"
  tps_tmux display-popup -E \
    -T "tps: $session" \
    -w "${use_size%x*}" -h "${use_size#*x}" \
    -d "${HOME:-/}" \
    "$(tps_self) _popup-shell $session $window" ||
    tps_die 1 "popup: the popup did not open"
}

# Inside the popup: record the client, then attach to the session.
cmd_popup_shell() {
  local session=$1 window=${2:-0} tty rc
  tps_session_exists "$session" ||
    tps_die 1 "popup: no such session: $session"
  # The tty of this shell is the tty of the client that attach-session
  # starts, so @tum-popup names the client of the popup. "tps close" uses
  # it to find the popup from inside, where the popup belongs to another
  # client and "display-popup -C" closes nothing.
  tty=$(tty 2>/dev/null) || tty=""
  case $tty in
    /dev/*) : ;;
    *) tty="" ;;
  esac
  if [ -n "$tty" ]; then
    tps_opt_set "$session" '@tum-popup' "$tty"
    tps_opt_set "$session" '@tum-popup-pid' "$$"
  fi
  if [ -n "$window" ]; then
    tps_tmux attach-session -t "$session:$window"
  else
    tps_tmux attach-session -t "$session"
  fi
  rc=$?
  if [ -n "$tty" ] &&
     [ "$(tps_opt_get "$session" '@tum-popup')" = "$tty" ]; then
    tps_opt_unset "$session" '@tum-popup'
    tps_opt_unset "$session" '@tum-popup-pid'
  fi
  return $rc
}

# --------------------------------------------------------------------------
# tps run
# --------------------------------------------------------------------------
# Write a script that runs one command in a pane. The pane stays after the
# command ends, so the output stays readable. $2 is a session that tps run
# started; an empty $2 means an existing session, which tps run must not
# change with options.
tps_pane_script() {
  local file=$1 session=$2 cmd=$3 sock=$4
  {
    printf '#!/usr/bin/env bash\n'
    printf 'set -u\n'
    printf 'SESSION=%q\n' "$session"
    printf 'SOCK=%q\n' "$sock"
    printf 'printf "\\n[tps] %%s\\n" %q\n' "$cmd"
    printf 'bash -c %q\n' "$cmd"
    printf 'rc=$?\n'
    printf 'if [ "$rc" -ne 0 ]; then\n'
    printf '  printf "\\n[tps] failed with exit code %%d: %%s\\n" "$rc" %q\n' "$cmd"
    printf '  if [ -n "$SESSION" ]; then\n'
    printf '    tmux $SOCK set-option -q -t "$SESSION" @tum-rc "$rc" 2>/dev/null || true\n'
    printf '  fi\n'
    printf '  exit "$rc"\n'
    printf 'fi\n'
  } >"$file"
  chmod +x "$file" 2>/dev/null || true
}

# Write a script that runs the commands one after the other. $2 is the
# session that tps run started, and empty for a session that tps did not
# start. $3 is 1 to leave an interactive shell after a failure.
tps_chain_script() {
  local file=$1 session=$2 keep=$3 sock=$4 cmd
  shift 4
  {
    printf '#!/usr/bin/env bash\n'
    printf '# Written by tps run: one command after the other.\n'
    printf 'set -u\n'
    printf 'SESSION=%q\n' "$session"
    printf 'KEEP=%d\n' "$keep"
    printf 'SOCK=%q\n' "$sock"
    printf 'run_one() {\n'
    printf '  printf "\\n[tps] %%s\\n" "$1"\n'
    printf '  bash -c "$1"\n'
    printf '  local rc=$?\n'
    printf '  if [ "$rc" -ne 0 ]; then\n'
    printf '    printf "\\n[tps] failed with exit code %%d: %%s\\n" "$rc" "$1"\n'
    printf '    if [ -n "$SESSION" ]; then\n'
    printf '      tmux $SOCK set-option -q -t "$SESSION" @tum-rc "$rc" 2>/dev/null || true\n'
    printf '    fi\n'
    printf '    [ "$KEEP" -eq 1 ] && exec bash -i\n'
    printf '    exit "$rc"\n'
    printf '  fi\n'
    printf '  return 0\n'
    printf '}\n'
    for cmd in "$@"; do
      printf 'run_one %q || exit $?\n' "$cmd"
    done
    printf 'exit 0\n'
  } >"$file" || return 1
  chmod +x "$file" 2>/dev/null || true
  return 0
}

cmd_run() {
  local size="" window="" split=0 keep=1 name="" layout="" session="" arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_run
        return 0
        ;;
      --size)
        [ $# -ge 2 ] || tps_usage_die "run: --size needs a value"
        size=$2
        shift 2
        ;;
      --window)
        [ $# -ge 2 ] || tps_usage_die "run: --window needs a value"
        window=$2
        shift 2
        ;;
      --session)
        [ $# -ge 2 ] || tps_usage_die "run: --session needs a value"
        session=$2
        shift 2
        ;;
      --layout)
        [ $# -ge 2 ] || tps_usage_die "run: --layout needs a value"
        layout=$2
        shift 2
        ;;
      --split)
        split=1
        shift
        ;;
      --no-keep)
        keep=0
        shift
        ;;
      --name)
        [ $# -ge 2 ] || tps_usage_die "run: --name needs a value"
        name=$2
        shift 2
        ;;
      --)
        shift
        break
        ;;
      -*)
        tps_usage_die "run: unknown option: $arg"
        ;;
      *)
        tps_usage_die "run: put the commands after --"
        ;;
    esac
  done

  [ $# -gt 0 ] || tps_usage_die "run: give at least one command after --"

  case $layout in
    ''|even-horizontal|even-vertical|main-horizontal|main-vertical|tiled) : ;;
    *) tps_usage_die "run: bad layout: $layout" ;;
  esac

  tps_in_tmux ||
    tps_die 1 "run: not inside tmux; a popup needs a client"

  if [ -n "$session" ]; then
    [ -z "$name" ] ||
      tps_usage_die "run: --name is for a new session; --session names one"
    [ "$keep" -eq 1 ] ||
      tps_usage_die "run: --no-keep is for a session that tps run starts"
    tps_session_exists "$session" ||
      tps_die 1 "run: no such session: $session"
    if [ -n "$window" ]; then
      tps_window_exists "$session" "$window" ||
        tps_die 1 "run: no such window: $session:$window"
    fi
  else
    [ -n "$name" ] || name="tps-run-$$"
    tps_session_exists "$name" &&
      tps_die 1 "run: a session already has the name: $name"
    case $name in
      *:*|*.*) tps_usage_die "run: the name cannot hold ':' or '.'" ;;
    esac
  fi

  local size_use=${size:-${TPS_CONF_SIZE:-$TPS_DEFAULT_SIZE}}
  size_use=$(tps_normalise_size "$size_use")
  tps_valid_size "$size_use" ||
    tps_usage_die "run: bad size: ${size:-${TPS_CONF_SIZE:-$TPS_DEFAULT_SIZE}}"

  local dir runner
  dir=$(mktemp -d "${TMPDIR:-/tmp}/tps-run.XXXXXX") ||
    tps_die 1 "run: cannot make a temporary directory"
  runner="$dir/run.sh"

  # A socket flag for the scripts that tmux runs outside this shell.
  local sock=""
  [ -n "${TPS_SOCKET:-}" ] && sock="-L $TPS_SOCKET"

  local cmd script i=1 base="" win_index=""
  if [ -n "$session" ]; then
    # An existing session. With --window, each command gets a pane in that
    # window and the commands run at the same time. Without --window, a new
    # window runs them in order, or in one pane for each command with
    # --split. tps does not set @tum-* options on a session that it did not
    # start.
    if [ -n "$window" ]; then
      base="$session:$window"
      for cmd in "$@"; do
        script="$dir/pane-$i.sh"
        tps_pane_script "$script" "" "$cmd" "$sock" ||
          tps_die 1 "run: cannot write $script"
        tps_tmux split-window -h -t "$base" "bash '$script'" ||
          tps_die 1 "run: cannot split the window: $base"
        i=$((i + 1))
      done
    elif [ "$split" -eq 1 ]; then
      for cmd in "$@"; do
        script="$dir/pane-$i.sh"
        tps_pane_script "$script" "" "$cmd" "$sock" ||
          tps_die 1 "run: cannot write $script"
        if [ "$i" -eq 1 ]; then
          base=$(tps_tmux new-window -P -F '#{window_id}' -t "$session:" \
            -n run "bash '$script'") ||
            tps_die 1 "run: cannot add a window to $session"
        else
          tps_tmux split-window -h -t "$base" "bash '$script'" ||
            tps_die 1 "run: cannot split the window: $session"
        fi
        i=$((i + 1))
      done
    else
      tps_chain_script "$runner" "" 0 "$sock" "$@" ||
        tps_die 1 "run: cannot write $runner"
      base=$(tps_tmux new-window -P -F '#{window_id}' -t "$session:" \
        -n run "bash '$runner'") ||
        tps_die 1 "run: cannot add a window to $session"
    fi
    # The pane stays after its command ends, so the output stays readable.
    tps_tmux set-option -w -t "$base" remain-on-exit on 2>/dev/null || true
    if [ -n "$layout" ]; then
      tps_tmux select-layout -t "$base" "$layout" ||
        tps_die 1 "run: cannot set the layout: $layout"
    fi
    win_index=$(tps_tmux display-message -p -t "$base" '#{window_index}' 2>/dev/null)
    [ -n "$win_index" ] || tps_die 1 "run: cannot find the new window in $session"

    tps_log "run: session=$session window=$win_index layout=${layout:-none}"
    tps_session_log "$session"
    tps_tmux display-popup -E \
      -T "tps run: $session" \
      -w "${size_use%x*}" -h "${size_use#*x}" \
      -d "${HOME:-/}" \
      "$(tps_self) _popup-shell $session $win_index" ||
      tps_die 1 "run: the popup did not open"
    return 0
  fi

  if [ "$split" -eq 0 ]; then
    tps_chain_script "$runner" "$name" "$keep" "$sock" "$@" ||
      tps_die 1 "run: cannot write $runner"

    tps_tmux new-session -d -s "$name" -n run "bash '$runner'" ||
      tps_die 1 "run: cannot start the session: $name"
  else
    # One pane per command: the commands run side by side.
    for cmd in "$@"; do
      script="$dir/pane-$i.sh"
      tps_pane_script "$script" "$name" "$cmd" "$sock" ||
        tps_die 1 "run: cannot write $script"

      if [ "$i" -eq 1 ]; then
        tps_tmux new-session -d -s "$name" -n run "bash '$script'" ||
          tps_die 1 "run: cannot start the session: $name"
        # A pane stays after its command ends, so the output stays readable.
        tps_tmux set-option -t "$name" remain-on-exit on
      else
        tps_tmux split-window -h -t "$name" "bash '$script'" ||
          tps_die 1 "run: cannot split the window: $name"
      fi
      i=$((i + 1))
    done
  fi

  if [ -n "$layout" ]; then
    tps_tmux select-layout -t "$name:" "$layout" ||
      tps_die 1 "run: cannot set the layout: $layout"
  fi

  tps_opt_set "$name" '@tum-keep' "$([ "$keep" -eq 1 ] && echo on || echo off)"
  tps_opt_set "$name" '@tum-cmd' "$*"
  [ -n "$size" ] && tps_opt_set "$name" '@tum-last' "$size_use"
  tps_session_log "$name"

  local target=${window:-0} popup_rc=0
  tps_tmux display-popup -E \
    -T "tps run: $name" \
    -w "${size_use%x*}" -h "${size_use#*x}" \
    -d "${HOME:-/}" \
    "$(tps_self) _popup-shell $name $target" || popup_rc=$?
  if [ "$popup_rc" -ne 0 ]; then
    [ "$keep" -eq 0 ] && tps_tmux kill-session -t "=$name" 2>/dev/null
    tps_die 1 "run: the popup did not open"
  fi

  local rc
  rc=$(tps_opt_get "$name" '@tum-rc')
  [ -n "$rc" ] || rc=0
  tps_log "run: session=$name rc=$rc"
  [ "$keep" -eq 0 ] && tps_tmux kill-session -t "=$name" 2>/dev/null
  exit "$rc"
}

# --------------------------------------------------------------------------
# tps close
# --------------------------------------------------------------------------
cmd_close() {
  local save=0 kill=0 target="" session="" kind="" named=0 arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_close
        return 0
        ;;
      --save-size)
        save=1
        shift
        ;;
      --kill)
        kill=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --)
        shift
        break
        ;;
      -*)
        tps_usage_die "close: unknown option: $arg"
        ;;
      *)
        [ -z "$target" ] || tps_usage_die "close: one target only"
        target=$arg
        named=1
        shift
        ;;
    esac
  done

  # A target names a session, a window or a pane. The form decides what tps
  # closes: "s" the session, "s:w" the window, "s:w.p" the pane. tmux
  # accepts an index, a name or an id for the window and the pane.
  if [ -n "$target" ]; then
    case $target in
      *.*) kind=pane ;;
      *:*) kind=window ;;
      *) kind=session ;;
    esac
    session=${target%%:*}
    tps_session_exists "$session" ||
      tps_die 1 "close: no such session: $session"
    if [ "$kind" != session ]; then
      tps_tmux list-panes -t "$target" -F '#{pane_id}' 2>/dev/null |
        grep -q . ||
        tps_die 1 "close: no such window or pane: $target"
    fi
  fi

  # Two cases. Inside a popup, the popup belongs to the client that opened
  # it, so "display-popup -C" closes nothing. The client of the popup is
  # named by @tum-popup, and detaching it ends attach-session, which closes
  # the "display-popup -E" that runs it. Outside a popup, the client that
  # runs tps owns the popup, and "display-popup -C" closes it.
  #
  # "Inside a popup" needs proof: a live _popup-shell process on the session
  # of this pane (@tum-popup-pid). A tty, or a leftover @tum-popup, is not
  # enough: an old value once made "close --kill" kill the session that the
  # user was in.
  local owner="" client="" here=""
  if tps_in_tmux; then
    here=$(tps_here_session)
    owner=$(tps_popup_here)
    [ -z "$owner" ] || client=$(tps_opt_get "$owner" '@tum-popup')
  fi

  [ -n "$session" ] || session=$owner
  [ -n "$session" ] || session=$here
  if [ -n "$session" ] && [ -z "$target" ]; then
    tps_session_exists "$session" ||
      tps_die 1 "close: no such session: $session"
  fi

  tps_session_log "${session:-}"
  if [ "$save" -eq 1 ]; then
    local last
    [ -n "$session" ] && last=$(tps_opt_get "$session" '@tum-last')
    if [ -n "$last" ]; then
      tps_opt_set "$session" '@tum-size' "$last"
      tps_log "close: saved size $last for $session"
    else
      tps_err "close: no popup size to save for ${session:-this client}"
    fi
  fi

  if [ -n "$owner" ] && [ -z "$client" ]; then
    tps_die 1 "close: cannot find the client of the popup on $owner"
  fi
  if [ -n "$owner" ]; then
    tps_tmux detach-client -t "$client" ||
      tps_die 1 "close: cannot close the popup on $client"
    tps_log "close: closed the popup of $owner"
  elif tps_in_tmux; then
    if tps_tmux display-popup -C 2>/dev/null; then
      tps_log "close: closed the popup"
    else
      tps_log "close: no popup to close"
    fi
  else
    tps_err "close: not inside tmux; no popup to close"
    [ "$kill" -eq 0 ] && exit 1
  fi

  # A window or a pane closes on its own: a close of that target. A session
  # goes away only with --kill, so a plain "tps close" never ends the
  # session you work in.
  if [ "$kind" = window ]; then
    tps_tmux kill-window -t "$target" ||
      tps_die 1 "close: cannot kill the window: $target"
    tps_log "close: killed window $target"
    return 0
  fi
  if [ "$kind" = pane ]; then
    tps_tmux kill-pane -t "$target" ||
      tps_die 1 "close: cannot kill the pane: $target"
    tps_log "close: killed pane $target"
    return 0
  fi

  if [ "$kill" -eq 1 ]; then
    # A named session is safe to kill. Without a name, only a session that
    # a popup shows goes away: a bare "tps close --kill" must not kill the
    # session you work in.
    if [ "$named" -eq 0 ] && [ -z "$owner" ]; then
      tps_die 1 "close: --kill needs a session when no popup is open"
    fi
    [ -n "$session" ] || tps_die 1 "close: --kill needs a session"
    tps_tmux kill-session -t "=$session" ||
      tps_die 1 "close: cannot kill the session: $session"
    tps_log "close: killed $session"
  fi
}

# --------------------------------------------------------------------------
# tps flip
# --------------------------------------------------------------------------
# The newest session that "tps run" started, or nothing. Only a session
# that tps run started holds @tum-cmd.
tps_latest_run_session() {
  local created name best="" best_at=-1
  while read -r created name; do
    [ -n "$name" ] || continue
    [ -n "$(tps_opt_get "$name" '@tum-cmd')" ] || continue
    [ "$created" -ge "$best_at" ] 2>/dev/null || continue
    best_at=$created
    best=$name
  done < <(tps_tmux list-sessions -F '#{session_created} #{session_name}' 2>/dev/null)
  printf '%s\n' "$best"
}

cmd_flip() {
  local arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_flip
        return 0
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      *)
        tps_usage_die "flip: unknown argument: $arg"
        ;;
    esac
  done

  tps_in_tmux ||
    tps_die 1 "flip: not inside tmux; a popup needs a client"

  # A popup is open here: flip closes it. That also works when the popup
  # shows the run session, so one key shows and hides the same work.
  if [ -n "$(tps_popup_here)" ]; then
    tps_log "flip: a popup is open; closing it"
    cmd_close
    return $?
  fi

  # No popup: show the newest run session.
  local run
  run=$(tps_latest_run_session)
  if [ -n "$run" ]; then
    tps_log "flip: showing the run session $run"
    cmd_popup "$run"
    return $?
  fi

  # No run session either: close the popup of this client, if there is one.
  if tps_tmux display-popup -C 2>/dev/null; then
    tps_log "flip: closed the popup"
    return 0
  fi
  tps_die 1 "flip: no run session and no popup"
}

# --------------------------------------------------------------------------
# session menu, from "tps popup" when several sessions are open
# --------------------------------------------------------------------------
tps_pick_session() {
  # A menu item holds a tmux command, not a shell command. A bare path is
  # not a tmux command, so each item runs the shell through run-shell.
  # The session that the client shows stays out of the menu: a popup on it
  # would only show the screen you are on, with a second client on it.
  local -a items=()
  local name self cmd cur
  self=$(tps_self)
  cur=$(tps_session_of_client "$(tps_client_tty)")
  [ -n "$cur" ] || cur=$(tps_current_session)
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    [ "$name" = "$cur" ] && continue
    cmd="$(tps_shquote "$self") popup $(tps_shquote "$name")"
    items+=("$name" "" "run-shell \"$(tps_tmux_shquote "$cmd")\"")
  done < <(tps_tmux list-sessions -F '#{session_name}' 2>/dev/null)

  [ ${#items[@]} -gt 0 ] || tps_die 1 "popup: no other session"

  tps_log "popup: menu of ${#items[@]} sessions"
  tps_in_tmux ||
    tps_die 1 "popup: not inside tmux; a menu needs a client"
  tps_tmux display-menu -T "tps: sessions" "${items[@]}" ||
    tps_die 1 "popup: the menu did not open"
}

# --------------------------------------------------------------------------
# tps list
# --------------------------------------------------------------------------
cmd_list() {
  local arg long=0
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_list
        return 0
        ;;
      -l|--long)
        long=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      *)
        tps_usage_die "list: unknown argument: $arg"
        ;;
    esac
  done

  local names
  names=$(tps_tmux list-sessions -F '#{session_name}' 2>/dev/null) || {
    tps_err "list: no tmux server"
    return 1
  }
  [ -n "$names" ] || {
    tps_err "list: no session"
    return 1
  }

  tps_log "list: $(printf '%s\n' "$names" | wc -l | tr -d ' ') sessions"

  local clients
  clients=$(tps_tmux list-clients -F '#{client_tty}' 2>/dev/null)

  printf '%-24s %-8s %-8s %-5s %s\n' SESSION ATTACHED AGE POPUP LAST
  local s attached age popped popup_tty last name value line
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    attached=$(tps_tmux list-clients -F '#{client_session}' 2>/dev/null |
      grep -cxF -- "$s")
    [ "$attached" -gt 0 ] 2>/dev/null &&
      attached=yes ||
      attached=no
    age=$(tps_age $(( $(tps_now) - $(tps_tmux display-message -p -t "$s" '#{session_created}' 2>/dev/null || echo "$(tps_now)") )))
    popped=$(tps_opt_get "$s" '@tum-popped')
    popup_tty=$(tps_opt_get "$s" '@tum-popup')
    if [ -n "$popup_tty" ] && printf '%s\n' "$clients" | grep -qxF -- "$popup_tty"; then
      popup=yes
    else
      popup=no
    fi
    last=$(tps_stamp "$popped")
    printf '%-24s %-8s %-8s %-5s %s\n' "$s" "$attached" "$age" "$popup" "$last"
    if [ "$long" -eq 1 ]; then
      while IFS= read -r line; do
        [ -n "$line" ] || continue
        name=${line%% *}
        value=${line#* }
        case $value in
          \"*\") value=${value#\"} ; value=${value%\"} ;;
        esac
        printf '  %s=%s\n' "$name" "$value"
      done < <(tps_tmux show-options -t "$s" 2>/dev/null | grep '^@tum-' | sort)
    fi
  done <<<"$names"
}

# --------------------------------------------------------------------------
# tps status
# --------------------------------------------------------------------------
cmd_status() {
  local session=""
  while [ $# -gt 0 ]; do
    case $1 in
      -h|--help)
        tps_help_status
        return 0
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "status: unknown option: $1"
        ;;
      *)
        [ -z "$session" ] || tps_usage_die "status: one session only"
        session=$1
        shift
        ;;
    esac
  done

  [ -n "$session" ] || session=$(tps_current_session)
  [ -n "$session" ] || tps_usage_die "status: name a session"
  tps_session_exists "$session" ||
    tps_die 1 "status: no such session: $session"

  tps_session_log "$session"
  tps_log "status: session=$session"

  local data
  data=$(tps_tmux list-panes -s -t "=$session" \
    -F '#{window_index}	#{pane_index}	#{session_name}:#{window_index}.#{pane_index}	#{pane_current_command}	#{pane_active}' 2>/dev/null) ||
    tps_die 1 "status: cannot read the panes of $session"

  local windows
  windows=$(printf '%s\n' "$data" | cut -f1 | sort -u | wc -l | tr -d ' ')
  printf 'session: %s (%s windows, %s panes)\n' \
    "$session" "$windows" "$(printf '%s\n' "$data" | wc -l | tr -d ' ')"
  printf '%-4s %-5s %-20s %-16s %s\n' WIN PANE TARGET COMMAND ACTIVE
  local w p target cmd active
  while IFS='	' read -r w p target cmd active; do
    [ -n "$w" ] || continue
    printf '%-4s %-5s %-20s %-16s %s\n' "$w" "$p" "$target" "$cmd" \
      "$([ "$active" = 1 ] && echo yes || echo no)"
  done <<<"$data"
}

# --------------------------------------------------------------------------
# tps wait
# --------------------------------------------------------------------------
cmd_wait() {
  local target="" timeout=60 grace=5 poll="$TPS_WAIT_POLL" arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_wait
        return 0
        ;;
      --timeout)
        [ $# -ge 2 ] || tps_usage_die "wait: --timeout needs a value"
        timeout=$2
        shift 2
        ;;
      --grace)
        [ $# -ge 2 ] || tps_usage_die "wait: --grace needs a value"
        grace=$2
        shift 2
        ;;
      --poll)
        [ $# -ge 2 ] || tps_usage_die "wait: --poll needs a value"
        poll=$2
        shift 2
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "wait: unknown option: $arg"
        ;;
      *)
        [ -z "$target" ] || tps_usage_die "wait: one target only"
        target=$arg
        shift
        ;;
    esac
  done

  [ -n "$target" ] || tps_usage_die \
    "wait: name a session, a window (session:window) or a pane (session:window.pane)"
  case $timeout in
    ''|*[!0-9]*) tps_usage_die "wait: --timeout takes a number of seconds" ;;
  esac
  case $grace in
    ''|*[!0-9]*) tps_usage_die "wait: --grace takes a number of seconds" ;;
  esac
  case $poll in
    ''|*[!0-9.]*|*.*.*) tps_usage_die "wait: --poll takes a number of seconds" ;;
  esac

  # A target names a session, a window or a pane, as for "tps close":
  # "s" the session, "s:w" the window, "s:w.p" the pane.
  local session=${target%%:*} kind id=""
  case $target in
    *.*) kind=pane ;;
    *:*) kind=window ;;
    *) kind=session ;;
  esac
  tps_session_log "$session"
  tps_session_exists "$session" ||
    tps_die 1 "wait: no such session: $session"
  # Resolve the target with an exact match. tmux falls back to the current
  # window or pane when a target does not exist, so a bare display-message
  # would wait on the wrong one.
  local win_part pane_part
  case $kind in
    session) : ;;
    window)
      id=$(tps_tmux list-windows -t "$session" \
        -F '#{window_index}|#{window_id}|#{window_name}' 2>/dev/null |
        awk -F'|' -v w="${target#*:}" '$1 == w || $3 == w { print $2; exit }')
      [ -n "$id" ] || tps_die 1 "wait: no such window: $target"
      ;;
    pane)
      win_part=${target%.*}
      win_part=${win_part#*:}
      pane_part=${target##*.}
      id=$(tps_tmux list-panes -t "$session:$win_part" \
        -F '#{pane_index}|#{pane_id}' 2>/dev/null |
        awk -F'|' -v p="$pane_part" '$1 == p || $2 == p { print $2; exit }')
      [ -n "$id" ] || tps_die 1 "wait: no such pane: $target"
      ;;
  esac

  tps_log "wait: $target ($kind ${id:-none}) timeout=$timeout grace=$grace poll=$poll"

  # The status of a command is readable only while its pane stays after the
  # command ends, so ask tmux to keep the pane and close it ourselves.
  if [ "$kind" != session ]; then
    tps_tmux set-option -w -t "$id" remain-on-exit on 2>/dev/null || true
  fi

  local start elapsed status="" panes dead rc
  start=$(tps_now)
  while :; do
    case $kind in
      session)
        # A session is gone when tmux no longer has it.
        if ! tps_session_exists "$session"; then
          tps_log "wait: $target closed"
          return 0
        fi
        ;;
      window|pane)
        panes=$(tps_tmux list-panes -t "$id" \
          -F '#{pane_dead} #{pane_dead_status}' 2>/dev/null)
        if [ -z "$panes" ]; then
          # Gone. Its exit code is the last one seen.
          [ -n "$status" ] || status=0
          tps_log "wait: $target closed, status $status"
          return "$status"
        fi
        while read -r dead rc; do
          if [ "$dead" = 1 ]; then
            status=${rc:-0}
            break
          fi
        done <<<"$panes"
        if [ -n "$status" ]; then
          if [ "$kind" = pane ]; then
            tps_tmux kill-pane -t "$id" 2>/dev/null || true
          else
            tps_tmux kill-window -t "$id" 2>/dev/null || true
          fi
          tps_log "wait: $target exited $status"
          return "$status"
        fi
        ;;
    esac

    elapsed=$(( $(tps_now) - start ))
    if [ "$elapsed" -ge "$timeout" ]; then
      tps_err "wait: timeout after ${timeout}s; killing $target in ${grace}s"
      sleep "$grace"
      case $kind in
        session) tps_tmux kill-session -t "=$session" 2>/dev/null || true ;;
        window) tps_tmux kill-window -t "$id" 2>/dev/null || true ;;
        pane) tps_tmux kill-pane -t "$id" 2>/dev/null || true ;;
      esac
      tps_log "wait: killed $target after a timeout"
      return 124
    fi
    sleep "$poll"
  done
}

# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------
main() {
  # The options for every command may come before or after the command name.
  # Everything after "--" belongs to the command, so it is left alone.
  local -a rest=()
  local ddash=0
  while [ $# -gt 0 ]; do
    if [ "$ddash" -eq 0 ]; then
      case $1 in
        --log)
          TPS_LOG=${2:-}
          shift 2
          continue
          ;;
        --max-size)
          TPS_LOG_MAX=${2:-}
          shift 2
          continue
          ;;
        -V|--version)
          printf 'tps %s\n' "$TPS_VERSION"
          return 0
          ;;
        --)
          ddash=1
          rest+=("$1")
          shift
          continue
          ;;
      esac
    fi
    rest+=("$1")
    shift
  done

  tps_read_config
  [ -n "$TPS_LOG" ] || TPS_LOG=$TPS_CONF_LOG

  local cmd=${rest[0]:-}
  local -a args=()
  [ ${#rest[@]} -gt 0 ] && args=("${rest[@]:1}")

  case $cmd in
    '')
      tps_usage
      ;;
    popup) cmd_popup "${args[@]}" ;;
    _popup-shell) cmd_popup_shell "${args[@]}" ;;
    run) cmd_run "${args[@]}" ;;
    close) cmd_close "${args[@]}" ;;
    flip) cmd_flip "${args[@]}" ;;
    list) cmd_list "${args[@]}" ;;
    status) cmd_status "${args[@]}" ;;
    wait) cmd_wait "${args[@]}" ;;
    -V|--version|version)
      printf 'tps %s\n' "$TPS_VERSION"
      ;;
    -h|--help)
      tps_usage
      ;;
    *)
      tps_err "no such command: $cmd"
      printf 'try: tps --help\n' >&2
      exit 2
      ;;
  esac
}

main "$@"
