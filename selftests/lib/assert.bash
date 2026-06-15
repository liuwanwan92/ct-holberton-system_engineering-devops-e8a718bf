#!/usr/bin/env bash
# selftests/lib/assert.bash
# Assertion helpers. Each carries a WHY, prints EXPECTED/ACTUAL on failure,
# routes through classify_and_report (harness.bash), and returns non-zero so
# bats (which runs test bodies under errexit) fails the test at that line.
#
# set -e safe: every probe is evaluated inside an `if`/`[ ]` test so a failing
# check never aborts the helper before the diagnosis is printed.
#
# Path args to assert_path_type/assert_mode/assert_symlink_target accept either
# "name" or "./name"; assert_only_changed allow-list is normalized to "./name"
# to match snapshot form.

_fail() { # <why> <expected> <actual> [SIDE_EFFECT|VALUE]
  {
    printf 'ASSERT FAILED: %s\n' "$1"
    printf '  EXPECTED: %s\n' "$2"
    printf '  ACTUAL  : %s\n' "$3"
  } >&2
  classify_and_report "$1 | expected=[$2] actual=[$3]" "${4:-VALUE}" || true
  return 1
}

# ---- exit code -------------------------------------------------------------
assert_exit() { # <expected-code> [why]
  local exp="$1" why="${2:-script exit code}"
  [ "${SBX_LAST_RC}" = "$exp" ] && return 0
  _fail "$why" "exit=$exp" "exit=${SBX_LAST_RC}"
}
assert_exit_zero()    { assert_exit 0 "${1:-script should succeed}"; }
assert_exit_nonzero() {
  local why="${1:-script should fail}"
  [ "${SBX_LAST_RC}" != 0 ] && return 0
  _fail "$why" "exit!=0" "exit=0"
}

# ---- stdout / stderr -------------------------------------------------------
assert_stderr_match() { # <ERE> [why]
  local re="$1" why="${2:-stderr should match /$1/}"
  if grep -Eq -- "$re" "${SBX_LAST_ERR:-/dev/null}" 2>/dev/null; then return 0; fi
  _fail "$why" "stderr =~ /$re/" "$(_oneline "${SBX_LAST_ERR:-}")"
}
assert_stdout_match() { # <ERE> [why]
  local re="$1" why="${2:-stdout should match /$1/}"
  if grep -Eq -- "$re" "${SBX_LAST_OUT:-/dev/null}" 2>/dev/null; then return 0; fi
  _fail "$why" "stdout =~ /$re/" "$(_oneline "${SBX_LAST_OUT:-}")"
}

# ---- filesystem type / target / mode (paths under the work dir) -----------
assert_path_type() { # <relpath> <file|dir|link|other|absent> [why]
  local rel="${1#./}" want="$2" why="${3:-type of $1}"
  local p="$SBX_WORK/$rel" got
  if   [ -L "$p" ]; then got=link
  elif [ -d "$p" ]; then got=dir
  elif [ -f "$p" ]; then got=file
  elif [ -e "$p" ]; then got=other
  else                   got=absent
  fi
  [ "$got" = "$want" ] && return 0
  _fail "$why" "$rel is $want" "$rel is $got"
}
assert_symlink_target() { # <relpath> <expected-target> [why]   (gate require_cap symlink)
  local rel="${1#./}" exp="$2" why="${3:-symlink target of $1}"
  local p="$SBX_WORK/$rel" act
  if [ ! -L "$p" ]; then _fail "$why" "symlink $rel -> $exp" "$rel is not a symlink"; return 1; fi
  act="$(readlink "$p" 2>/dev/null)"
  [ "$act" = "$exp" ] && return 0
  _fail "$why" "$exp" "$act"
}
assert_mode() { # <relpath> <octal> [why]   (gate require_cap chmod)
  local rel="${1#./}" exp="$2" why="${3:-mode of $1}"
  local p="$SBX_WORK/$rel" act
  act="$(stat -c '%a' "$p" 2>/dev/null)"
  [ "$act" = "$exp" ] && return 0
  _fail "$why" "mode $exp on $rel" "mode ${act:-<none>}"
}

# ---- absolute paths (live layer) ------------------------------------------
assert_exists() { # <abs> [why]
  local p="$1" why="${2:-$1 should exist}"
  if [ -e "$p" ] || [ -L "$p" ]; then return 0; fi
  _fail "$why" "exists: $p" "missing"
}
assert_absent() { # <abs> [why]
  local p="$1" why="${2:-$1 should be absent}"
  if [ ! -e "$p" ] && [ ! -L "$p" ]; then return 0; fi
  _fail "$why" "absent: $p" "present"
}
assert_owner_group() { # <abs> <user> <group> [why]   (live, root)
  local p="$1" u="$2" g="$3" why="${4:-owner:group of $1}"
  local au ag
  au="$(stat -c '%U' "$p" 2>/dev/null)"; ag="$(stat -c '%G' "$p" 2>/dev/null)"
  [ "$au" = "$u" ] && [ "$ag" = "$g" ] && return 0
  _fail "$why" "$u:$g" "${au:-?}:${ag:-?}"
}
assert_file_contains() { # <abs> <ERE> [why]
  local p="$1" re="$2" why="${3:-$1 should contain /$2/}"
  if [ -f "$p" ] && grep -Eq -- "$re" "$p" 2>/dev/null; then return 0; fi
  _fail "$why" "file $p =~ /$re/" "$( [ -f "$p" ] && _oneline "$p" || printf 'missing' )"
}

# ---- side-effect containment (work-dir pre/post diff) ---------------------
# Fails (SCRIPT-SIDE-EFFECT) if the script changed any path outside <allowed...>.
assert_only_changed() { # <allowed-relpath> ...
  local a p; local -A ok=()
  for a in "$@"; do a="${a#./}"; ok["./$a"]=1; done
  local extras=()
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    [ -n "${ok[$p]:-}" ] || extras+=("$p")
  done < <(_changed_paths)
  [ ${#extras[@]} -eq 0 ] && return 0
  _fail "script must change only [$*]" "changed subset of {./${*// /, ./}}" "also changed: ${extras[*]}" SIDE_EFFECT
}
# Assert nothing changed at all (strong containment for wrong-dir tests).
assert_nothing_changed() { # [why]
  local why="${1:-script must not change the work dir}"
  local n; n="$(_changed_paths | grep -c . || true)"
  [ "${n:-0}" -eq 0 ] && return 0
  _fail "$why" "0 changed paths" "$n changed path(s)" SIDE_EFFECT
}
# Assert a specific path was NOT touched.
assert_unchanged() { # <relpath> [why]
  local rel="${1#./}" why="${2:-$1 must remain unchanged}"
  if _changed_paths | grep -qxF "./$rel"; then
    _fail "$why" "./$rel unchanged" "./$rel changed (see diff)" SIDE_EFFECT
    return 1
  fi
  return 0
}
