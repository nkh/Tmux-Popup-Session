#!/usr/bin/env bash
# test/test.sh - tests for tps.
#
# The tests start a private tmux server, so your own sessions are not touched.
# Run them with "make test" or "bash test/test.sh".

set -u

HERE=$(cd "$(dirname "$0")" && pwd)
TPS=${TPS:-$HERE/../tps}
SOCK="tps-test-$$"
export TPS_SOCKET="$SOCK"
export TPS_CONFIG_DIR="$HERE/tmp-config"
unset TMUX || true

WORK=$(mktemp -d "${TMPDIR:-/tmp}/tps-test.XXXXXX") || exit 1
PASS=0
FAIL=0
FAILS=()

cleanup() {
  tmux -L "$SOCK" kill-server 2>/dev/null
  [ -n "${FAKE_POPUP_PID:-}" ] && kill "$FAKE_POPUP_PID" 2>/dev/null
  rm -rf "$WORK" "$TPS_CONFIG_DIR"
}
trap cleanup EXIT

tm() {
  tmux -L "$SOCK" "$@"
}

ok() {
  PASS=$((PASS + 1))
}

bad() {
  FAIL=$((FAIL + 1))
  FAILS+=("$1")
  printf 'not ok: %s\n' "$1"
}

is() {
  if [ "$2" = "$3" ]; then ok; else bad "$1 (want [$2], got [$3])"; fi
}

like() {
  case $3 in
    *"$2"*) ok ;;
    *) bad "$1 (want *$2*, got [$3])" ;;
  esac
}

unlike() {
  case $3 in
    *"$2"*) bad "$1 (must not hold [$2]: [$3])" ;;
    *) ok ;;
  esac
}

# Run tps and keep stdout, stderr and the exit code.
tps_run() {
  OUT=$("$TPS" "$@" 2>"$WORK/err")
  RC=$?
  ERR=$(cat "$WORK/err")
  : >"$WORK/err"
}

# Same, with TMUX set, so the popup code runs and fails on its own.
tps_run_client() {
  OUT=$(TMUX="x,1,0" "$TPS" "$@" 2>"$WORK/err")
  RC=$?
  ERR=$(cat "$WORK/err")
  : >"$WORK/err"
}

# A fake tmux that answers from FAKE_* variables. It tells the test which
# client and which session tps picks, and what it does with them, without a
# real popup: a popup needs a person at a terminal.
fake_tmux_setup() {
  FAKE="$WORK/fake-tmux2"
  FAKE_LOG="$WORK/fake-tmux2.log"
  cat >"$FAKE" <<'EOS'
#!/usr/bin/env bash
[ "$1" = "-L" ] && shift 2
printf '%s\n' "$*" >>"$FAKE_LOG"
case "$*" in
  *"display-message -p #{client_tty}"*) printf '%s\n' "${FAKE_TTY:-}" ;;
  *"display-message -p #{session_name}"*) printf '%s\n' "${FAKE_CURRENT:-}" ;;
  *"display-message -p -t "*" #{window_index}"*) printf '0\n' ;;
  *"has-session"*) : ;;
  *"list-sessions"*) printf '%s\n' ${FAKE_SESSIONS:-} ;;
  *"list-clients"*)
    [ -n "${FAKE_TTY:-}" ] && printf '%s %s\n' "$FAKE_TTY" "${FAKE_CURRENT:-}" ;;
  *"list-windows"*) printf '0\n' ;;
  *"@tum-popup-pid"*) printf '%s\n' "${FAKE_POPUP_PID:-}" ;;
  *"@tum-popup"*) printf '%s\n' "${FAKE_POPUP_TTY:-}" ;;
  *"show-options"*) : ;;
  *"display-popup"*) exit "${FAKE_POPUP_RC:-1}" ;;
  *) : ;;
esac
exit 0
EOS
  chmod +x "$FAKE"
  fake_reset
}

# The default answers of the fake tmux.
fake_reset() {
  FAKE_TTY=""
  FAKE_POPUP_TTY=""
  FAKE_POPUP_PID=""
  FAKE_CURRENT=alpha
  FAKE_SESSIONS="alpha beta"
  FAKE_POPUP_RC=1
  export FAKE_LOG FAKE_TTY FAKE_POPUP_TTY FAKE_POPUP_PID FAKE_CURRENT
  export FAKE_SESSIONS FAKE_POPUP_RC
  : >"$FAKE_LOG"
}

