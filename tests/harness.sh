#!/usr/bin/env bash
# tests/harness.sh — engine for the shell acceptance/diagnostic harness.
#
# Sourcing this file has NO side effects beyond defining functions, resetting
# counters and installing a cleanup trap. The curriculum task scripts under
# 0x00-shell_basics / 0x01-shell_permissions are only READ and EXECUTED here —
# they are never modified, so their expected behaviour is untouched.
#
# The whole point of this engine is isolation: every case runs in its own fresh
# sandbox with a controlled environment, so one case can never pollute the next.
# That is what makes "passes alone but fails in batch" impossible here, and what
# the regression test locks in.

HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HARNESS_DIR/.." && pwd)"

PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

# Tracked so the EXIT trap can clean up even if a run is aborted. Only paths the
# harness itself created (confirmed absent first) are ever registered/removed.
SANDBOXES=()
SHARED_ARTIFACTS=()

if [ -t 1 ]; then
  C_RED=$'\033[31m'; C_GRN=$'\033[32m'; C_YEL=$'\033[33m'; C_DIM=$'\033[2m'; C_RST=$'\033[0m'
else
  C_RED=''; C_GRN=''; C_YEL=''; C_DIM=''; C_RST=''
fi

# ---------------------------------------------------------------------------
# capability probes -> drive ENV_NOT_READY skips instead of false failures
# ---------------------------------------------------------------------------
have_cmd() { command -v "$1" >/dev/null 2>&1; }

fs_supports_symlink() {
  local d t l rc
  d="$(mktemp -d)" || return 1
  t="$d/target"; l="$d/link"
  : > "$t"
  if ln -s "$t" "$l" 2>/dev/null && [ -L "$l" ]; then rc=0; else rc=1; fi
  rm -rf "$d" 2>/dev/null
  return $rc
}

# Some filesystems (notably Windows/Git-Bash on NTFS) report cosmetic, non-POSIX
# permission bits, so chmod assertions there are meaningless. These probes let
# permission cases SKIP as ENV_NOT_READY instead of reporting a false SCRIPT_BUG.
fs_honors_chmod() {
  local d f rc m
  d="$(mktemp -d)" || return 1
  f="$d/f"; : > "$f"
  chmod 640 "$f" 2>/dev/null
  m="$(stat -c '%a' "$f" 2>/dev/null)"
  [ "$m" = "640" ] && rc=0 || rc=1
  rm -rf "$d" 2>/dev/null
  return $rc
}
fs_honors_dir_mode() {
  local d sub rc m
  d="$(mktemp -d)" || return 1
  sub="$d/sub"
  if mkdir "$sub" 2>/dev/null && chmod 751 "$sub" 2>/dev/null; then
    m="$(stat -c '%a' "$sub" 2>/dev/null)"
    [ "$m" = "751" ] && rc=0 || rc=1
  else
    rc=1
  fi
  rm -rf "$d" 2>/dev/null
  return $rc
}

# ---------------------------------------------------------------------------
# sandbox lifecycle
# ---------------------------------------------------------------------------
make_sandbox() {
  local d
  d="$(mktemp -d "${TMPDIR:-/tmp}/holberton_check.XXXXXX")" || return 1
  mkdir -p "$d/work" "$d/home"
  SANDBOXES+=("$d")
  printf '%s' "$d"
}

cleanup_all() {
  local p
  if [ "${#SHARED_ARTIFACTS[@]}" -gt 0 ]; then
    for p in "${SHARED_ARTIFACTS[@]}"; do [ -n "$p" ] && rm -rf "$p" 2>/dev/null; done
  fi
  if [ "${#SANDBOXES[@]}" -gt 0 ]; then
    for p in "${SANDBOXES[@]}"; do [ -n "$p" ] && rm -rf "$p" 2>/dev/null; done
  fi
}
trap cleanup_all EXIT

# A handful of task scripts target literal /tmp paths that cannot be redirected
# (we are forbidden to edit the scripts). We NEVER touch a pre-existing path:
# require_absent_shared fails -> caller reports ENV_POLLUTED. We only create and
# later remove paths we confirmed absent and registered here.
require_absent_shared() { if [ -e "$1" ] || [ -L "$1" ]; then return 1; fi; return 0; }
register_shared_artifact() { SHARED_ARTIFACTS+=("$1"); }

