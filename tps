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
TPS_QUIET=0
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
  tps_log "$*"
  [ "${TPS_QUIET:-0}" -eq 1 ] && return 0
  printf 'tps: %s\n' "$*"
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

# Print TSV from stdin. On a terminal: aligned columns (column -t, or a
# pure-bash fallback). When stdout is not a TTY (pipe/file): raw TSV so
# scripts and "tps status | column -t" keep working.
tps_print_tsv() {
  if [ -t 1 ]; then
    if command -v column >/dev/null 2>&1; then
      column -t -s "$(printf '\t')"
      return 0
    fi
    # Fallback: measure columns, then pad. Tabs in fields are not expected.
    local -a rows=() widths=()
    local line i n f
    while IFS= read -r line || [ -n "$line" ]; do
      rows+=("$line")
      i=0
      while IFS= read -r f; do
        n=${#f}
        if [ -z "${widths[i]:-}" ] || [ "$n" -gt "${widths[i]}" ]; then
          widths[i]=$n
        fi
        i=$((i + 1))
      done < <(printf '%s\n' "$line" | tr '\t' '\n')
    done
    local out pad
    for line in "${rows[@]}"; do
      out=""
      i=0
      while IFS= read -r f; do
        pad=${widths[i]:-0}
        if [ "$i" -gt 0 ]; then
          out+="  "
        fi
        out+=$(printf "%-*s" "$pad" "$f")
        i=$((i + 1))
      done < <(printf '%s\n' "$line" | tr '\t' '\n')
      printf '%s\n' "$out"
    done
  else
    cat
  fi
}

# --------------------------------------------------------------------------
# target parsing: session | session:window | session:window.pane
# --------------------------------------------------------------------------
# Sets TPS_TARGET_SESSION, TPS_TARGET_WINDOW, TPS_TARGET_PANE, TPS_TARGET_KIND
# (session|window|pane). Empty input clears them and returns 1.
tps_parse_target() {
  local target=$1
  TPS_TARGET_SESSION=""
  TPS_TARGET_WINDOW=""
  TPS_TARGET_PANE=""
  TPS_TARGET_KIND=""
  [ -n "$target" ] || return 1
  case $target in
    *.*)
      TPS_TARGET_KIND=pane
      TPS_TARGET_SESSION=${target%%:*}
      local rest=${target#*:}
      TPS_TARGET_WINDOW=${rest%.*}
      TPS_TARGET_PANE=${rest##*.}
      ;;
    *:*)
      TPS_TARGET_KIND=window
      TPS_TARGET_SESSION=${target%%:*}
      TPS_TARGET_WINDOW=${target#*:}
      ;;
    *)
      TPS_TARGET_KIND=session
      TPS_TARGET_SESSION=$target
      ;;
  esac
  [ -n "$TPS_TARGET_SESSION" ] || return 1
  return 0
}

# True if the named target exists in tmux.
tps_target_exists() {
  local target=$1
  tps_parse_target "$target" || return 1
  tps_session_exists "$TPS_TARGET_SESSION" || return 1
  case $TPS_TARGET_KIND in
    session) return 0 ;;
    window)
      tps_window_exists "$TPS_TARGET_SESSION" "$TPS_TARGET_WINDOW"
      ;;
    pane)
      tps_tmux list-panes -t "$TPS_TARGET_SESSION:$TPS_TARGET_WINDOW" \
        -F '#{pane_index} #{pane_id}' 2>/dev/null |
        awk -v p="$TPS_TARGET_PANE" '$1 == p || $2 == p { found=1 } END { exit !found }'
      ;;
  esac
}