# A process whose command line holds "_popup-shell", to stand in for the
# popup process that tps looks for. It is the proof of a popup.
fake_popup_process() {
  printf '#!/bin/sh\nsleep 60\n' >"$WORK/_popup-shell"
  chmod +x "$WORK/_popup-shell"
  "$WORK/_popup-shell" &
  FAKE_POPUP_PID=$!
  export FAKE_POPUP_PID
}

# Run tps against the fake tmux, with TMUX set so the popup path runs.
fake_run() {
  : >"$FAKE_LOG"
  OUT=$(TMUX="x,1,0" TPS_TMUX_BIN="$FAKE" "$TPS" "$@" 2>"$WORK/err")
  RC=$?
  ERR=$(cat "$WORK/err")
  : >"$WORK/err"
}

# The @tum-* value of a session, unquoted.
opt() {
  tm show-options -qv -t "$1" "$2" 2>/dev/null
}

new_win() {  # new_win <session> <window> <command>
  if tm has-session -t "=$1" 2>/dev/null; then
    tm new-window -t "$1" -n "$2" "$3" 2>/dev/null
  else
    tm new-session -d -s "$1" -n "$2" "$3" 2>/dev/null
  fi
}

# --------------------------------------------------------------------------
setup() {
  tm kill-server 2>/dev/null
  tm -f /dev/null new-session -d -s alpha 'sleep 900'
  tm new-session -d -s beta 'sleep 900'
  tm new-window -t alpha -n build 'sleep 1; exit 7'
  tm new-window -t alpha -n slow 'sleep 60'
}

# --------------------------------------------------------------------------
group_version() {
  printf 'group: version and help\n'
  tps_run --version
  is "version code" 0 "$RC"
  like "version text" "tps 0.1.0" "$OUT"

  tps_run version
  is "version command code" 0 "$RC"

  tps_run -V
  like "short version" "tps " "$OUT"

  tps_run
  is "no argument code" 0 "$RC"
  like "no argument help" "Usage: tps" "$OUT"

  local c usage=$OUT
  for c in popup run close flip list status wait; do
    like "usage lists $c" "$c" "$usage"
    tps_run "$c" --help
    is "$c --help code" 0 "$RC"
    [ -n "$OUT" ] && ok || bad "$c --help has text"
  done

  # help is not a command any more: bare tps and --help print the usage.
  tps_run help
  is "help is not a command" 2 "$RC"
  like "help is not a command message" "no such command" "$ERR"
  tps_run help popup
  is "help with a name is not a command" 2 "$RC"

  tps_run menu
  is "menu is not a command" 2 "$RC"
  tps_run state alpha
  is "state is not a command" 2 "$RC"

  tps_run --help
  is "--help code" 0 "$RC"
  like "--help usage" "Usage: tps" "$OUT"

  tps_run nosuch
  is "nosuch code" 2 "$RC"
  like "nosuch message" "no such command" "$ERR"
  like "nosuch hint" "tps --help" "$ERR"

  tps_run -h
  is "-h code" 0 "$RC"
}

# --------------------------------------------------------------------------
group_list() {
  printf 'group: list\n'
  tps_run list
  is "list code" 0 "$RC"
  like "list header session" "SESSION" "$OUT"
  like "list header attached" "ATTACHED" "$OUT"
  like "list header age" "AGE" "$OUT"
  like "list header popup" "POPUP" "$OUT"
  like "list header last" "LAST" "$OUT"
  like "list alpha" "alpha" "$OUT"
  like "list beta" "beta" "$OUT"
  unlike "list has no header row for tps" "tps-run" "$OUT"
  is "list line count" 3 "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"

  local line
  line=$(printf '%s\n' "$OUT" | grep '^alpha ')
  like "list attached no" "no" "$line"
  like "list popup no" "no" "$line"
  like "list last empty" "-" "$line"

  tps_run list extra
  is "list extra code" 2 "$RC"

  # -l adds the @tum-* options under each session. It replaces "tps state".
  tm new-session -d -s stl 'sleep 900'
  tps_run list -l
  is "list long code" 0 "$RC"
  tm set-option -t stl @tum-size '80%x60%'
  tm set-option -t stl @tum-window 1
  tm set-option -t stl @tum-popped 1000
  tm set-option -t stl @other value
  tps_run list -l
  like "list long size" "  @tum-size=80%x60%" "$OUT"
  like "list long window" "  @tum-window=1" "$OUT"
  like "list long popped" "  @tum-popped=1000" "$OUT"
  unlike "list long no quotes" '"' "$OUT"
  unlike "list long no foreign option" "@other" "$OUT"
  is "list long options are sorted" "  @tum-popped=1000" \
    "$(printf '%s\n' "$OUT" | grep -A1 '^stl ' | tail -1)"

  tps_run list
  unlike "list short has no options" "@tum-size" "$OUT"

  tps_run list --long
  is "list long word code" 0 "$RC"
  like "list long word size" "  @tum-size=80%x60%" "$OUT"

  tps_run list stl
  is "list session argument code" 2 "$RC"

  tps_run list --bogus
  is "list bad option code" 2 "$RC"
  tm kill-session -t stl
}

