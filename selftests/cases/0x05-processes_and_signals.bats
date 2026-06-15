#!/usr/bin/env bats
# selftests/cases/0x05-processes_and_signals.bats
# LIVE-only regression cases for 0x05-processes_and_signals. Every script here
# runs an infinite loop and/or touches /var/run, so all cases are gated on
# SELFTEST_LIVE=1 plus the relevant capabilities:
#   - require_cap signals = Linux + pgrep/pkill (signal semantics reliable)
#   - require_cap root     = needed for /var/run/*.pid
# Loop scripts are launched in the BACKGROUND (run_script would hang on them);
# their PIDs are tracked so teardown always reaps them. Async effects are
# checked with a bounded poll (_wait_until) instead of fixed sleeps, so the
# timing-sensitive assertions stay deterministic. Scripts run as black boxes.

load '../lib/harness'
load '../lib/assert'

setup() {
  make_sandbox
  S05="$SELFTEST_REPO_ROOT/0x05-processes_and_signals"
  LAUNCH_OUT="$SBX_META/launch.out"; : > "$LAUNCH_OUT"
  LAUNCH_PID=""
}
teardown() { selftest_teardown; }

# Poll <cmd...> every 0.1s up to <timeout_s>; succeed as soon as it returns 0.
_wait_until() { # <timeout_s> <cmd...>
  local t="$1"; shift
  local n=$(( t * 10 )) i=0
  while [ "$i" -lt "$n" ]; do "$@" && return 0; sleep 0.1; i=$(( i + 1 )); done
  return 1
}
_alive()    { kill -0 "$1" 2>/dev/null; }
_dead()     { ! kill -0 "$1" 2>/dev/null; }
_grep_out() { grep -q -- "$1" "$LAUNCH_OUT" 2>/dev/null; }

# Launch a loop script in the background; capture stdout/stderr; track its PID.
_launch_bg() { bash "$1" >"$LAUNCH_OUT" 2>&1 & LAUNCH_PID=$!; track_pid "$LAUNCH_PID"; }

# ===========================================================================
# Signal-trap loops (no root needed; SKIP[CAP:signals] off-Linux)
# ===========================================================================

# --- 4-to_infinity_and_beyond : plain loop, no trap -----------------------
@test "0x05/4 live: loop prints, then a plain SIGTERM kills it (no trap)" {
  require_live
  require_cap signals
  _launch_bg "$S05/4-to_infinity_and_beyond"
  _wait_until 5 _grep_out "To infinity and beyond" \
    || _fail "4 startup" "stdout has 'To infinity and beyond'" "$(_oneline "$LAUNCH_OUT")"
  kill -TERM "$LAUNCH_PID" 2>/dev/null
  _wait_until 5 _dead "$LAUNCH_PID" \
    || _fail "4 SIGTERM" "process exits on SIGTERM (default disposition, no trap)" "still alive"
}

# --- 5-kill_me_now : kill "$(pgrep -f 4-to_infinity_and_beyond)" -----------
@test "0x05/5 live: kills a running 4-to_infinity_and_beyond by name" {
  require_live
  require_cap signals
  _launch_bg "$S05/4-to_infinity_and_beyond"
  _wait_until 5 _grep_out "To infinity and beyond" \
    || _fail "4 startup" "4 is running" "$(_oneline "$LAUNCH_OUT")"
  run_script "$S05/5-kill_me_now" "$SBX_WORK"
  _wait_until 5 _dead "$LAUNCH_PID" \
    || _fail "5 kill" "4 is killed by 5-kill_me_now (pgrep -f match)" "still alive"
}

# --- 7-highlander : traps SIGTERM, prints, and SURVIVES (flagship) --------
@test "0x05/7 live FLAGSHIP: trapped SIGTERM is ignored, process survives" {
  require_live
  require_cap signals
  _launch_bg "$S05/7-highlander"
  _wait_until 5 _grep_out "To infinity and beyond" \
    || _fail "7 startup" "7 is running" "$(_oneline "$LAUNCH_OUT")"
  kill -TERM "$LAUNCH_PID" 2>/dev/null
  _wait_until 5 _grep_out "I am invincible" \
    || _fail "7 trap" "stdout has 'I am invincible!!!'" "$(_oneline "$LAUNCH_OUT")"
  # The whole point of highlander: SIGTERM must NOT end it.
  _alive "$LAUNCH_PID" \
    || _fail "7 survives" "process still alive after SIGTERM (trap absorbs it)" "process died"
  kill -KILL "$LAUNCH_PID" 2>/dev/null   # only SIGKILL stops it; teardown also reaps
}