# What this client's popup is showing, as session, session:window, or empty.
# When a pane is zoomed, appends .pane.
tps_popup_target() {
  local sess window pane zoomed
  sess=$(tps_popup_here)
  [ -n "$sess" ] || return 0
  window=$(tps_opt_get "$sess" '@tum-window')
  if [ -z "$window" ]; then
    window=$(tps_tmux display-message -p -t "$sess" '#{window_index}' 2>/dev/null)
  fi
  if [ -z "$window" ]; then
    printf '%s\n' "$sess"
    return 0
  fi
  zoomed=$(tps_tmux display-message -p -t "$sess:$window" '#{window_zoomed_flag}' 2>/dev/null)
  if [ "$zoomed" = 1 ]; then
    pane=$(tps_tmux display-message -p -t "$sess:$window" '#{pane_index}' 2>/dev/null)
    if [ -n "$pane" ]; then
      printf '%s:%s.%s\n' "$sess" "$window" "$pane"
      return 0
    fi
  fi
  printf '%s:%s\n' "$sess" "$window"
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
tps — show a tmux session in a popup

Usage:
  tps [--help] [--version]
  tps <command> [options]

Commands:

  popup [-t TARGET] [--size S]
      Show a target in a popup. Already showing it: do nothing.
      Different target open: switch in place. None: open a popup.
      A pane target is selected and zoomed.

  run [--name N] [--size S] [--no-keep] -- <cmd>...
      New ephemeral session, run commands, show in a popup.
      Escape closes the popup (tmux -EE).

  exec -t TARGET [--size S] -- <cmd>...
      Run commands inside an existing session or window.

  close [-t TARGET] [--save-size] [--kill] [--force]
      Close the popup, or a window/pane. --force allows closing
      the content currently shown in the popup.

  flip
      Show or hide the newest session started by tps run.

  list [-l|--long]
      Sessions as TSV (session, attached, age, popup, last).

  status [-t TARGET]
      Panes as TSV for all sessions (or only -t). Prefers @tum-pane-cmd;
      if the process is a shell, shows a child command when possible.

  wait -t TARGET [--timeout N] [--grace N] [--poll S]
      Block until the target closes; exit with its status.

  current-popup [-q]
      Print what this client's popup shows, or nothing.

Targets:
  Use -t / --target only (no positional targets).
  Forms: session | session:window | session:window.pane

Global options:
  --log <file>     Log actions to a file
  --max-size <n>   Stop logging after n bytes
  -q, --quiet      Suppress non-error messages

Sizes: WxH or N%xN% (for example 120x40, 80%x60%). "full" is the whole screen.

  tps <command> --help   help for one command

Exit codes: 0 ok · 1 error · 2 usage · 3 missing dependency
EOF
}

tps_help_popup() {
  cat <<'EOF'
tps popup [-t TARGET] [--size S]

Show a target in a popup.

  -t, --target TARGET   session | session:window | session:window.pane
                        Window: select it. Pane: select and zoom it.
                        Target must already exist.
  --size S              WxH or N%xN%. Default: @tum-size, then 90%x90%.
                        "full" is the whole screen.

Without -t: show the only other session, or open a menu. Never the
session you are already in.

Behaviour:
  already showing TARGET  → do nothing
  popup on something else → switch inside the existing popup
  no popup                → open one (Escape closes it)

Writes @tum-window, @tum-popped, @tum-last. Size is kept with
"tps close --save-size".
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
tps close [-t TARGET] [--save-size] [--kill] [--force]

Close the popup. The session keeps running. It works from inside the popup
and from the client that opened the popup.

  -t TARGET    What to close: session, session:window, or session:window.pane.
  --save-size  Write the size of the last popup to @tum-size.
  --kill       Kill the session too (when TARGET is a session).
  --force      Allow closing the session/window/pane that the popup is
               currently showing, or the pane where close itself runs.

Without --force, tps refuses to close the content currently displayed in
the popup (that would leave the popup empty) and refuses to close the
pane or window from which the command is run.
EOF
}

tps_help_flip() {
  cat <<'EOF'
tps flip

Show or hide the newest session started by tps run.

  • Popup open  → close it
  • Popup closed → open the latest run session
  • Neither      → error

No target argument. Bind to a key for a one-key toggle.
EOF
}

tps_help_list() {
  cat <<'EOF'
tps list [-l|--long]

List sessions. On a terminal the columns are aligned; when piped, output
is raw TSV (same as "tps list | column -t").

Columns:

  session   session name
  attached  yes if a client is attached
  age       time since the session was created
  popup     yes if a popup shows this session now
  last      time of the last tps popup, or -

  -l, --long  After each session, emit one TSV row per @tum-* option:
              session, option name, value
EOF
}

tps_help_status() {
  cat <<'EOF'
tps status [-t TARGET]

List panes. Without -t: every session. On a terminal the columns are
aligned; when piped, output is raw TSV.

  -t session               that session only
  -t session:window        that window only
  -t session:window.pane   that pane only

Columns:

  session   session name
  window    window index
  pane      pane index
  target    full target (session:window.pane)
  command   what runs in the pane:
              1. @tum-pane-cmd if set by tps run/exec
              2. else the process name from tmux
              3. if that is a shell, a child command line when found
  active    yes if the pane has focus in its window
  here      yes if this is the pane where status itself is running
EOF
}