# --------------------------------------------------------------------------
group_status() {
  printf 'group: status\n'
  tps_run status alpha
  is "status code" 0 "$RC"
  like "status header" "WIN  PANE  TARGET" "$OUT"
  like "status windows" "session: alpha (3 windows, 3 panes)" "$OUT"
  like "status target" "alpha:0.0" "$OUT"
  like "status command" "sleep" "$OUT"
  like "status active yes" "yes" "$OUT"
  unlike "status no error" "tps:" "$ERR"

  tps_run status nosuch
  is "status missing code" 1 "$RC"
  like "status missing message" "no such session" "$ERR"

  tps_run status
  is "status no session code" 0 "$RC"
  like "status no session name" "session: " "$OUT"

  tps_run status alpha extra
  is "status extra code" 2 "$RC"
}

# --------------------------------------------------------------------------
group_wait() {
  printf 'group: wait\n'
  new_win wt build2 'sleep 1; exit 7'
  tps_run wait wt:build2
  is "wait by name code" 7 "$RC"

  new_win w2 task5 'sleep 1; exit 5'
  tps_run wait "w2:$(tm display-message -p -t w2:task5 '#{window_index}')"
  is "wait by index code" 5 "$RC"

  new_win w3 ok0 'sleep 1; exit 0'
  tps_run wait w3:ok0 --poll 0.05
  is "wait zero code" 0 "$RC"

  # A pane target waits for that pane only, and gets its exit code.
  new_win wp pane4 'sleep 2; exit 4'
  tm split-window -h -t wp:pane4 'sleep 900'
  tps_run wait wp:pane4.0 --poll 0.05
  is "wait pane code" 4 "$RC"
  is "wait pane left the other pane" 1 \
    "$(tm list-panes -t wp:pane4 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"

  # A session target waits until the session is gone.
  tm new-session -d -s wsess 'sleep 1; exit 0'
  tps_run wait wsess --timeout 20 --poll 0.05
  is "wait session code" 0 "$RC"
  tm has-session -t wsess 2>/dev/null && bad "wait session left it" || ok

  new_win w4 long 'sleep 30'
  local start
  start=$(date +%s)
  tps_run wait w4:long --timeout 1 --grace 0
  is "wait timeout code" 124 "$RC"
  like "wait timeout message" "timeout" "$ERR"
  [ $(( $(date +%s) - start )) -le 20 ] && ok || bad "wait timeout took long"
  tm list-windows -t w4 2>/dev/null | grep -q long && bad "window not killed" || ok

  tm new-session -d -s wslow 'sleep 30'
  tps_run wait wslow --timeout 1 --grace 0 --poll 0.1
  is "wait session timeout code" 124 "$RC"
  tm has-session -t wslow 2>/dev/null && bad "wait session timeout left it" || ok

  tps_run wait alpha:nosuch
  is "wait missing window code" 1 "$RC"
  like "wait missing window message" "no such window" "$ERR"

  tps_run wait alpha:0.9
  is "wait missing pane code" 1 "$RC"
  like "wait missing pane message" "no such pane" "$ERR"

  tps_run wait nosuch:0
  is "wait missing session code" 1 "$RC"
  like "wait missing session message" "no such session" "$ERR"

  tps_run wait alpha:0 --timeout xx
  is "wait bad timeout code" 2 "$RC"

  tps_run wait alpha:0 --grace yy
  is "wait bad grace code" 2 "$RC"

  tps_run wait alpha:0 --poll zz
  is "wait bad poll code" 2 "$RC"

  tps_run wait
  is "wait no target code" 2 "$RC"

  tps_run wait alpha:0 --bogus
  is "wait bad option code" 2 "$RC"

  new_win w5 twowin 'sleep 1; exit 3'
  tm new-window -t w5 -n extra 'sleep 900'
  tps_run wait w5:twowin
  is "wait with another window" 3 "$RC"
}