# ---------------------------------------------------------------------------
# running a task script + capturing stdout/stderr/rc
#   exec_script [rundir]   (rundir defaults to the sandbox work dir)
# Runs as a subprocess in a subshell so the harness shell's CWD/env never move.
# ---------------------------------------------------------------------------
exec_script() {
  local rundir="${1:-$WORK}" o e
  o="$(mktemp)"; e="$(mktemp)"
  ( cd "$rundir" && HOME="$SANDBOX/home" exec bash "$CASE_SCRIPT" ) >"$o" 2>"$e"
  RC=$?
  OUT="$(cat "$o")"; ERR="$(cat "$e")"
  rm -f "$o" "$e"
}

# Renders the exact `stat -c %a` string a given octal mode produces on THIS host,
# so mode assertions never depend on stat's zero-padding quirks.
expected_mode() {
  local ref="$SANDBOX/.moderef"
  : > "$ref"; chmod "$1" "$ref"; stat -c '%a' "$ref"
}

# ---------------------------------------------------------------------------
# assertions: on failure they record the first failure + expected/actual and
# return 1 (default class SCRIPT_BUG). Case bodies chain them with `|| return 1`.
# ---------------------------------------------------------------------------
_fail_case() { CASE_FAIL_MSG="$1"; return 1; }

assert_eq() {
  if [ "$1" = "$2" ]; then return 0; fi
  EXPECTED="$2"; ACTUAL="$1"; _fail_case "${3:-assert_eq}: expected [$2] got [$1]"
}
assert_contains() {
  case "$1" in *"$2"*) return 0;; esac
  EXPECTED="(should contain) $2"; ACTUAL="$1"; _fail_case "${3:-assert_contains}: [$2] not found"
}
assert_not_contains() {
  case "$1" in
    *"$2"*) EXPECTED="(should NOT contain) $2"; ACTUAL="$1"; _fail_case "${3:-assert_not_contains}: [$2] unexpectedly present";;
    *) return 0;;
  esac
}
assert_mode() {
  local m; m="$(stat -c '%a' "$1" 2>/dev/null)"
  if [ "$m" = "$2" ]; then return 0; fi
  EXPECTED="mode $2 on $1"; ACTUAL="mode ${m:-<none>}"; _fail_case "${3:-assert_mode}: expected $2 got ${m:-<none>}"
}
assert_symlink() {
  if [ -L "$1" ]; then return 0; fi
  EXPECTED="symlink at $1"; ACTUAL="$(ls -ld "$1" 2>/dev/null || echo missing)"; _fail_case "${2:-assert_symlink}: $1 is not a symlink"
}
assert_path_exists() {
  if [ -e "$1" ]; then return 0; fi
  EXPECTED="path exists: $1"; ACTUAL="absent"; _fail_case "${2:-assert_path_exists}: $1 missing"
}
assert_path_absent() {
  if [ -e "$1" ] || [ -L "$1" ]; then
    EXPECTED="path absent: $1"; ACTUAL="present"; _fail_case "${2:-assert_path_absent}: $1 present"
  else
    return 0
  fi
}
assert_rc() {
  if [ "${RC:-}" = "$1" ]; then return 0; fi
  EXPECTED="exit code $1"; ACTUAL="exit code ${RC:-n/a}"; _fail_case "${2:-assert_rc}: expected rc $1 got ${RC:-n/a}"
}

# ---------------------------------------------------------------------------
# control-flow signals usable inside a case body (return codes the orchestrator
# understands): 0=PASS, 1=FAIL/SCRIPT_BUG, 2=SKIP/ENV_NOT_READY, 3=ENV_POLLUTED
# ---------------------------------------------------------------------------
skip_env_not_ready() { CASE_SKIP_REASON="ENV_NOT_READY: $1"; return 2; }
env_polluted()       { CASE_FAIL_MSG="ENV_POLLUTED: $1"; CASE_CLASS="ENV_POLLUTED"; return 3; }