tps_help_wait() {
  cat <<'EOF'
tps wait -t TARGET [--timeout N] [--grace N] [--poll S]

Wait until a target closes. TARGET is session, session:window, or
session:window.pane (-t required; no positional target).

  --timeout N  Stop after N seconds. Default: 60.
  --grace N    Seconds between timeout and kill. Default: 5.
  --poll S     Seconds between checks. Default: 0.2.

Exit code is the command's exit code for a window/pane, or 0 when a
session is gone. On timeout: message, grace wait, kill target, exit 124.
EOF
}

# --------------------------------------------------------------------------
# tps popup
# --------------------------------------------------------------------------
cmd_popup() {
  local target="" size="" arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_popup
        return 0
        ;;
      -t|--target)
        [ $# -ge 2 ] || tps_usage_die "popup: -t needs a target"
        target=$2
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
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --)
        shift
        break
        ;;
      -*)
        tps_usage_die "popup: unknown option: $arg"
        ;;
      *)
        tps_usage_die "popup: use -t TARGET (no positional target)"
        ;;
    esac
  done

  local cur="" current_popup=""
  if tps_in_tmux; then
    cur=$(tps_here_session)
    current_popup=$(tps_popup_target)
  fi

  # No -t: show another session, never the one the client is attached to.
  if [ -z "$target" ]; then
    [ -n "$cur" ] ||
      tps_die 1 "popup: no client here; give -t TARGET"
    local -a others=()
    local other
    while IFS= read -r other; do
      [ -n "$other" ] && others+=("$other")
    done < <(tps_other_sessions "$cur")
    case ${#others[@]} in
      0) tps_die 1 "popup: no other session; give -t TARGET" ;;
      1) target=${others[0]} ;;
      *)
        tps_log "popup: ${#others[@]} other sessions; opening the menu"
        tps_pick_session
        return
        ;;
    esac
  fi

  tps_parse_target "$target" ||
    tps_usage_die "popup: -t requires session or session:window[.pane]"
  tps_target_exists "$target" ||
    tps_die 1 "popup: no such target: $target"

  local session=$TPS_TARGET_SESSION
  local window=$TPS_TARGET_WINDOW
  local pane=$TPS_TARGET_PANE
  local kind=$TPS_TARGET_KIND

  tps_session_log "$session"

  # Already showing this target (including zoomed pane) → no-op.
  if [ -n "$current_popup" ] && [ "$current_popup" = "$target" ]; then
    tps_log "popup: already showing $target"
    return 0
  fi
  # Same session:window without pane detail, and no pane requested → no-op
  # when the popup already shows that window (any pane, unzoomed match).
  if [ -n "$current_popup" ] && [ "$kind" != pane ]; then
    local cur_sess=${current_popup%%:*}
    local cur_rest=${current_popup#*:}
    local cur_win=${cur_rest%%.*}
    if [ "$cur_sess" = "$session" ]; then
      if [ "$kind" = session ] || [ "$cur_win" = "$window" ]; then
        if [ "$kind" = session ] || [ -n "$window" ]; then
          if [ "$kind" = session ] || [ "$current_popup" = "$session:$window" ] ||
             [ "${current_popup%%.*}" = "$session:$window" ]; then
            tps_log "popup: already showing $target (matched $current_popup)"
            return 0
          fi
        fi
      fi
    fi
  fi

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

  # Popup already open on a different target → switch in place.
  if [ -n "$current_popup" ]; then
    local owner client
    owner=$(tps_popup_here)
    client=$(tps_opt_get "$owner" '@tum-popup')
    tps_log "popup: switching popup from $current_popup to $target"
    tps_opt_set "$session" '@tum-window' "$window"
    tps_opt_set "$session" '@tum-popped' "$(tps_now)"
    tps_opt_set "$session" '@tum-last' "$use_size"
    if [ -n "$client" ]; then
      # Point the existing popup client at the new session:window.
      tps_tmux switch-client -c "$client" -t "$session:$window" 2>/dev/null ||
        tps_tmux switch-client -t "$session:$window" 2>/dev/null ||
        tps_die 1 "popup: cannot switch the popup client to $session:$window"
    else
      tps_tmux switch-client -t "$session:$window" 2>/dev/null ||
        tps_die 1 "popup: cannot switch to $session:$window"
    fi
    if [ -n "$pane" ]; then
      tps_tmux select-pane -t "$session:$window.$pane" 2>/dev/null ||
        tps_die 1 "popup: no such pane: $session:$window.$pane"
      tps_tmux resize-pane -Z -t "$session:$window.$pane" 2>/dev/null || true
    fi
    # Keep @tum-popup / pid on the session that owns the popup client.
    if [ -n "$owner" ] && [ "$owner" != "$session" ]; then
      local pty ppid
      pty=$(tps_opt_get "$owner" '@tum-popup')
      ppid=$(tps_opt_get "$owner" '@tum-popup-pid')
      tps_opt_unset "$owner" '@tum-popup'
      tps_opt_unset "$owner" '@tum-popup-pid'
      [ -n "$pty" ] && tps_opt_set "$session" '@tum-popup' "$pty"
      [ -n "$ppid" ] && tps_opt_set "$session" '@tum-popup-pid' "$ppid"
    fi
    return 0
  fi

  # No popup open → open one.
  tps_opt_set "$session" '@tum-size' "${saved_size:-$TPS_DEFAULT_SIZE}"
  tps_opt_set "$session" '@tum-window' "$window"
  tps_opt_set "$session" '@tum-popped' "$(tps_now)"
  tps_opt_set "$session" '@tum-last' "$use_size"
  tps_log "popup: open session=$session window=$window pane=${pane:-} size=$use_size"

  tps_in_tmux ||
    tps_die 1 "popup: not inside tmux; a popup needs a client"
  tps_tmux display-popup -EE \
    -T "tps: $session" \
    -w "${use_size%x*}" -h "${use_size#*x}" \
    -d "${HOME:-/}" \
    "$(tps_self) _popup-shell $session $window ${pane:-}" ||
    tps_die 1 "popup: the popup did not open"
}