# --------------------------------------------------------------------------
group_popup() {
  printf 'group: popup\n'
  tps_run popup alpha
  is "popup without client code" 1 "$RC"
  like "popup without client message" "not inside tmux" "$ERR"

  tps_run popup nosuch
  is "popup missing session code" 1 "$RC"
  like "popup missing message" "no such session" "$ERR"

  tps_run_client popup alpha
  is "popup no client code" 1 "$RC"
  like "popup no client message" "did not open" "$ERR"

  tps_run_client popup alpha --size 100x20
  is "popup size code" 1 "$RC"
  is "popup last size" "100x20" "$(opt alpha @tum-last)"
  is "popup default size saved" "90%x90%" "$(opt alpha @tum-size)"

  tps_run_client popup alpha --size full
  is "popup full last" "100%x100%" "$(opt alpha @tum-last)"

  tps_run_client popup alpha --size 80%x60%
  is "popup percent last" "80%x60%" "$(opt alpha @tum-last)"

  tps_run_client popup alpha
  is "popup from option size" "90%x90%" "$(opt alpha @tum-last)"

  tm set-option -t alpha @tum-size 70%x50%
  tps_run_client popup alpha
  is "popup session size" "70%x50%" "$(opt alpha @tum-last)"

  case $(opt alpha @tum-popped) in
    ''|*[!0-9]*) bad "popup saved a time" ;;
    *) ok ;;
  esac

  tps_run_client popup alpha --window 0
  is "popup window code" 1 "$RC"
  is "popup window saved" "0" "$(opt alpha @tum-window)"

  tps_run_client popup alpha --window 9
  is "popup bad window code" 1 "$RC"
  like "popup bad window message" "no such window" "$ERR"

  tps_run_client popup alpha --size zz
  is "popup bad size code" 2 "$RC"
  like "popup bad size message" "bad size" "$ERR"

  tps_run_client popup alpha --bogus
  is "popup bad option code" 2 "$RC"

  tps_run_client popup alpha --size
  is "popup size without value" 2 "$RC"

  tps_run_client popup alpha beta
  is "popup two sessions code" 2 "$RC"

  tps_run_client popup nosuch --size zz
  is "popup session first" 1 "$RC"

  # Which session does "tps popup" take when you name none?
  fake_tmux_setup
  FAKE_TTY=/dev/pts/5 FAKE_CURRENT=alpha FAKE_SESSIONS="alpha beta"
  fake_run popup
  is "popup other session code" 1 "$RC"
  like "popup picks the other session" "tps: beta" "$(cat "$FAKE_LOG")"
  unlike "popup never picks the current session" "tps: alpha" "$(cat "$FAKE_LOG")"

  fake_reset
  FAKE_TTY=/dev/pts/5 FAKE_SESSIONS="alpha"
  fake_run popup
  is "popup no other session code" 1 "$RC"
  like "popup no other session message" "no other session" "$ERR"

  # Several sessions open a menu. A menu item is a tmux command, so each
  # item runs the shell through run-shell and quotes the session name.
  fake_reset
  FAKE_TTY=/dev/pts/5 FAKE_SESSIONS="alpha beta gamma"
  fake_run popup
  is "popup many sessions code" 0 "$RC"
  like "popup many sessions opens the menu" "display-menu" "$(cat "$FAKE_LOG")"
  like "popup menu item is a tmux command" "run-shell" "$(cat "$FAKE_LOG")"
  like "popup menu item quotes the session" "popup 'beta'" "$(cat "$FAKE_LOG")"
  unlike "popup menu skips the current session" "popup 'alpha'" "$(cat "$FAKE_LOG")"

  fake_reset
  fake_popup_process
  FAKE_TTY=/dev/pts/5 FAKE_POPUP_TTY=/dev/pts/5
  FAKE_CURRENT=alpha FAKE_SESSIONS="alpha beta"
  fake_run popup
  is "popup inside popup code" 1 "$RC"
  like "popup inside popup message" "a popup is open here" "$ERR"
  kill "$FAKE_POPUP_PID" 2>/dev/null
  FAKE_POPUP_PID=""

  # Without a client, tps cannot tell which session you see. It must not
  # guess: that guess once put the session you work in into the popup.
  fake_reset
  FAKE_CURRENT=alpha FAKE_SESSIONS="alpha beta"
  fake_run popup
  is "popup without a client code" 1 "$RC"
  like "popup without a client message" "no client here" "$ERR"
  unlike "popup without a client opens nothing" "display-popup" "$(cat "$FAKE_LOG")"

  fake_reset
  FAKE_TTY=/dev/pts/5 FAKE_SESSIONS="alpha beta"
  fake_run popup --window 0
  is "popup window without session code" 2 "$RC"
  like "popup window without session message" "needs a session" "$ERR"
}

