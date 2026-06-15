#!/usr/bin/env bats
# selftests/cases/0x01-shell_permissions.bats
# Regression cases for 0x01-shell_permissions. CI layer exercises the chmod
# scripts (5/6/7) against `hello` and uses 14-change_owner_and_group as a
# non-root BLAST-RADIUS containment test. LIVE layer (SELFTEST_LIVE=1 + root +
# real users/groups) exercises the chown/chgrp scripts. Scripts run as black
# boxes; never edited.
#
# Mode assertions gate on `require_cap chmod`: on a mount that ignores mode bits
# (NTFS/Git-Bash) they SKIP[CAP:chmod] rather than fake a pass. The error-path
# and containment tests need no chmod capability and run everywhere.

load '../lib/harness'
load '../lib/assert'

setup() {
  make_sandbox
  S01="$SELFTEST_REPO_ROOT/0x01-shell_permissions"
}
teardown() { selftest_teardown; }

# Seed a `hello` regular file at a deterministic base mode (600 = rw-------),
# so the symbolic chmod results below are fully predictable.
_seed_hello_600() {
  : > "$SBX_WORK/hello"
  chmod 600 "$SBX_WORK/hello"
}

# ===========================================================================
# CI layer — chmod on `hello` (Linux-reliable; SKIP[CAP:chmod] on NTFS)
# ===========================================================================

# --- 5-execute : chmod u+x hello ------------------------------------------
@test "0x01/5 clean: u+x turns 600 into 700, only hello changes" {
  require_cap chmod
  guard_entry
  _seed_hello_600
  seal_pre
  run_script "$S01/5-execute" "$SBX_WORK"
  assert_exit_zero "chmod u+x should succeed on an existing file"
  assert_mode hello 700 "u+x on 600 -> rwx------"
  assert_only_changed hello
}

# --- 6-multiple_permissions : chmod ug+x,o+r hello ------------------------
@test "0x01/6 clean: ug+x,o+r turns 600 into 714, only hello changes" {
  require_cap chmod
  guard_entry
  _seed_hello_600
  seal_pre
  run_script "$S01/6-multiple_permissions" "$SBX_WORK"
  assert_exit_zero
  assert_mode hello 714 "ug+x,o+r on 600 -> rwx--xr-- (7,1,4)"
  assert_only_changed hello
}

# --- 7-everybody : chmod a+x hello ----------------------------------------
@test "0x01/7 clean: a+x turns 600 into 711, only hello changes" {
  require_cap chmod
  guard_entry
  _seed_hello_600
  seal_pre
  run_script "$S01/7-everybody" "$SBX_WORK"
  assert_exit_zero
  assert_mode hello 711 "a+x on 600 -> rwx--x--x (7,1,1)"
  assert_only_changed hello
}

@test "0x01/7 rerun: a+x is idempotent (mode stable on second run)" {
  require_cap chmod
  guard_entry
  _seed_hello_600
  seal_pre
  run_script "$S01/7-everybody" "$SBX_WORK"; assert_exit_zero
  run_script "$S01/7-everybody" "$SBX_WORK"
  assert_exit_zero "a+x on an already-executable file must not error"
  assert_mode hello 711 "second a+x leaves 711 unchanged"
}

# --- error paths (no chmod capability required) ---------------------------
@test "0x01/5 missing-input: no 'hello' -> nonzero + 'cannot access', nothing changed" {
  guard_entry
  printf 'x' > "$SBX_WORK/other"   # work dir non-empty but no `hello`
  seal_pre
  run_script "$S01/5-execute" "$SBX_WORK"
  assert_exit_nonzero "chmod must fail when target file is missing"
  assert_stderr_match "cannot access|No such file"
  assert_nothing_changed
}

@test "0x01/7 wrong-dir containment: run from empty subdir, parent hello untouched" {
  guard_entry
  : > "$SBX_WORK/hello"
  mkdir "$SBX_WORK/empty"
  seal_pre
  run_script "$S01/7-everybody" "$SBX_WORK/empty"
  assert_exit_nonzero "no 'hello' in the empty subdir"
  assert_stderr_match "cannot access|No such file"
  assert_path_type hello file
  assert_nothing_changed
}

# --- 14-change_owner_and_group : chown -R betty:holberton ./ --------------
# Used as a containment test: unprivileged, the recursive chown must fail
# cleanly and leave the sandbox structurally intact. (Ownership itself is not
# in the snapshot; we assert no structural/mode drift + a clean failure.)
@test "0x01/14 containment: non-root recursive chown fails, sandbox intact" {
  guard_entry
  [ "${CAP_ROOT:-0}" = 1 ] && skip_prereq "root: unprivileged containment test only valid as non-root"
  printf 'a' > "$SBX_WORK/file"
  mkdir "$SBX_WORK/dir"; printf 'b' > "$SBX_WORK/dir/nested"
  seal_pre
  run_script "$S01/14-change_owner_and_group" "$SBX_WORK"
  assert_exit_nonzero "chown -R as non-root (or with missing users) must fail"
  assert_stderr_match "Operation not permitted|invalid user|invalid group|Operation not supported|changing ownership"
  assert_nothing_changed
}

# ===========================================================================
# LIVE layer (SELFTEST_LIVE=1 + root + real users/groups) — SKIP otherwise
# ===========================================================================
_require_group() { getent group "$1" >/dev/null 2>&1 || skip_prereq "group:$1"; }
_require_user()  { getent passwd "$1" >/dev/null 2>&1 || skip_prereq "user:$1"; }

# --- 13-change_group : chgrp holberton hello ------------------------------
@test "0x01/13 live: chgrp sets group holberton on hello" {
  require_live
  require_cap root
  _require_group holberton
  : > "$SBX_WORK/hello"
  seal_pre
  run_script "$S01/13-change_group" "$SBX_WORK"
  assert_exit_zero "chgrp should succeed as root"
  assert_owner_group "$SBX_WORK/hello" "$(id -un)" holberton
  assert_only_changed hello
}

# --- 14-change_owner_and_group : chown -R betty:holberton ./ (as root) -----
@test "0x01/14 live: root recursive chown sets betty:holberton" {
  require_live
  require_cap root
  _require_user betty
  _require_group holberton
  : > "$SBX_WORK/hello"
  run_script "$S01/14-change_owner_and_group" "$SBX_WORK"
  assert_exit_zero "root chown -R should succeed"
  assert_owner_group "$SBX_WORK/hello" betty holberton
}

# --- 15-symbolic_link_permissions : chown -h betty:holberton _hello --------
@test "0x01/15 live: chown -h retargets the symlink's own owner" {
  require_live
  require_cap root
  require_cap symlink
  _require_user betty
  _require_group holberton
  : > "$SBX_WORK/realfile"
  ln -s realfile "$SBX_WORK/_hello"
  run_script "$S01/15-symbolic_link_permissions" "$SBX_WORK"
  assert_exit_zero "chown -h on a symlink should succeed as root"
  assert_path_type _hello link "the symlink itself must remain a link"
}

# --- 16-if_only : chown betty --from=guillaume hello ----------------------
@test "0x01/16 live: --from only changes files currently owned by guillaume" {
  require_live
  require_cap root
  _require_user betty
  _require_user guillaume
  : > "$SBX_WORK/hello"
  chown guillaume "$SBX_WORK/hello"   # precondition: owned by guillaume
  run_script "$S01/16-if_only" "$SBX_WORK"
  assert_exit_zero "conditional chown should succeed when the from-owner matches"
  assert_owner_group "$SBX_WORK/hello" betty "$(stat -c '%G' "$SBX_WORK/hello" 2>/dev/null)"
}
