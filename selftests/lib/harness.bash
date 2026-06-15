#!/usr/bin/env bash
# selftests/lib/harness.bash
# Sandbox + capability + 3-state + diagnosis core for the regression suite.
# Sourced by the .bats case files. Runs the real exercise scripts as black
# boxes; never edits them. Sandboxes live in the system temp, so the repo
# working tree is never mutated.
#
# Do NOT enable `set -e` here: it interferes with bats' own failure handling.
# Assertion helpers (assert.bash) signal failure by returning non-zero.

# Repo root = two levels up from selftests/lib/.
SELFTEST_REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export SELFTEST_REPO_ROOT

# ---------------------------------------------------------------------------
# Capability probes (memoized per bats run). Each sets CAP_* to 0/1.
#   CAP_LINUX CAP_ROOT CAP_SYMLINK CAP_CHMOD CAP_PGREP CAP_SETSID
#   CAP_FINDPRINTF CAP_STATC
# ---------------------------------------------------------------------------
selftest_probe_caps() {
  local cache="${BATS_RUN_TMPDIR:-${TMPDIR:-/tmp}}/.selftest_caps.env"
  if [ -f "$cache" ]; then . "$cache"; return 0; fi

  local d; d="$(mktemp -d "${TMPDIR:-/tmp}/capprobe.XXXXXX")" || return 1
  # CAP_* are GLOBAL (not local) so they propagate to the test scope on the
  # very first probe, identically to later (cache-sourced) probes. Every
  # assignment uses if-form so a missing tool never trips bats' errexit.
  CAP_LINUX=0; CAP_ROOT=0; CAP_SYMLINK=0; CAP_CHMOD=0
  CAP_PGREP=0; CAP_SETSID=0; CAP_FINDPRINTF=0; CAP_STATC=0

  case "$(uname -s 2>/dev/null)" in Linux) CAP_LINUX=1 ;; esac
  if [ "$(id -u 2>/dev/null)" = 0 ]; then CAP_ROOT=1; fi
  if command -v pgrep >/dev/null 2>&1 && command -v pkill >/dev/null 2>&1; then CAP_PGREP=1; fi
  if command -v setsid >/dev/null 2>&1; then CAP_SETSID=1; fi
  if find "$d" -maxdepth 0 -printf '%y' >/dev/null 2>&1; then CAP_FINDPRINTF=1; fi
  if stat -c '%a' "$d" >/dev/null 2>&1; then CAP_STATC=1; fi

  # Real symlink to a regular file? Git-Bash copy-mode produces a copy (not a
  # link), so check both -L and that readlink returns the target.
  : >"$d/tgt"
  if ln -s "$d/tgt" "$d/lnk" 2>/dev/null \
     && [ -L "$d/lnk" ] \
     && [ "$(readlink "$d/lnk" 2>/dev/null)" = "$d/tgt" ]; then
    CAP_SYMLINK=1
  fi

  # chmod honored? Require a full octal round-trip (owner+group+other), so we
  # never trust mode bits on a mount that silently ignores them.
  : >"$d/f"
  if [ "$CAP_STATC" = 1 ] \
     && chmod 642 "$d/f" 2>/dev/null && [ "$(stat -c '%a' "$d/f" 2>/dev/null)" = 642 ] \
     && chmod 705 "$d/f" 2>/dev/null && [ "$(stat -c '%a' "$d/f" 2>/dev/null)" = 705 ]; then
    CAP_CHMOD=1
  fi

  rm -rf "$d"
  {
    local v
    for v in CAP_LINUX CAP_ROOT CAP_SYMLINK CAP_CHMOD CAP_PGREP CAP_SETSID CAP_FINDPRINTF CAP_STATC; do
      printf '%s=%s\n' "$v" "${!v}"
    done
  } >"$cache"
}

# ---------------------------------------------------------------------------
# Sandbox lifecycle
# ---------------------------------------------------------------------------
make_sandbox() {
  selftest_probe_caps
  SBX_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/selftest.XXXXXX")" || return 1
  SBX_WORK="$SBX_ROOT/work"          # the OBSERVED dir (fixtures + script effects)
  SBX_META="$SBX_ROOT/meta"          # bookkeeping, never observed by snapshots
  mkdir -p "$SBX_WORK" "$SBX_META"
  SBX_OWNED="$SBX_META/owned.txt";   : >"$SBX_OWNED"
  SBX_PIDS="$SBX_META/pids.txt";     : >"$SBX_PIDS"
  SBX_PRE="$SBX_META/pre.snap"
  SBX_POST="$SBX_META/post.snap"
  SBX_LAST_OUT="$SBX_META/stdout";   : >"$SBX_LAST_OUT"
  SBX_LAST_ERR="$SBX_META/stderr";   : >"$SBX_LAST_ERR"
  SBX_LAST_RC=0
  SBX_LAST_CMD=""
  SBX_ENTRY_DIRTY=0
  SBX_ENTRY_DIRTY_REASON=""
  # Entry invariant: a freshly-minted work dir must be empty. If not, something
  # external interfered -> classify as ENV-DIRTY rather than blaming a script.
  if [ -n "$(ls -A "$SBX_WORK" 2>/dev/null)" ]; then
    SBX_ENTRY_DIRTY=1
    SBX_ENTRY_DIRTY_REASON="work dir not empty at creation: $(ls -A "$SBX_WORK" 2>/dev/null | tr '\n' ' ')"
  fi
  return 0
}