# --------------------------------------------------------------------------
group_run() {
  printf 'group: run\n'
  tps_run run -- 'true'
  is "run without client code" 1 "$RC"
  like "run without client message" "not inside tmux" "$ERR"

  tps_run_client run
  is "run no command code" 2 "$RC"
  like "run no command message" "after --" "$ERR"

  tps_run_client run 'echo hi'
  is "run no arrow code" 2 "$RC"

  tps_run_client run --size zz -- 'true'
  is "run bad size code" 2 "$RC"
  like "run bad size message" "bad size" "$ERR"

  tps_run_client run --name 'a:b' -- 'true'
  is "run bad name code" 2 "$RC"

  tps_run_client run --name rnov -- 'sleep 5'
  is "run popup fail code" 1 "$RC"
  like "run popup fail message" "did not open" "$ERR"
  tm has-session -t rnov 2>/dev/null && ok || bad "run kept the session"
  is "run keep option" "on" "$(opt rnov @tum-keep)"
  is "run panes" 1 \
    "$(tm list-panes -t rnov -F '#{pane_index}' 2>/dev/null | wc -l | tr -d ' ')"
  tm kill-session -t rnov

  tps_run_client run --name rdup -- 'sleep 5'
  tps_run_client run --name rdup -- 'sleep 5'
  is "run duplicate name code" 1 "$RC"
  like "run duplicate message" "already has the name" "$ERR"
  tm kill-session -t rdup

  tps_run_client run --name rsplit --split -- 'sleep 5' 'sleep 5'
  is "run split code" 1 "$RC"
  is "run split panes" 2 \
    "$(tm list-panes -t rsplit -F '#{pane_index}' 2>/dev/null | wc -l | tr -d ' ')"
  is "run split commands" "sleep 5 sleep 5" "$(opt rsplit @tum-cmd)"
  tm kill-session -t rsplit

  tps_run_client run --name rnok --no-keep -- 'sleep 5'
  is "run no keep code" 1 "$RC"
  tm has-session -t rnok 2>/dev/null && bad "run no keep left the session" || ok

  # --session adds to a session that is already there. The popup fails
  # without a client, but the window and the panes are made first.
  tm new-session -d -s rex 'sleep 900'
  tps_run_client run --session rex -- 'sleep 30'
  is "run session popup fail code" 1 "$RC"
  is "run session windows" 2 \
    "$(tm list-windows -t rex -F '#{window_index}' 2>/dev/null | wc -l | tr -d ' ')"
  is "run session window name" "run" \
    "$(tm list-windows -t rex -F '#{window_name}' 2>/dev/null | tail -1)"
  is "run session one pane" 1 \
    "$(tm list-panes -t rex:1 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"
  is "run session leaves no option" "" "$(opt rex @tum-keep)"

  # --split makes a new window of the session with one pane per command.
  tps_run_client run --session rex --split -- 'sleep 30' 'sleep 30'
  is "run session split windows" 3 \
    "$(tm list-windows -t rex -F '#{window_index}' 2>/dev/null | wc -l | tr -d ' ')"
  is "run session split panes" 2 \
    "$(tm list-panes -t rex:2 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"

  # --window puts the panes into an existing window, with or without
  # --split: a window gets one pane for each command.
  tps_run_client run --session rex --window 0 -- 'sleep 30' 'sleep 30'
  is "run window split panes" 3 \
    "$(tm list-panes -t rex:0 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"

  # --layout arranges those panes. main-vertical gives pane 0 the width.
  tps_run_client run --session rex --window 0 --layout main-vertical \
    -- 'sleep 30' 'sleep 30'
  is "run layout popup fail code" 1 "$RC"
  local w0 w1
  w0=$(tm display-message -p -t rex:0.0 '#{pane_width}' 2>/dev/null)
  w1=$(tm display-message -p -t rex:0.1 '#{pane_width}' 2>/dev/null)
  [ -n "$w0" ] && [ -n "$w1" ] && [ "$w0" -gt "$w1" ] && ok ||
    bad "run layout main-vertical (widths $w0/$w1)"

  tps_run_client run --layout bogus -- 'true'
  is "run bad layout code" 2 "$RC"
  like "run bad layout message" "bad layout" "$ERR"

  tps_run_client run --session nosuch -- 'true'
  is "run session missing code" 1 "$RC"
  like "run session missing message" "no such session" "$ERR"

  tps_run_client run --session alpha --window 9 -- 'true'
  is "run session bad window code" 1 "$RC"
  like "run session bad window message" "no such window" "$ERR"

  tps_run_client run --session rex --name rex2 -- 'true'
  is "run session and name code" 2 "$RC"

  tps_run_client run --session rex --no-keep -- 'true'
  is "run session and no keep code" 2 "$RC"
  tm kill-session -t rex 2>/dev/null
}

