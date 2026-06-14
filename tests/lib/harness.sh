#!/usr/bin/env bash
# tests/lib/harness.sh — self-check / regression engine for the exercise scripts.
#
# Design contract (see tests/README.md):
#   * Every task runs in a FRESH disposable sandbox dir; the repo is never touched.
#   * Scripts are launched via `bash <path>` (they are committed without +x).
#   * The run env is controlled & deterministic (PATH/HOME/USER/LC_ALL=C/TZ=UTC).
#   * Each task declares expectations with the primitives below; the engine
#     classifies the result as PASS / FAIL(script) / SKIP(env) / ERROR(harness).
#
# This file is SOURCED by tests/run.sh, which must set $REPO to the repo root
# and source lib/preflight.sh (for the HAVE_* capability flags) before sourcing
# the spec files. It performs no destructive action outside its own sandbox and
# the /tmp paths explicitly handed to tmp_claim.

# ---------------------------------------------------------------------------
# Colors (respect NO_COLOR and non-tty)
# ---------------------------------------------------------------------------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_PASS=$'\033[32m'; C_FAIL=$'\033[31m'
  C_SKIP=$'\033[33m'; C_ERR=$'\033[35m';  C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
else
  C_RESET=; C_PASS=; C_FAIL=; C_SKIP=; C_ERR=; C_DIM=; C_BOLD=
fi

# ---------------------------------------------------------------------------
# Run-level state
# ---------------------------------------------------------------------------
HARNESS_ROOT=""
TMP_MANIFEST="${TMPDIR:-/tmp}/.l1011_harness.manifest"
N_PASS=0; N_FAIL=0; N_SKIP=0; N_ERROR=0
RESULTS=()         # "STATUS|relpath|detail"
ALL_CASES=()       # "project|case_fn"

# Per-case state (reset in `task`)
_CASE_STARTED=""; CUR_REL=""; CUR_DESC=""
CASE_ROOT=""; CASE_DIR=""; CASE_HOME=""
_SKIP=""; _SKIP_REASON=""; _ERR=""; _ERR_REASON=""
_FAILS=(); _N_CHECKS=0; _N_DOWNGRADED=0
_ARGS=(); _ENVV=(); _STDIN=""; _TIMEOUT=""
_RAN=""; RC=0; OUT=""; ERR=""; _LAST_T=""; _LAST_STDIN=""

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------
harness_init() {
  HARNESS_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/l1011.XXXXXX")" || {
    echo "FATAL: cannot create sandbox root" >&2; exit 2; }
  trap 'harness_teardown' EXIT INT TERM
}

harness_teardown() {
  tmp_release_all
  [ -n "$HARNESS_ROOT" ] && rm -rf "$HARNESS_ROOT"
}

# ---------------------------------------------------------------------------
# /tmp ownership manifest — for tasks that hardcode absolute /tmp paths.
# tmp_claim registers a path for cleanup and guarantees it is safe to use
# (absent, or a leftover WE own which we wipe). It NEVER pre-creates the path:
# the script-under-test or `seed` is responsible for creating it.
# ---------------------------------------------------------------------------
_manifest_has() { [ -f "$TMP_MANIFEST" ] && grep -qxF "$1" "$TMP_MANIFEST"; }
_manifest_add() { _manifest_has "$1" || printf '%s\n' "$1" >> "$TMP_MANIFEST"; }