# Inside the popup: record the client, then attach to the session.
# Optional $3 is a pane index: select and zoom it after attach.
cmd_popup_shell() {
  local session=$1 window=${2:-0} pane=${3:-} tty rc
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
  if [ "$rc" -eq 0 ] && [ -n "$pane" ]; then
    tps_tmux select-pane -t "$session:$window.$pane" 2>/dev/null || true
    tps_tmux resize-pane -Z -t "$session:$window.$pane" 2>/dev/null || true
  fi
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
    printf 'CMD=%q\n' "$cmd"
    # Record the user command on this pane so "tps status" shows it instead
    # of the wrapper shell (bash).
    printf 'pane=${TMUX_PANE:-}\n'
    printf 'if [ -n "$pane" ]; then\n'
    printf '  tmux $SOCK set-option -pq -t "$pane" @tum-pane-cmd "$CMD" 2>/dev/null || true\n'
    printf 'fi\n'
    printf 'printf "\\n[tps] %%s\\n" "$CMD"\n'
    printf 'bash -c "$CMD"\n'
    printf 'rc=$?\n'
    printf 'if [ "$rc" -ne 0 ]; then\n'
    printf '  printf "\\n[tps] failed with exit code %%d: %%s\\n" "$rc" "$CMD"\n'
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
    # Show the chain summary on the pane for "tps status".
    printf 'pane=${TMUX_PANE:-}\n'
    printf 'if [ -n "$pane" ]; then\n'
    printf '  tmux $SOCK set-option -pq -t "$pane" @tum-pane-cmd %q 2>/dev/null || true\n' "$*"
    printf 'fi\n'
    printf 'run_one() {\n'
    printf '  printf "\\n[tps] %%s\\n" "$1"\n'
    printf '  if [ -n "${TMUX_PANE:-}" ]; then\n'
    printf '    tmux $SOCK set-option -pq -t "$TMUX_PANE" @tum-pane-cmd "$1" 2>/dev/null || true\n'
    printf '  fi\n'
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
      -q|--quiet)
        TPS_QUIET=1
        shift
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
    tps_tmux display-popup -EE \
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
  tps_tmux display-popup -EE \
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
  local save=0 kill=0 force=0 target="" session="" kind="" named=0 arg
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
      --force)
        force=1
        shift
        ;;
      -t|--target)
        [ $# -ge 2 ] || tps_usage_die "close: -t needs a target"
        [ -z "$target" ] || tps_usage_die "close: one target only"
        target=$2
        named=1
        shift 2
        ;;
      -q|--quiet)
        TPS_QUIET=1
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
        tps_usage_die "close: use -t TARGET (no positional target)"
        ;;
    esac
  done

  # A target names a session, a window or a pane. The form decides what tps
  # closes: "s" the session, "s:w" the window, "s:w.p" the pane. tmux
  # accepts an index, a name or an id for the window and the pane.
  if [ -n "$target" ]; then
    tps_parse_target "$target" ||
      tps_usage_die "close: -t requires session or session:window[.pane]"
    kind=$TPS_TARGET_KIND
    session=$TPS_TARGET_SESSION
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
  local owner="" client="" here="" shown=""
  if tps_in_tmux; then
    here=$(tps_here_session)
    owner=$(tps_popup_here)
    [ -z "$owner" ] || client=$(tps_opt_get "$owner" '@tum-popup')
    shown=$(tps_popup_target)
  fi

  # Without --force, refuse to close the content the popup is showing (that
  # would leave the popup empty) or the session/window we are running in.
  if [ "$force" -eq 0 ] && [ -n "$target" ] && [ -n "$kind" ]; then
    if [ -n "$shown" ]; then
      local show_sess=${shown%%:*}
      if [ "$kind" = session ] && [ "$session" = "$show_sess" ]; then
        tps_die 1 "close: refuses to close the session shown in the popup; use --force"
      fi
      if [ "$kind" != session ] && [ "$target" = "$shown" ]; then
        tps_die 1 "close: refuses to close the target shown in the popup; use --force"
      fi
    fi
    if [ -n "$here" ] && [ "$kind" = session ] && [ "$session" = "$here" ] &&
       [ -z "$owner" ]; then
      tps_die 1 "close: refuses to close the session you are in; use --force"
    fi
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
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "flip: unknown option: $arg"
        ;;
      *)
        tps_usage_die "flip: unexpected argument: $arg"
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
    cmd_popup -t "$run"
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
    cmd="$(tps_shquote "$self") popup -t $(tps_shquote "$name")"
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
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "list: unknown option: $arg"
        ;;
      *)
        tps_usage_die "list: unexpected argument: $arg"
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

  {
    printf 'session\tattached\tage\tpopup\tlast\n'
    local s attached age popped popup_tty last name value line popup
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
      printf '%s\t%s\t%s\t%s\t%s\n' "$s" "$attached" "$age" "$popup" "$last"
      if [ "$long" -eq 1 ]; then
        while IFS= read -r line; do
          [ -n "$line" ] || continue
          name=${line%% *}
          value=${line#* }
          case $value in
            \"*\") value=${value#\"} ; value=${value%\"} ;;
          esac
          printf '%s\t%s\t%s\n' "$s" "$name" "$value"
        done < <(tps_tmux show-options -t "$s" 2>/dev/null | grep '^@tum-' | sort)
      fi
    done <<<"$names"
  } | tps_print_tsv
}

