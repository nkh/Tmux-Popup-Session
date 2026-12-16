# bash completion for tps
#
#   source completion/tps.bash
#
# Completes subcommands, global and per-command options, and values for
# -t / --target (session, session:window, session:window.pane).
# Targets are never completed as positionals — only after -t / --target.

_tps_commands="popup run exec close flip list status wait current-popup"
_tps_layouts="even-horizontal even-vertical main-horizontal main-vertical tiled"

# Options that take a separate argument (skip the next word when scanning).
_tps_opt_takes_value() {
  case $1 in
    --log|--max-size|-t|--target|--size|--timeout|--grace|--poll|--name|--session|--window|--layout)
      return 0
      ;;
  esac
  return 1
}

_tps_tmux() {
  local bin=${TPS_TMUX_BIN:-tmux}
  local -a sock=()
  [ -n "${TPS_SOCKET:-}" ] && sock=(-L "$TPS_SOCKET")
  "$bin" ${sock[@]+"${sock[@]}"} "$@" 2>/dev/null
}

_tps_match() {
  local cur=$1 s
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    case $s in
      "$cur"*) COMPREPLY+=("$(printf '%q' "$s")") ;;
    esac
  done
}

# Session names from "tps list" (TSV: header then session in field 1).
_tps_sessions() {
  local bin=$1 cur=$2
  _tps_match "$cur" < <("$bin" list 2>/dev/null | awk -F'\t' 'NR > 1 && NF { print $1 }')
}

# session:index and session:name for windows.
_tps_windows() {
  local cur=$1 sess=${2:-}
  if [ -n "$sess" ]; then
    _tps_match "$cur" < <(
      _tps_tmux list-windows -t "$sess" -F '#{session_name}:#{window_index}'
      _tps_tmux list-windows -t "$sess" -F '#{session_name}:#{window_name}'
    )
  else
    _tps_match "$cur" < <(
      _tps_tmux list-windows -a -F '#{session_name}:#{window_index}'
      _tps_tmux list-windows -a -F '#{session_name}:#{window_name}'
    )
  fi
}

# session:window.pane targets.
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

# Progressive target completion after -t / --target.
_tps_targets() {
  local bin=$1 cur=$2
  case $cur in
    *:*.*|*:.%)
      _tps_panes "$cur"
      ;;
    *:*)
      local sess=${cur%%:*}
      _tps_windows "$cur" "$sess"
      _tps_panes "$cur" "$sess"
      ;;
    *)
      _tps_sessions "$bin" "$cur"
      # Also allow typing session:… in one go once the name is known.
      if [ -n "$cur" ]; then
        _tps_windows "$cur"
      fi
      ;;
  esac
}

_tps() {
  local cur prev cmd="" w i skip=0 cmd_at=-1
  COMPREPLY=()
  cur=${COMP_WORDS[COMP_CWORD]}
  prev=${COMP_WORDS[COMP_CWORD-1]}

  # Find the subcommand; skip global option values.
  for ((i = 1; i < COMP_CWORD; i++)); do
    w=${COMP_WORDS[i]}
    if [ "$skip" -eq 1 ]; then
      skip=0
      continue
    fi
    case $w in
      --) break ;;
      -q|--quiet|-h|--help|-V|--version) ;;
      -*)
        if _tps_opt_takes_value "$w"; then
          skip=1
        fi
        ;;
      *)
        if [ -z "$cmd" ]; then
          cmd=$w
          cmd_at=$i
        fi
        ;;
    esac
  done

  # No subcommand yet: complete commands and global options.
  if [ -z "$cmd" ]; then
    case $prev in
      --log)
        COMPREPLY=($(compgen -f -- "$cur"))
        return 0
        ;;
      --max-size)
        return 0
        ;;
    esac
    COMPREPLY=($(compgen -W "$_tps_commands -h --help -V --version --log --max-size -q --quiet" \
      -- "$cur"))
    return 0
  fi

  # Value of a global or command option that takes an argument.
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
    -t|--target)
      _tps_targets "${COMP_WORDS[0]}" "$cur"
      return 0
      ;;
    --session)
      # Legacy run path (still used by exec internally).
      _tps_sessions "${COMP_WORDS[0]}" "$cur"
      return 0
      ;;
    --window)
      local want="" j val=0
      for ((j = cmd_at + 1; j < COMP_CWORD; j++)); do
        w=${COMP_WORDS[j]}
        if [ "$val" -eq 1 ]; then
          val=0
          continue
        fi
        case $w in
          --session|-t|--target)
            want=${COMP_WORDS[j+1]:-}
            want=${want%%:*}
            val=1
            ;;
          *)
            if _tps_opt_takes_value "$w"; then
              val=1
            fi
            ;;
        esac
      done
      if [ -n "$want" ]; then
        _tps_match "$cur" < <(
          _tps_tmux list-windows -t "$want" -F '#{window_index}'
          _tps_tmux list-windows -t "$want" -F '#{window_name}'
        )
      else
        _tps_windows "$cur"
      fi
      return 0
      ;;
  esac

  # After --, nothing more to complete for run/exec.
  local j
  for ((j = cmd_at + 1; j < COMP_CWORD; j++)); do
    if [ "${COMP_WORDS[j]}" = "--" ]; then
      return 0
    fi
  done

  local opts=""
  case $cmd in
    popup)
      opts="-t --target --size -q --quiet --log --max-size -h --help"
      ;;
    run)
      opts="--name --size --split --layout --no-keep -q --quiet --log --max-size -h --help --"
      ;;
    exec)
      opts="-t --target --size --split --layout -q --quiet --log --max-size -h --help --"
      ;;
    close)
      opts="-t --target --save-size --kill --force -q --quiet --log --max-size -h --help"
      ;;
    flip)
      opts="-q --quiet --log --max-size -h --help"
      ;;
    list)
      opts="-l --long -q --quiet --log --max-size -h --help"
      ;;
    status)
      opts="-t --target -q --quiet --log --max-size -h --help"
      ;;
    wait)
      opts="-t --target --timeout --grace --poll -q --quiet --log --max-size -h --help"
      ;;
    current-popup)
      opts="-q --quiet --log -h --help"
      ;;
    *)
      return 0
      ;;
  esac

  # Typing a flag: complete options only (never bare session names).
  if [[ $cur == -* ]]; then
    COMPREPLY=($(compgen -W "$opts" -- "$cur"))
    return 0
  fi

  # Empty word: offer options (including -t). Do not invent positional targets.
  COMPREPLY=($(compgen -W "$opts" -- "$cur"))
  return 0
}

complete -F _tps tps