_tmp_claim_one() {
  local p="$1"
  case "$p" in
    /tmp/*|"${TMPDIR:-/tmp}"/*) : ;;   # only ever touch /tmp
    *) _ERR=1; _ERR_REASON="tmp_claim refuses non-/tmp path: $p"; return 0 ;;
  esac
  if [ -e "$p" ] || [ -L "$p" ]; then
    if _manifest_has "$p"; then rm -rf "$p"; else return 1; fi   # not ours -> refuse
  fi
  _manifest_add "$p"
  return 0
}

tmp_release_all() {
  [ -f "$TMP_MANIFEST" ] || return 0
  # deepest paths first so children are removed before parents
  local p
  while IFS= read -r p; do [ -n "$p" ] && printf '%s\t%s\n' "${#p}" "$p"; done < "$TMP_MANIFEST" \
    | sort -rn | cut -f2- | while IFS= read -r p; do [ -n "$p" ] && rm -rf "$p"; done
  rm -f "$TMP_MANIFEST"
}

# ---------------------------------------------------------------------------
# Case definition primitives
# ---------------------------------------------------------------------------
_inactive() { [ -n "$_SKIP" ] || [ -n "$_ERR" ]; }

task() {
  _finish_case
  CUR_REL="$1"; CUR_DESC=""
  _SKIP=""; _SKIP_REASON=""; _ERR=""; _ERR_REASON=""
  _FAILS=(); _N_CHECKS=0; _N_DOWNGRADED=0
  _ARGS=(); _ENVV=(); _STDIN=""; _TIMEOUT=""; _RAN=""; RC=0; OUT=""; ERR=""
  CASE_ROOT="$(mktemp -d "$HARNESS_ROOT/case.XXXXXX")"
  CASE_DIR="$CASE_ROOT/work"; CASE_HOME="$CASE_ROOT/home"
  mkdir -p "$CASE_DIR" "$CASE_HOME"
  _CASE_STARTED=1
  [ -f "$REPO/$CUR_REL" ] || { _ERR=1; _ERR_REASON="target script not found: $CUR_REL"; }
}

desc()      { CUR_DESC="$1"; }
with_env()  { _inactive && return 0; _ENVV+=("$@"); }
args()      { _inactive && return 0; _ARGS=("$@"); }
timeout_s() { _inactive && return 0; _TIMEOUT="$1"; }

requires() {
  _inactive && return 0
  local c val
  for c in "$@"; do
    val="${!c:-0}"
    if [ "$val" != "1" ]; then _SKIP=1; _SKIP_REASON="needs $c"; return 0; fi
  done
}

seed() {
  _inactive && return 0
  ( cd "$CASE_DIR" && eval "$1" ) || { _ERR=1; _ERR_REASON="seed failed: $1"; }
}

tmp_claim() {
  _inactive && return 0
  local p
  for p in "$@"; do
    _tmp_claim_one "$p" || { _SKIP=1; _SKIP_REASON="$p preexists and is not harness-owned; refusing to clobber"; return 0; }
  done
}

stdin_str()  { _inactive && return 0; printf '%s' "$1" > "$CASE_ROOT/stdin"; _STDIN="$CASE_ROOT/stdin"; }
stdin_file() { _inactive && return 0; _STDIN="$1"; }

# ---------------------------------------------------------------------------
# Execution
# ---------------------------------------------------------------------------
_run_once() {  # $1=outfile $2=errfile ; uses CUR_REL/_ARGS/_ENVV/_TIMEOUT/_STDIN
  local outf="$1" errf="$2"
  local t="${_TIMEOUT:-10}" stdin="${_STDIN:-/dev/null}"
  ( cd "$CASE_DIR" && env -i \
      PATH="$PATH" HOME="$CASE_HOME" USER=holberton LOGNAME=holberton \
      LC_ALL=C LANG=C TZ=UTC \
      "${_ENVV[@]}" \
      timeout "$t" bash "$REPO/$CUR_REL" "${_ARGS[@]}" \
      < "$stdin" > "$outf" 2> "$errf" )
  return $?
}

run() {
  _inactive && return 0
  local outf="$CASE_ROOT/out" errf="$CASE_ROOT/err"
  _run_once "$outf" "$errf"; RC=$?
  OUT="$(cat "$outf")"; ERR="$(cat "$errf")"
  _LAST_T="${_TIMEOUT:-10}"; _LAST_STDIN="${_STDIN:-/dev/null}"; _RAN=1
  if [ "$RC" -eq 124 ]; then
    _fail "timed out after ${_LAST_T}s with stdin supplied — genuine hang"
  fi
}

# Re-run the SAME invocation in the SAME sandbox (no re-seed) and assert how the
# second run relates to the first. Encodes per-task idempotency expectation.
rerun_expect() {
  _inactive && return 0
  [ -n "$_RAN" ] || { _ERR=1; _ERR_REASON="rerun_expect called before run"; return 0; }
  local mode="$1" rc1="$RC" out1="$OUT" rc2 out2
  local outf="$CASE_ROOT/out2" errf="$CASE_ROOT/err2"
  ( cd "$CASE_DIR" && env -i \
      PATH="$PATH" HOME="$CASE_HOME" USER=holberton LOGNAME=holberton \
      LC_ALL=C LANG=C TZ=UTC \
      "${_ENVV[@]}" \
      timeout "$_LAST_T" bash "$REPO/$CUR_REL" "${_ARGS[@]}" \
      < "$_LAST_STDIN" > "$outf" 2> "$errf" )
  rc2=$?; out2="$(cat "$outf")"
  case "$mode" in
    same)   { [ "$rc2" -eq "$rc1" ] && [ "$out2" = "$out1" ]; } \
              || _fail "rerun expected SAME, differs (rc $rc1->$rc2, out changed=$([ "$out1" = "$out2" ] && echo no || echo yes))" ;;
    differ) [ "$out2" != "$out1" ] || _fail "rerun expected DIFFER, but output identical" ;;
    fail)   [ "$rc2" -ne 0 ]       || _fail "rerun expected FAIL (rc!=0), but rc=0" ;;
    *)      _ERR=1; _ERR_REASON="bad rerun_expect mode: $mode"; return 0 ;;
  esac
  _N_CHECKS=$((_N_CHECKS + 1))
}

# ---------------------------------------------------------------------------
# Assertions
# ---------------------------------------------------------------------------
_pass_check() { _N_CHECKS=$((_N_CHECKS + 1)); }
_fail()       { _FAILS+=("$1"); _N_CHECKS=$((_N_CHECKS + 1)); }
_downgrade()  { _N_DOWNGRADED=$((_N_DOWNGRADED + 1)); }

_abs() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$CASE_DIR" "$1" ;; esac; }

expect_rc()        { _inactive && return 0; if [ "$RC" -eq "$1" ]; then _pass_check; else _fail "exit code: want $1 got $RC${ERR:+ (stderr: ${ERR%%$'\n'*})}"; fi; }
expect_out_eq()    { _inactive && return 0; if [ "$OUT" = "$1" ]; then _pass_check; else _fail "stdout mismatch: want=[$1] got=[$OUT]"; fi; }
expect_out_re()    { _inactive && return 0; if printf '%s' "$OUT" | grep -Eq "$1"; then _pass_check; else _fail "stdout !~ /$1/  got=[${OUT:0:200}]"; fi; }
expect_out_nre()   { _inactive && return 0; if printf '%s' "$OUT" | grep -Eq "$1"; then _fail "stdout unexpectedly ~ /$1/  got=[${OUT:0:200}]"; else _pass_check; fi; }
expect_out_empty() { _inactive && return 0; if [ -z "$OUT" ]; then _pass_check; else _fail "stdout expected empty, got=[$OUT]"; fi; }
expect_out_lines() { _inactive && return 0; local n; if [ -z "$OUT" ]; then n=0; else n=$(printf '%s\n' "$OUT" | wc -l); n=$((n)); fi; if [ "$n" -eq "$1" ]; then _pass_check; else _fail "stdout line count: want $1 got $n"; fi; }
expect_err_re()    { _inactive && return 0; if printf '%s' "$ERR" | grep -Eq "$1"; then _pass_check; else _fail "stderr !~ /$1/  got=[${ERR:0:200}]"; fi; }

# Escape hatch: run an arbitrary test command inside the sandbox cwd.
expect_sh()        { _inactive && return 0; if ( cd "$CASE_DIR" && eval "$1" ) >/dev/null 2>&1; then _pass_check; else _fail "sandbox check failed: $1"; fi; }

expect_file()   { _inactive && return 0; local p; p="$(_abs "$1")"; if [ -f "$p" ]; then _pass_check; else _fail "expected regular file: $1"; fi; }
expect_absent() { _inactive && return 0; local p; p="$(_abs "$1")"; if [ ! -e "$p" ] && [ ! -L "$p" ]; then _pass_check; else _fail "expected absent: $1"; fi; }
expect_dir()    { _inactive && return 0; local p; p="$(_abs "$1")"; if [ -d "$p" ]; then _pass_check; else _fail "expected directory: $1"; fi; }
expect_grew()   { _inactive && return 0; local p n; p="$(_abs "$1")"; n=$(wc -l < "$p" 2>/dev/null || echo -1); if [ "$n" -ge "$2" ]; then _pass_check; else _fail "expected $1 to have >= $2 lines, got $n"; fi; }

# Platform-sensitive: downgrade to SKIP (not FAIL) when the capability is absent.
expect_symlink() { _inactive && return 0; if [ "${HAVE_SYMLINK:-0}" != 1 ]; then _downgrade; return 0; fi; local p; p="$(_abs "$1")"; if [ -L "$p" ]; then _pass_check; else _fail "expected symlink: $1"; fi; }
expect_mode()    { _inactive && return 0; if [ "${HAVE_MODE_BITS:-0}" != 1 ]; then _downgrade; return 0; fi; local p m; p="$(_abs "$1")"; m=$(stat -c '%a' "$p" 2>/dev/null); if [ "$m" = "$2" ]; then _pass_check; else _fail "mode of $1: want $2 got ${m:-?}"; fi; }
expect_group()   { _inactive && return 0; if [ "${HAVE_CHGRP_EFFECT:-0}" != 1 ]; then _downgrade; return 0; fi; local p g; p="$(_abs "$1")"; g=$(stat -c '%G' "$p" 2>/dev/null); if [ "$g" = "$2" ]; then _pass_check; else _fail "group of $1: want $2 got ${g:-?}"; fi; }
expect_owner()   { _inactive && return 0; if [ "${HAVE_CHOWN_EFFECT:-0}" != 1 ]; then _downgrade; return 0; fi; local p o; p="$(_abs "$1")"; o=$(stat -c '%U' "$p" 2>/dev/null); if [ "$o" = "$2" ]; then _pass_check; else _fail "owner of $1: want $2 got ${o:-?}"; fi; }

# ---------------------------------------------------------------------------
# Verdict & reporting
# ---------------------------------------------------------------------------
_print_result() {
  local status="$1" name="$2" detail="$3" tag color
  case "$status" in
    PASS)  color="$C_PASS"; tag="PASS " ;;
    FAIL)  color="$C_FAIL"; tag="FAIL " ;;
    SKIP)  color="$C_SKIP"; tag="SKIP " ;;
    ERROR) color="$C_ERR";  tag="ERROR" ;;
  esac
  printf '  %s%s%s  %s' "$color" "$tag" "$C_RESET" "$name"
  if [ "$status" = "PASS" ]; then
    [ -n "$detail" ] && printf '  %s%s%s' "$C_DIM" "$detail" "$C_RESET"
    printf '\n'
  else
    printf '\n      %s%s%s\n' "$C_DIM" "$detail" "$C_RESET"
  fi
}

_finish_case() {
  [ -n "$_CASE_STARTED" ] || return 0
  local status detail
  if [ -n "$_ERR" ]; then
    status=ERROR; detail="$_ERR_REASON"; N_ERROR=$((N_ERROR + 1))
  elif [ -n "$_SKIP" ]; then
    status=SKIP; detail="$_SKIP_REASON"; N_SKIP=$((N_SKIP + 1))
  elif [ "${#_FAILS[@]}" -gt 0 ]; then
    local IFS='; '; status=FAIL; detail="${_FAILS[*]}"; N_FAIL=$((N_FAIL + 1))
  elif [ "$_N_CHECKS" -eq 0 ] && [ "$_N_DOWNGRADED" -gt 0 ]; then
    status=SKIP; detail="all assertions unsupported on this platform"; N_SKIP=$((N_SKIP + 1))
  elif [ "$_N_CHECKS" -eq 0 ]; then
    status=ERROR; detail="no assertions performed (harness/spec bug)"; N_ERROR=$((N_ERROR + 1))
  else
    status=PASS; detail="$CUR_DESC"; N_PASS=$((N_PASS + 1))
  fi
  _print_result "$status" "$CUR_REL" "$detail"
  RESULTS+=("$status|$CUR_REL|$detail")
  _CASE_STARTED=""
}

# Called by run.sh after all cases of a project finished.
harness_flush() { _finish_case; }

harness_summary() {
  local total=$((N_PASS + N_FAIL + N_SKIP + N_ERROR))
  printf '\n%s──────── summary ────────%s\n' "$C_BOLD" "$C_RESET"
  printf '  total %d   %sPASS %d%s   %sFAIL %d%s   %sSKIP %d%s   %sERROR %d%s\n' \
    "$total" "$C_PASS" "$N_PASS" "$C_RESET" "$C_FAIL" "$N_FAIL" "$C_RESET" \
    "$C_SKIP" "$N_SKIP" "$C_RESET" "$C_ERR" "$N_ERROR" "$C_RESET"
  if [ "$N_FAIL" -gt 0 ] || [ "$N_ERROR" -gt 0 ]; then
    printf '\n  %sNeeds attention%s (FAIL = likely script bug, ERROR = harness/setup):\n' "$C_BOLD" "$C_RESET"
    local r st nm dt
    for r in "${RESULTS[@]}"; do
      st="${r%%|*}"; nm="${r#*|}"; dt="${nm#*|}"; nm="${nm%%|*}"
      case "$st" in FAIL|ERROR) printf '    %s %s — %s\n' "$st" "$nm" "$dt" ;; esac
    done
  fi
}

# Overall exit code: 2 if any ERROR, 1 if any FAIL, else 0.
harness_exit_code() {
  if [ "$N_ERROR" -gt 0 ]; then echo 2
  elif [ "$N_FAIL" -gt 0 ]; then echo 1
  else echo 0; fi
}

# ---------------------------------------------------------------------------
# Spec registration
# ---------------------------------------------------------------------------
register_spec() {
  local proj="$1"; shift
  local fn
  for fn in "$@"; do ALL_CASES+=("$proj|$fn"); done
}