# --------------------------------------------------------------------------
group_close() {
  printf 'group: close\n'
  tps_run close
  is "close without client code" 1 "$RC"
  like "close without client message" "not inside tmux" "$ERR"

  tm set-option -t alpha @tum-last 60%x40%
  tps_run_client close --save-size alpha
  is "close save code" 0 "$RC"
  is "close saved size" "60%x40%" "$(opt alpha @tum-size)"

  tps_run_client close --save-size beta
  is "close save without last code" 0 "$RC"
  like "close save warning" "no popup size" "$ERR"

  tm new-session -d -s gone 'sleep 900'
  tps_run_client close --kill gone
  is "close kill code" 0 "$RC"
  tm has-session -t gone 2>/dev/null && bad "close kill left the session" || ok

  tps_run_client close --kill nosuch
  is "close kill missing code" 1 "$RC"
  like "close kill missing message" "no such session" "$ERR"

  # A window target closes that window; a pane target closes that pane.
  # The names work as well as the indexes.
  tm new-session -d -s ct 'sleep 900'
  tm new-window -t ct -n w2 'sleep 900'
  tm split-window -h -t ct:w2 'sleep 900'
  is "close pane setup" 2 \
    "$(tm list-panes -t ct:w2 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"
  tps_run_client close 'ct:w2.1'
  is "close pane code" 0 "$RC"
  is "close pane left one" 1 \
    "$(tm list-panes -t ct:w2 -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')"

  tps_run_client close 'ct:w2'
  is "close window code" 0 "$RC"
  tm list-windows -t ct -F '#{window_name}' 2>/dev/null | grep -qx w2 &&
    bad "close window left it" || ok

  tps_run_client close 'ct:9'
  is "close missing window code" 1 "$RC"
  like "close missing window message" "no such window" "$ERR"

  tps_run_client close 'ct'
  is "close session without kill code" 0 "$RC"
  tm has-session -t ct 2>/dev/null && ok ||
    bad "close session without kill kept it"

  tps_run_client close --kill 'ct'
  is "close session kill code" 0 "$RC"
  tm has-session -t ct 2>/dev/null && bad "close session kill left it" || ok

  tps_run_client close --bogus
  is "close bad option code" 2 "$RC"

  # Inside a popup, the popup belongs to another client: tps must detach the
  # client of the popup, not call "display-popup -C" on its own client.
  fake_tmux_setup
  fake_popup_process
  FAKE_TTY=/dev/pts/9 FAKE_POPUP_TTY=/dev/pts/9 FAKE_CURRENT=alpha
  fake_run close
  is "close inside popup code" 0 "$RC"
  like "close inside popup detaches its client" "detach-client -t /dev/pts/9" \
    "$(cat "$FAKE_LOG")"
  unlike "close inside popup skips display-popup -C" "display-popup -C" \
    "$(cat "$FAKE_LOG")"
  kill "$FAKE_POPUP_PID" 2>/dev/null

  fake_popup_process
  FAKE_TTY=/dev/pts/9 FAKE_POPUP_TTY=/dev/pts/9 FAKE_CURRENT=alpha
  fake_run close --kill
  like "close --kill inside popup kills the session" "kill-session -t =alpha" \
    "$(cat "$FAKE_LOG")"
  kill "$FAKE_POPUP_PID" 2>/dev/null

  fake_reset
  FAKE_CURRENT=alpha
  fake_run close --kill
  is "close --kill without a popup code" 1 "$RC"
  like "close --kill without a popup message" "needs a session" "$ERR"
  unlike "close --kill without a popup kills nothing" "kill-session" \
    "$(cat "$FAKE_LOG")"

  # A leftover @tum-popup from an old version names this very client. It is
  # not a popup: there is no live _popup-shell process. --kill must not run.
  fake_reset
  FAKE_TTY=/dev/pts/5 FAKE_POPUP_TTY=/dev/pts/5 FAKE_CURRENT=alpha
  fake_run close --kill
  is "close stale popup option code" 1 "$RC"
  like "close stale popup option message" "needs a session" "$ERR"
  unlike "close stale popup option kills nothing" "kill-session" \
    "$(cat "$FAKE_LOG")"
}