# Take the baseline snapshot AFTER fixtures are seeded and BEFORE the script runs.
seal_pre() { snapshot "$SBX_WORK" >"$SBX_PRE"; }

# Normalized, sorted listing of a dir: "relpath|type|perms|symlink-target".
# perms only when chmod is trustworthy; owner/group deliberately excluded
# (unreliable on Git-Bash, and noisy) so diffs are deterministic.
snapshot() {
  local dir="$1"
  ( cd "$dir" 2>/dev/null || exit 0
    find . -mindepth 1 2>/dev/null | LC_ALL=C sort | while IFS= read -r p; do
      local type target perms=""
      if [ -L "$p" ]; then
        type="link"; target="$(readlink "$p" 2>/dev/null)"
      elif [ -d "$p" ]; then
        type="dir"; target=""
      elif [ -f "$p" ]; then
        type="file"; target=""
      else
        type="other"; target=""
      fi
      if [ "${CAP_CHMOD:-0}" = 1 ] && [ "$type" != "link" ]; then
        perms="$(stat -c '%a' "$p" 2>/dev/null)"
      fi
      printf '%s|%s|%s|%s\n' "$p" "$type" "$perms" "$target"
    done )
}

# Run an exercise script as a black box from a chosen working directory.
# Stores stdout/stderr/exit; auto-captures the post-run snapshot. Always
# returns 0 so the harness (not bats) owns the script's exit code.
#   run_script <abs-script-path> <run-dir> [args...]
run_script() {
  local script="$1" rundir="$2"; shift 2
  SBX_LAST_CMD="(cd ${rundir#"$SBX_ROOT"/} && bash $(basename "$script") $*)"
  # Capture the exit code via if/else: a bare non-zero command would trip bats'
  # errexit and abort the test before $? is read, so every "script is expected
  # to fail" case must run inside an if-condition (errexit-exempt).
  if ( cd "$rundir" && bash "$script" "$@" ) >"$SBX_LAST_OUT" 2>"$SBX_LAST_ERR"; then
    SBX_LAST_RC=0
  else
    SBX_LAST_RC=$?
  fi
  snapshot "$SBX_WORK" >"$SBX_POST"
  return 0
}

# ---------------------------------------------------------------------------
# Live-layer helpers (absolute paths / processes). Guarded + tracked so
# teardown removes ONLY what we created and never clobbers real data.
# ---------------------------------------------------------------------------
# Claim an absolute path the live script will create; SKIP if it pre-exists.
own_abs() {
  local p="$1"
  if [ -e "$p" ] || [ -L "$p" ]; then
    skip_prereq "preexisting $p (refusing to clobber)"
  fi
  printf '%s\n' "$p" >>"$SBX_OWNED"
}
# Pre-seed an owned absolute fixture (records ownership, then you populate it).
own_abs_seed() { own_abs "$1"; }
track_pid() { printf '%s\n' "$1" >>"$SBX_PIDS"; }

# ---------------------------------------------------------------------------
# Structured skip reasons (parsed by run-ci.sh / run-live.sh for --strict).
# ---------------------------------------------------------------------------
skip_cap()       { skip "SKIP[CAP:$1]${2:+ $2}"; }
skip_live()      { skip "SKIP[LIVE] ${*:-live layer not requested}"; }
skip_prereq()    { skip "SKIP[PREREQ:$1]"; }
skip_env_dirty() { skip "SKIP[ENV-DIRTY] ${*}"; }

require_live() {
  [ "${SELFTEST_LIVE:-0}" = 1 ] || \
    skip_live "set SELFTEST_LIVE=1 or use run-live.sh"
}
require_cap() {
  case "$1" in
    symlink) [ "${CAP_SYMLINK:-0}" = 1 ] || skip_cap symlink "no real symlinks on this platform" ;;
    chmod)   [ "${CAP_CHMOD:-0}"   = 1 ] || skip_cap chmod   "mode bits not honored on this mount" ;;
    linux)   [ "${CAP_LINUX:-0}"   = 1 ] || skip_cap linux ;;
    root)    [ "${CAP_ROOT:-0}"    = 1 ] || skip_prereq root ;;
    signals) { [ "${CAP_LINUX:-0}" = 1 ] && [ "${CAP_PGREP:-0}" = 1 ]; } || skip_cap signals "signal semantics unreliable here" ;;
    *) : ;;
  esac
}
# Guard a not-clean entry early.
guard_entry() {
  [ "${SBX_ENTRY_DIRTY:-0}" = 1 ] && skip_env_dirty "$SBX_ENTRY_DIRTY_REASON"
  return 0
}

