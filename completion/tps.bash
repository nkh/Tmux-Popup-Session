# bash completion for tps.
#
# Load it in the current shell:
#   source completion/tps.bash
#
# Or install it with "make install" and start a new shell.
#
# Each command completes its own options and its own kind of argument:
#   popup, status   session names
#   close, wait     session, session:window and session:window.pane
#   flip            no argument
#   list            the -l and --long options
#   run             sessions for --session, windows for --window,
#                   layouts for --layout
#
# The completion reads the sessions from "tps list" and the windows and
# panes from tmux, so it also works with TPS_SOCKET and TPS_TMUX_BIN.

_tps_commands="popup run close flip list status wait"
_tps_layouts="even-horizontal even-vertical main-horizontal main-vertical tiled"

# tmux on the same server as tps.
_tps_tmux() {
  local bin=${TPS_TMUX_BIN:-tmux}
  local -a sock=()
  [ -n "${TPS_SOCKET:-}" ] && sock=(-L "$TPS_SOCKET")
  "$bin" ${sock[@]+"${sock[@]}"} "$@" 2>/dev/null
}

# Add every line of stdin that starts with $1 to COMPREPLY.
_tps_match() {
  local cur=$1 s
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    case $s in
      "$cur"*) COMPREPLY+=("$(printf '%q' "$s")") ;;
    esac
  done
}

# Session names, from "tps list" so that TPS_SOCKET and a wrapper agree.
_tps_sessions() {
  local bin=$1 cur=$2
  _tps_match "$cur" < <("$bin" list 2>/dev/null | awk 'NR > 1 { print $1 }')
}

# Window targets, "session:window". $2 limits them to one session.
_tps_windows() {
  local cur=$1 sess=${2:-}
  if [ -n "$sess" ]; then
    _tps_match "$cur" < <(_tps_tmux list-windows -t "$sess" \
      -F '#{session_name}:#{window_index}')
  else
    _tps_match "$cur" < <(_tps_tmux list-windows -a \
      -F '#{session_name}:#{window_index}')
  fi
}

# Pane targets, "session:window.pane". $2 limits them to one session.
_tps_panes() {
  local cur=$1 sess=${2:-}
  if [ -n "$sess" ]; then
    _tps_match "$cur" < <(_tps_tmux list-panes -s -t "$sess" \
      -F '#{session_name}:#{window_index}.#{pane_index}')
  else
    _tps_match "$cur" < <(_tps_tmux list-panes -a \
      -F '#{session_name}:#{window_index}.#{pane_index}')
  fi
}

# Everything "tps close" and "tps wait" take: sessions, windows and panes.
_tps_targets() {
  local bin=$1 cur=$2
  _tps_sessions "$bin" "$cur"
  _tps_windows "$cur"
  _tps_panes "$cur"
}

_tps() {
  local cur prev cmd="" w i skip=0 cmd_at=-1
  COMPREPLY=()
  cur=${COMP_WORDS[COMP_CWORD]}
  prev=${COMP_WORDS[COMP_CWORD-1]}

  # Find the command. The global options and their values come before it.
  for ((i = 1; i < COMP_CWORD; i++)); do
    w=${COMP_WORDS[i]}
    if [ "$skip" -eq 1 ]; then skip=0; continue; fi
    case $w in
      --) break ;;
      --log|--max-size) skip=1 ;;
      -*) ;;
      *)
        if [ -z "$cmd" ]; then
          cmd=$w
          cmd_at=$i
        fi
        ;;
    esac
  done

  if [ -z "$cmd" ]; then
    COMPREPLY=($(compgen -W "$_tps_commands --version --help --log --max-size" \
      -- "$cur"))
    return 0
  fi

  [ "$skip" -eq 1 ] && return 0

  # A value, not an option name.
  case $prev in
    --log)
      COMPREPLY=($(compgen -f -- "$cur"))
      return 0
      ;;
    --max-size|--size|--timeout|--grace|--poll|--name)
      return 0
      ;;
    --layout)
      COMPREPLY=($(compgen -W "$_tps_layouts" -- "$cur"))
      return 0
      ;;
    --session)
      _tps_sessions "${COMP_WORDS[0]}" "$cur"
      return 0
      ;;
    --window)
      # A window of the session that --session names, when there is one.
      local want="" j val=0
      for ((j = cmd_at + 1; j < COMP_CWORD; j++)); do
        w=${COMP_WORDS[j]}
        if [ "$val" -eq 1 ]; then
          val=0
          continue
        fi
        case $w in
          --session)
            want=${COMP_WORDS[j+1]:-}
            val=1
            ;;
          --window|--layout|--size|--timeout|--grace|--poll|--name|--log|--max-size)
            val=1
            ;;
        esac
      done
      _tps_windows "$cur" "$want"
      return 0
      ;;
  esac

  # Count the arguments of the command, so a second one is not offered.
  local pos=0 j val=0
  for ((j = cmd_at + 1; j < COMP_CWORD; j++)); do
    w=${COMP_WORDS[j]}
    if [ "$val" -eq 1 ]; then val=0; continue; fi
    case $w in
      --) return 0 ;;
      --session|--window|--layout|--size|--timeout|--grace|--poll|--name|--log|--max-size)
        val=1
        ;;
      -*) ;;
      *) pos=$((pos + 1)) ;;
    esac
  done

  local opts="" kind=""
  case $cmd in
    popup)
      opts="--window --size --log --max-size --help"
      kind=session
      ;;
    run)
      opts="--session --window --layout --split --size --no-keep --name --log --max-size --help"
      ;;
    close)
      opts="--save-size --kill --log --max-size --help"
      kind=target
      ;;
    flip)
      opts="--log --max-size --help"
      ;;
    list)
      opts="-l --long --log --max-size --help"
      ;;
    status)
      opts="--log --max-size --help"
      kind=session
      ;;
    wait)
      opts="--timeout --grace --poll --log --max-size --help"
      kind=target
      ;;
    *)
      return 0
      ;;
  esac

  if [[ $cur == -* ]]; then
    COMPREPLY=($(compgen -W "$opts" -- "$cur"))
    return 0
  fi

  # Options are still useful once the argument is there; a second argument
  # is not, because every command takes one.
  if [ "$pos" -gt 0 ]; then
    [ -z "$cur" ] && COMPREPLY=($(compgen -W "$opts" -- "$cur"))
    return 0
  fi

  case $kind in
    session) _tps_sessions "${COMP_WORDS[0]}" "$cur" ;;
    target) _tps_targets "${COMP_WORDS[0]}" "$cur" ;;
    *) [ -z "$cur" ] && COMPREPLY=($(compgen -W "$opts" -- "$cur")) ;;
  esac
}

complete -F _tps tps