# ===========================================================================
# /var/run pidfile lifecycles (need root; SKIP[PREREQ:root] otherwise)
# ===========================================================================

# --- 100-process_and_pid_file : write pidfile, SIGTERM cleans up + exits ---
@test "0x05/100 live: writes /var/run pidfile; SIGTERM removes it and exits" {
  require_live
  require_cap signals
  require_cap root
  own_abs /var/run/holbertonscript.pid
  _launch_bg "$S05/100-process_and_pid_file"
  _wait_until 5 test -f /var/run/holbertonscript.pid \
    || _fail "100 pidfile" "/var/run/holbertonscript.pid created" "missing"
  # `echo $$` inside the script == the backgrounded PID we launched.
  assert_file_contains /var/run/holbertonscript.pid "^${LAUNCH_PID}\$" "pidfile holds the script PID"
  _grep_out "To infinity and beyond" \
    || _fail "100 loop" "loop printed its line" "$(_oneline "$LAUNCH_OUT")"
  kill -TERM "$LAUNCH_PID" 2>/dev/null
  _wait_until 5 _dead "$LAUNCH_PID" \
    || _fail "100 SIGTERM" "process exits on trapped SIGTERM" "still alive"
  _wait_until 3 test ! -f /var/run/holbertonscript.pid \
    || _fail "100 cleanup" "pidfile removed on exit (rmfile_n_exit)" "pidfile still present"
  _grep_out "I hate the kill command" \
    || _fail "100 message" "SIGTERM handler message printed" "$(_oneline "$LAUNCH_OUT")"
}

# --- 101-manage_my_process : start/stop lifecycle (uses ./manage_my_process)
@test "0x05/101 live: start creates pidfile + grows /tmp/my_process; stop cleans up" {
  require_live
  require_cap signals
  require_cap root
  own_abs /var/run/my_process.pid
  own_abs /tmp/my_process
  # 101 invokes `./manage_my_process`, so it must run from the exercise dir.
  ( cd "$S05" && bash 101-manage_my_process start ) >"$LAUNCH_OUT" 2>&1
  _wait_until 5 test -f /var/run/my_process.pid \
    || _fail "101 start" "pidfile /var/run/my_process.pid created" "missing"
  # Track the backgrounded helper so teardown reaps it even if `stop` fails.
  local hp; hp="$(cat /var/run/my_process.pid 2>/dev/null)"
  [ -n "$hp" ] && track_pid "$hp"
  _wait_until 5 test -f /tmp/my_process \
    || _fail "101 helper" "/tmp/my_process created by helper loop" "missing"
  grep -q "manage_my_process started" "$LAUNCH_OUT" \
    || _fail "101 start msg" "'manage_my_process started' printed" "$(_oneline "$LAUNCH_OUT")"
  # stop
  ( cd "$S05" && bash 101-manage_my_process stop ) >"$LAUNCH_OUT" 2>&1
  _wait_until 5 test ! -f /var/run/my_process.pid \
    || _fail "101 stop" "pidfile removed by stop" "still present"
  if [ -n "$hp" ]; then
    _wait_until 5 _dead "$hp" \
      || _fail "101 stop" "helper killed by pkill" "still alive"
  fi
  grep -q "manage_my_process stopped" "$LAUNCH_OUT" \
    || _fail "101 stop msg" "'manage_my_process stopped' printed" "$(_oneline "$LAUNCH_OUT")"
}

# --- 101 stop-when-not-running : pkill finds nothing + rm of missing pidfile
@test "0x05/101 live: stop with nothing running -> pkill/rm error (pinned)" {
  require_live
  require_cap signals
  require_cap root
  own_abs /var/run/my_process.pid
  # Classic 'looks like a bug' rerun: nothing is running and no pidfile exists,
  # so pkill exits 1 and `rm` of the absent pidfile errors. Not a script bug --
  # it is CONSUMED/IDLE state. Pin the nonzero exit + the rm error message.
  local rc
  if ( cd "$S05" && bash 101-manage_my_process stop ) >"$LAUNCH_OUT" 2>&1; then rc=0; else rc=$?; fi
  [ "$rc" != 0 ] \
    || _fail "101 stop-idle" "nonzero exit (pkill/rm fail with nothing to stop)" "exit 0"
  grep -Eq "No such file|cannot remove" "$LAUNCH_OUT" \
    || _fail "101 stop-idle" "rm reports the missing pidfile" "$(_oneline "$LAUNCH_OUT")"
}