# --------------------------------------------------------------------------
# tps status
# --------------------------------------------------------------------------
cmd_status() {
  local target="" arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        tps_help_status
        return 0
        ;;
      -t|--target)
        [ $# -ge 2 ] || tps_usage_die "status: -t needs a target"
        target=$2
        shift 2
        ;;
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "status: unknown option: $arg"
        ;;
      *)
        tps_usage_die "status: use -t TARGET (no positional target)"
        ;;
    esac
  done

  local filter_session="" filter_window="" filter_pane="" kind=""
  if [ -n "$target" ]; then
    tps_parse_target "$target" ||
      tps_usage_die "status: -t requires session or session:window[.pane]"
    filter_session=$TPS_TARGET_SESSION
    filter_window=$TPS_TARGET_WINDOW
    filter_pane=$TPS_TARGET_PANE
    kind=$TPS_TARGET_KIND
    tps_target_exists "$target" ||
      tps_die 1 "status: no such target: $target"
    [ "$kind" = session ] && filter_window="" && filter_pane=""
    [ "$kind" = window ] && filter_pane=""
  fi

  tps_log "status: target=${target:-all}"

  local here_sess="" here_win="" here_pane=""
  if [ -n "${TMUX_PANE:-}" ]; then
    here_sess=$(tps_tmux display-message -p -t "$TMUX_PANE" '#{session_name}' 2>/dev/null)
    here_win=$(tps_tmux display-message -p -t "$TMUX_PANE" '#{window_index}' 2>/dev/null)
    here_pane=$(tps_tmux display-message -p -t "$TMUX_PANE" '#{pane_index}' 2>/dev/null)
  fi

  local names
  if [ -n "$filter_session" ]; then
    names=$filter_session
  else
    names=$(tps_tmux list-sessions -F '#{session_name}' 2>/dev/null) || {
      tps_err "status: no tmux server"
      return 1
    }
    [ -n "$names" ] || {
      tps_err "status: no session"
      return 1
    }
  fi

  {
    printf 'session\twindow\tpane\ttarget\tcommand\tactive\there\n'
    local s data w p tgt user_cmd cur_cmd pid active here cmd child
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      tps_session_log "$s"
      data=$(tps_tmux list-panes -s -t "=$s" \
        -F '#{window_index}	#{pane_index}	#{session_name}:#{window_index}.#{pane_index}	#{@tum-pane-cmd}	#{pane_current_command}	#{pane_pid}	#{pane_active}' 2>/dev/null) ||
        continue
      while IFS='	' read -r w p tgt user_cmd cur_cmd pid active; do
        [ -n "$w" ] || continue
        if [ -n "$filter_window" ] && [ "$w" != "$filter_window" ]; then
          continue
        fi
        if [ -n "$filter_pane" ] && [ "$p" != "$filter_pane" ]; then
          continue
        fi
        if [ -n "$user_cmd" ]; then
          cmd=$user_cmd
        else
          cmd=$cur_cmd
          # Shell in the pane: prefer a child process command line when present.
          case $cmd in
            bash|sh|zsh|dash|fish|ksh)
              child=""
              if [ -n "$pid" ] && [ -d "/proc/$pid" ]; then
                child=$(ps --ppid "$pid" -o args= 2>/dev/null | head -n1 | sed 's/^[[:space:]]*//')
                if [ -z "$child" ]; then
                  child=$(
                    cpid=$(tr ' ' '\n' <"/proc/$pid/task/$pid/children" 2>/dev/null | head -n1)
                    if [ -n "$cpid" ] && [ -r "/proc/$cpid/cmdline" ]; then
                      tr '\0' ' ' <"/proc/$cpid/cmdline" 2>/dev/null | sed 's/[[:space:]]*$//'
                    fi
                  )
                fi
              fi
              [ -n "$child" ] && cmd=$child
              ;;
          esac
        fi
        here=no
        if [ -n "$here_sess" ] && [ "$s" = "$here_sess" ] &&
           [ "$w" = "$here_win" ] && [ "$p" = "$here_pane" ]; then
          here=yes
        fi
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$s" "$w" "$p" "$tgt" "$cmd" \
          "$([ "$active" = 1 ] && echo yes || echo no)" "$here"
      done <<<"$data"
    done <<<"$names"
  } | tps_print_tsv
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
      -t|--target)
        [ $# -ge 2 ] || tps_usage_die "wait: -t needs a target"
        target=$2
        shift 2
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
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --max-size)
        TPS_LOG_MAX=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "wait: unknown option: $arg"
        ;;
      *)
        tps_usage_die "wait: use -t TARGET (no positional target)"
        ;;
    esac
  done

  [ -n "$target" ] || tps_usage_die "wait: -t TARGET is required"
  case $timeout in
    ''|*[!0-9]*) tps_usage_die "wait: --timeout takes a number of seconds" ;;
  esac
  case $grace in
    ''|*[!0-9]*) tps_usage_die "wait: --grace takes a number of seconds" ;;
  esac
  case $poll in
    ''|*[!0-9.]*|*.*.*) tps_usage_die "wait: --poll takes a number of seconds" ;;
  esac

  tps_parse_target "$target" ||
    tps_usage_die "wait: -t requires session or session:window[.pane]"
  local session=$TPS_TARGET_SESSION kind=$TPS_TARGET_KIND id=""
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
        awk -F'|' -v w="$TPS_TARGET_WINDOW" '$1 == w || $3 == w { print $2; exit }')
      [ -n "$id" ] || tps_die 1 "wait: no such window: $target"
      ;;
    pane)
      win_part=$TPS_TARGET_WINDOW
      pane_part=$TPS_TARGET_PANE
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
# tps current-popup
# --------------------------------------------------------------------------
cmd_current_popup() {
  local quiet=0 arg
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        cat <<'EOF'
tps current-popup [-q]

Print the target shown by this client's popup: session, session:window,
or session:window.pane when a pane is zoomed. Prints nothing if no popup
is open.

  -q, --quiet  Exit 0 when a popup is open, 1 otherwise; no output.
EOF
        return 0
        ;;
      -q|--quiet)
        quiet=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      -*)
        tps_usage_die "current-popup: unknown option: $arg"
        ;;
      *)
        tps_usage_die "current-popup: unexpected argument: $arg"
        ;;
    esac
  done

  local shown
  shown=$(tps_popup_target)
  if [ "$quiet" -eq 1 ]; then
    [ -n "$shown" ]
    return $?
  fi
  if [ -n "$shown" ]; then
    printf '%s\n' "$shown"
  fi
  return 0
}