# --------------------------------------------------------------------------
group_flip() {
  printf 'group: flip\n'
  tps_run flip
  is "flip without client code" 1 "$RC"
  like "flip without client message" "not inside tmux" "$ERR"

  tps_run_client flip
  is "flip without a run session code" 1 "$RC"
  like "flip without a run session message" "no run session" "$ERR"

  # tps run leaves its session when the popup fails, so flip has a session
  # to show. The popup fails here, but the options prove which session it
  # picked.
  tps_run_client run --name fnov -- 'sleep 5'
  is "flip setup code" 1 "$RC"
  tps_run_client flip
  is "flip popup fail code" 1 "$RC"
  like "flip popup fail message" "did not open" "$ERR"
  case $(opt fnov @tum-popped) in
    ''|*[!0-9]*) bad "flip picked the run session" ;;
    *) ok ;;
  esac
  is "flip session size" "90%x90%" "$(opt fnov @tum-size)"

  tm kill-session -t fnov
  tps_run_client flip
  is "flip without a run session after a kill code" 1 "$RC"

  # Inside a popup, flip closes it, as "tps close" does.
  fake_tmux_setup
  fake_popup_process
  FAKE_TTY=/dev/pts/9 FAKE_POPUP_TTY=/dev/pts/9 FAKE_CURRENT=alpha
  fake_run flip
  is "flip inside popup code" 0 "$RC"
  like "flip inside popup closes it" "detach-client -t /dev/pts/9" \
    "$(cat "$FAKE_LOG")"
  kill "$FAKE_POPUP_PID" 2>/dev/null
  fake_reset
}

# --------------------------------------------------------------------------
group_log() {
  printf 'group: log\n'
  local f="$WORK/l1"
  tps_run --log "$f" list
  is "log before command code" 0 "$RC"
  [ -f "$f" ] && ok || bad "log before command file"
  like "log before command text" "list:" "$(cat "$f" 2>/dev/null)"

  local g="$WORK/l2"
  tps_run list --log "$g"
  [ -f "$g" ] && ok || bad "log after command file"

  local h="$WORK/l3"
  tps_run --log "$h" status alpha
  like "log status" "status: session=alpha" "$(cat "$h" 2>/dev/null)"

  local i="$WORK/l4"
  tm set-option -t beta @tum-log "$WORK/l5"
  tps_run status beta
  is "log from option code" 0 "$RC"
  [ -f "$WORK/l5" ] && ok || bad "session option log file"

  local big="$WORK/l6"
  printf '%0400d\n' 0 >"$big"
  local before after
  before=$(wc -c <"$big" | tr -d ' ')
  tps_run --log "$big" --max-size 10 list
  after=$(wc -c <"$big" | tr -d ' ')
  is "log max size stops writing" "$before" "$after"

  tps_run --log "$WORK/dir/l7" list
  is "log makes the directory" 0 "$RC"
  [ -f "$WORK/dir/l7" ] && ok || bad "log directory file"
}

# --------------------------------------------------------------------------
group_config() {
  printf 'group: config\n'
  mkdir -p "$TPS_CONFIG_DIR"
  printf '# test config\nsize = 55%%x45%%\nlog = %s\n' "$WORK/cfg.log" \
    >"$TPS_CONFIG_DIR/config"
  # An option of the session beats the config file, so drop the one that
  # the close checks saved on alpha.
  tm set-option -qu -t alpha @tum-size

  tps_run_client popup alpha
  is "config size used" "55%x45%" "$(opt alpha @tum-last)"

  tps_run list
  [ -f "$WORK/cfg.log" ] && ok || bad "config log file"
  like "config log text" "list:" "$(cat "$WORK/cfg.log" 2>/dev/null)"

  tps_run_client popup alpha --size 30x20
  is "flag beats config" "30x20" "$(opt alpha @tum-last)"

  rm -rf "$TPS_CONFIG_DIR"
}