# ---------------------------------------------------------------------------
# Diagnosis: distinguishes ENV-DIRTY and SCRIPT-SIDE-EFFECT automatically;
# for value mismatches it prints EXPECTED/ACTUAL/WHY (from the assert helper)
# plus a full evidence dump so script-vs-assertion is a one-glance call.
# ---------------------------------------------------------------------------
_oneline() { # cat a file as a single truncated line
  local f="$1" s
  [ -f "$f" ] || { printf '(none)'; return 0; }
  s="$(tr '\n' '\036' <"$f" | sed 's/\036/ | /g')"
  [ -z "$s" ] && { printf '(empty)'; return 0; }
  printf '%.400s' "$s"
}
_snap_diff() {
  if [ ! -f "$SBX_PRE" ] || [ ! -f "$SBX_POST" ]; then echo "  (no snapshots)"; return 0; fi
  local only; only="$(comm -3 <(LC_ALL=C sort -u "$SBX_PRE") <(LC_ALL=C sort -u "$SBX_POST"))"
  if [ -z "$only" ]; then echo "  (work dir unchanged)"; else printf '%s\n' "$only" | sed 's/^/  /'; fi
}
_changed_paths() {
  [ -f "$SBX_PRE" ] && [ -f "$SBX_POST" ] || return 0
  comm -3 <(LC_ALL=C sort -u "$SBX_PRE") <(LC_ALL=C sort -u "$SBX_POST") \
    | sed 's/^\t//' | awk -F'|' 'NF{print $1}' | LC_ALL=C sort -u
}

# classify_and_report <summary> [SIDE_EFFECT|VALUE]
classify_and_report() {
  local summary="$1" kind="${2:-VALUE}" cause detail
  if [ "${SBX_ENTRY_DIRTY:-0}" = 1 ]; then
    cause="ENV-DIRTY (test environment was not clean at entry)"
    detail="$SBX_ENTRY_DIRTY_REASON"
  elif [ "$kind" = SIDE_EFFECT ]; then
    cause="SCRIPT-SIDE-EFFECT (script changed paths outside the expected set)"
    detail="$summary"
  else
    cause="SCRIPT-BEHAVIOR? (preconditions verified clean -- if the EXPECTED literal is wrong it is an ASSERTION bug, otherwise the script drifted)"
    detail="$summary"
  fi
  {
    echo   "----- [DIAGNOSIS] ---------------------------------------------"
    printf '  cause   : %s\n' "$cause"
    printf '  detail  : %s\n' "$detail"
    printf '  sandbox : %s\n' "${SBX_WORK:-?}"
    printf '  command : %s\n' "${SBX_LAST_CMD:-?}"
    printf '  exit    : %s\n' "${SBX_LAST_RC:-?}"
    printf '  stdout  : %s\n' "$(_oneline "${SBX_LAST_OUT:-}")"
    printf '  stderr  : %s\n' "$(_oneline "${SBX_LAST_ERR:-}")"
    echo   "  --- work-dir pre/post diff (left=pre-only, right=post-only) ---"
    _snap_diff
    echo   "---------------------------------------------------------------"
  } >&2
}

# ---------------------------------------------------------------------------
# Teardown: idempotent, trap-safe. Kills only tracked PIDs, removes only owned
# absolute paths (children before parents), then nukes the temp sandbox.
# ---------------------------------------------------------------------------
selftest_teardown() {
  if [ -f "${SBX_PIDS:-/nonexistent}" ]; then
    local pid
    while IFS= read -r pid; do [ -n "$pid" ] && kill "$pid" 2>/dev/null; done <"$SBX_PIDS"
    while IFS= read -r pid; do [ -n "$pid" ] && kill -9 "$pid" 2>/dev/null; done <"$SBX_PIDS"
  fi
  if [ -f "${SBX_OWNED:-/nonexistent}" ]; then
    local p
    # longest paths first so nested children are removed before their parents
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      if [ -d "$p" ] && [ ! -L "$p" ]; then rmdir "$p" 2>/dev/null || rm -rf "$p" 2>/dev/null
      else rm -f "$p" 2>/dev/null; fi
    done < <(awk '{print length"\t"$0}' "$SBX_OWNED" | LC_ALL=C sort -rn | cut -f2-)
  fi
  [ -n "${SBX_ROOT:-}" ] && [ -d "${SBX_ROOT:-}" ] && rm -rf "$SBX_ROOT"
  return 0
}