# --------------------------------------------------------------------------
# tps exec — run commands inside an existing session (simple path)
# --------------------------------------------------------------------------
# Full layout integration comes later via tmux-layout-dsl. For now exec is
# the former "run --session" path: require -t, reject --name/--no-keep.
cmd_exec() {
  local target="" size="" split=0 layout="" arg
  local -a cmds=()
  while [ $# -gt 0 ]; do
    arg=$1
    case $arg in
      -h|--help)
        cat <<'EOF'
tps exec -t TARGET [--size S] -- <cmd>...

Run commands inside an existing session or window. TARGET is required
(session or session:window). Without a window, a new window named run is
created. Commands run sequentially in one pane.

Multi-pane layouts will use --layout-file / --layout once the shared
layout DSL project is integrated.
EOF
        return 0
        ;;
      -t|--target)
        [ $# -ge 2 ] || tps_usage_die "exec: -t needs a target"
        target=$2
        shift 2
        ;;
      --size)
        [ $# -ge 2 ] || tps_usage_die "exec: --size needs a value"
        size=$2
        shift 2
        ;;
      --split)
        split=1
        shift
        ;;
      --layout)
        [ $# -ge 2 ] || tps_usage_die "exec: --layout needs a value"
        layout=$2
        shift 2
        ;;
      -q|--quiet)
        TPS_QUIET=1
        shift
        ;;
      --log)
        TPS_LOG=${2:-}
        shift 2
        ;;
      --)
        shift
        cmds=("$@")
        break
        ;;
      -*)
        tps_usage_die "exec: unknown option: $arg"
        ;;
      *)
        tps_usage_die "exec: put the commands after --"
        ;;
    esac
  done

  [ -n "$target" ] || tps_usage_die "exec: -t TARGET is required"
  [ ${#cmds[@]} -gt 0 ] || tps_usage_die "exec: give at least one command after --"
  tps_parse_target "$target" ||
    tps_usage_die "exec: -t requires session or session:window"
  [ "$TPS_TARGET_KIND" != pane ] ||
    tps_usage_die "exec: pane targets are not supported yet; use session or session:window"
  tps_session_exists "$TPS_TARGET_SESSION" ||
    tps_die 1 "exec: no such session: $TPS_TARGET_SESSION"

  # Delegate to the existing-session branch of run via synthesized flags.
  local -a run_args=(--session "$TPS_TARGET_SESSION")
  [ -n "$TPS_TARGET_WINDOW" ] && run_args+=(--window "$TPS_TARGET_WINDOW")
  [ -n "$size" ] && run_args+=(--size "$size")
  [ "$split" -eq 1 ] && run_args+=(--split)
  [ -n "$layout" ] && run_args+=(--layout "$layout")
  run_args+=(-- "${cmds[@]}")
  cmd_run "${run_args[@]}"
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
        -q|--quiet)
          TPS_QUIET=1
          shift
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
    exec) cmd_exec "${args[@]}" ;;
    close) cmd_close "${args[@]}" ;;
    flip) cmd_flip "${args[@]}" ;;
    list) cmd_list "${args[@]}" ;;
    status) cmd_status "${args[@]}" ;;
    wait) cmd_wait "${args[@]}" ;;
    current-popup) cmd_current_popup "${args[@]}" ;;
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