# ---------------------------------------------------------------------------
# orchestrator
#   run_case <id> <script-relpath> <case-fn> <skip-reason>
# ---------------------------------------------------------------------------
run_case() {
  local id="$1" script_rel="$2" case_fn="$3" skip_reason="$4"

  CASE_FAIL_MSG=""; CASE_SKIP_REASON=""; CASE_CLASS="SCRIPT_BUG"
  EXPECTED=""; ACTUAL=""; OUT=""; ERR=""; RC=""

  if [ -n "$skip_reason" ]; then
    SKIP_COUNT=$((SKIP_COUNT + 1))
    printf '%s[SKIP]%s %-34s %s\n' "$C_YEL" "$C_RST" "$id" "$skip_reason"
    return 0
  fi

  CASE_SCRIPT="$REPO_ROOT/$script_rel"
  if [ ! -f "$CASE_SCRIPT" ]; then
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf '%s[FAIL]%s %-34s missing task script: %s\n' "$C_RED" "$C_RST" "$id" "$CASE_SCRIPT"
    return 0
  fi

  SANDBOX="$(make_sandbox)"; WORK="$SANDBOX/work"

  "$case_fn"; local code=$?

  case "$code" in
    0) PASS_COUNT=$((PASS_COUNT + 1)); printf '%s[PASS]%s %-34s\n' "$C_GRN" "$C_RST" "$id" ;;
    2) SKIP_COUNT=$((SKIP_COUNT + 1)); printf '%s[SKIP]%s %-34s %s\n' "$C_YEL" "$C_RST" "$id" "$CASE_SKIP_REASON" ;;
    3) FAIL_COUNT=$((FAIL_COUNT + 1)); report_failure "$id" "ENV_POLLUTED" ;;
    *) FAIL_COUNT=$((FAIL_COUNT + 1)); report_failure "$id" "${CASE_CLASS:-SCRIPT_BUG}" ;;
  esac

  rm -rf "$SANDBOX" 2>/dev/null
  return 0
}

# Rich diagnostics: enough context to tell a real script bug from an unprepared
# environment from leaked state left by a previous case.
report_failure() {
  local id="$1" class="$2" cmd
  cmd="$(grep -v '^#!' "$CASE_SCRIPT" 2>/dev/null | tr '\n' ' ' | sed 's/  */ /g; s/^ //; s/ $//')"
  printf '%s[FAIL]%s %-34s %s\n' "$C_RED" "$C_RST" "$id" "$class"
  printf '   %s class        :%s %s\n' "$C_DIM" "$C_RST" "$class"
  printf '   %s task script  :%s %s\n' "$C_DIM" "$C_RST" "$CASE_SCRIPT"
  printf '   %s command      :%s %s\n' "$C_DIM" "$C_RST" "$cmd"
  printf '   %s detail       :%s %s\n' "$C_DIM" "$C_RST" "${CASE_FAIL_MSG:-n/a}"
  printf '   %s exit code    :%s %s\n' "$C_DIM" "$C_RST" "${RC:-n/a}"
  printf '   %s expected     :%s %s\n' "$C_DIM" "$C_RST" "${EXPECTED:-n/a}"
  printf '   %s actual       :%s %s\n' "$C_DIM" "$C_RST" "${ACTUAL:-n/a}"
  if [ -n "${EXPECTED:-}" ] || [ -n "${ACTUAL:-}" ]; then
    printf '   %s diff (-exp/+act):%s\n' "$C_DIM" "$C_RST"
    diff <(printf '%s\n' "${EXPECTED:-}") <(printf '%s\n' "${ACTUAL:-}") 2>/dev/null | sed 's/^/        /'
  fi
  printf '   %s stdout       :%s %s\n' "$C_DIM" "$C_RST" "$(printf '%s' "${OUT:-}" | head -n 20 | tr '\n' '|')"
  printf '   %s stderr       :%s %s\n' "$C_DIM" "$C_RST" "$(printf '%s' "${ERR:-}" | head -n 20 | tr '\n' '|')"
  printf '   %s work dir     :%s %s\n' "$C_DIM" "$C_RST" "${WORK:-n/a}"
  printf '   %s sandbox tree :%s\n' "$C_DIM" "$C_RST"
  ( cd "$SANDBOX" 2>/dev/null && find . -maxdepth 3 -not -name '.moderef' 2>/dev/null | sed 's/^/        /' )
  printf '   %s shared /tmp  :%s holberton=%s betty=%s u=%s iamafile=%s\n' "$C_DIM" "$C_RST" \
    "$([ -e /tmp/holberton ] && echo present || echo absent)" \
    "$([ -e /tmp/betty ]     && echo present || echo absent)" \
    "$([ -e /tmp/u ]         && echo present || echo absent)" \
    "$([ -e /tmp/iamafile ]  && echo present || echo absent)"
}

print_summary() {
  printf '\n──────── summary ────────\n'
  printf '%sPASS%s=%d   %sFAIL%s=%d   %sSKIP%s=%d\n' \
    "$C_GRN" "$C_RST" "$PASS_COUNT" "$C_RED" "$C_RST" "$FAIL_COUNT" "$C_YEL" "$C_RST" "$SKIP_COUNT"
}

harness_exit_code() { [ "$FAIL_COUNT" -eq 0 ]; }