# --------------------------------------------------------------------------
group_completion() {
  printf 'group: completion\n'
  # shellcheck disable=SC1090
  source "$HERE/../completion/tps.bash"

  comp() {
    COMP_WORDS=("$@")
    COMP_CWORD=$(( ${#COMP_WORDS[@]} - 1 ))
    _tps
  }

  comp "$TPS" ""
  like "completion lists commands" "popup" "${COMPREPLY[*]}"
  like "completion lists version" "--version" "${COMPREPLY[*]}"
  like "completion lists list" "list" "${COMPREPLY[*]}"
  unlike "completion has no menu" "menu" "${COMPREPLY[*]}"
  unlike "completion has no state" "state" "${COMPREPLY[*]}"
  unlike "completion has no help command" " help" " ${COMPREPLY[*]}"

  comp "$TPS" "po"
  is "completion finishes one command" "popup" "${COMPREPLY[*]}"

  comp "$TPS" list ""
  like "completion list offers options" "--long" "${COMPREPLY[*]}"

  comp "$TPS" flip ""
  like "completion flip offers options" "--help" "${COMPREPLY[*]}"
  comp "$TPS" fl
  is "completion finishes flip" "flip" "${COMPREPLY[*]}"
  comp "$TPS" list -
  like "completion list has -l" "-l" "${COMPREPLY[*]}"
  like "completion list has --long" "--long" "${COMPREPLY[*]}"

  comp "$TPS" popup ""
  like "completion session for popup" "alpha" "${COMPREPLY[*]}"
  like "completion second session for popup" "beta" "${COMPREPLY[*]}"

  comp "$TPS" popup --
  like "completion popup size option" "--size" "${COMPREPLY[*]}"
  like "completion popup window option" "--window" "${COMPREPLY[*]}"

  comp "$TPS" popup --window ""
  like "completion window target" "alpha:" "${COMPREPLY[*]}"

  comp "$TPS" popup --size ""
  is "completion size has no list" "" "${COMPREPLY[*]}"

  comp "$TPS" run ""
  like "completion run split" "--split" "${COMPREPLY[*]}"

  comp "$TPS" wait ""
  like "completion wait offers a session" "alpha" "${COMPREPLY[*]}"
  like "completion wait offers a window" "alpha:0" "${COMPREPLY[*]}"
  like "completion wait offers a pane" "alpha:0.0" "${COMPREPLY[*]}"
  comp "$TPS" wait --
  like "completion wait has --poll" "--poll" "${COMPREPLY[*]}"
  like "completion wait has --grace" "--grace" "${COMPREPLY[*]}"
  unlike "completion wait has no --kill" "--kill" "${COMPREPLY[*]}"
  comp "$TPS" wait --poll ""
  is "completion poll has no list" "" "${COMPREPLY[*]}"

  comp "$TPS" status ""
  like "completion session for status" "beta" "${COMPREPLY[*]}"
  unlike "completion status offers no window" "alpha:0" "${COMPREPLY[*]}"

  comp "$TPS" close ""
  like "completion close offers a session" "alpha" "${COMPREPLY[*]}"
  like "completion close offers a window" "alpha:0" "${COMPREPLY[*]}"
  like "completion close offers a pane" "alpha:0.0" "${COMPREPLY[*]}"

  # Each command has its own options. This is the check that they are not
  # all the same list.
  comp "$TPS" close --
  like "completion close has --kill" "--kill" "${COMPREPLY[*]}"
  like "completion close has --save-size" "--save-size" "${COMPREPLY[*]}"
  unlike "completion close has no --window" "--window" "${COMPREPLY[*]}"
  unlike "completion close has no --split" "--split" "${COMPREPLY[*]}"

  comp "$TPS" popup --
  like "completion popup has --window" "--window" "${COMPREPLY[*]}"
  unlike "completion popup has no --kill" "--kill" "${COMPREPLY[*]}"

  comp "$TPS" run --
  like "completion run has --session" "--session" "${COMPREPLY[*]}"
  like "completion run has --split" "--split" "${COMPREPLY[*]}"
  like "completion run has --layout" "--layout" "${COMPREPLY[*]}"
  unlike "completion run has no --kill" "--kill" "${COMPREPLY[*]}"

  comp "$TPS" run --session ""
  like "completion run offers sessions for --session" "beta" "${COMPREPLY[*]}"

  comp "$TPS" run --layout ""
  like "completion run offers layouts" "main-vertical" "${COMPREPLY[*]}"
  like "completion run offers tiled" "tiled" "${COMPREPLY[*]}"

  # One argument only: no second session after the first.
  comp "$TPS" popup alpha ""
  unlike "completion no second session" "beta" "${COMPREPLY[*]}"
  like "completion second word offers options" "--size" "${COMPREPLY[*]}"

  comp "$TPS" nos
  is "completion no unknown command" "" "${COMPREPLY[*]}"

  comp "$TPS" run -- ""
  is "completion stops after double dash" "" "${COMPREPLY[*]}"
}

# --------------------------------------------------------------------------
main() {
  local groups=${1:-all}
  setup

  local g
  for g in version list status wait popup run close flip log config completion; do
    if [ "$groups" = all ] || [ "$groups" = "$g" ]; then
      "group_$g"
    fi
  done

  if [ "$FAIL" -gt 0 ]; then
    printf '\n%s failed, %s passed\n' "$FAIL" "$PASS"
    printf 'failed checks:\n'
    printf '  %s\n' "${FAILS[@]}"
    return 1
  fi
  printf '\nok %s/%s\n' "$PASS" "$((PASS + FAIL))"
  return 0
}

main "$@"
