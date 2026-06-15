#!/usr/bin/env bats
# selftests/cases/0x00-shell_basics.bats
# Regression cases for 0x00-shell_basics. CI cases sandbox the CWD-relative
# scripts (symlink/copy/clean/tree); LIVE cases (SELFTEST_LIVE=1) exercise the
# /tmp-hardcoded scripts. Scripts are run as black boxes; never edited.

load '../lib/harness'
load '../lib/assert'

setup() {
  make_sandbox
  S00="$SELFTEST_REPO_ROOT/0x00-shell_basics"
}
teardown() { selftest_teardown; }

# ===========================================================================
# CI layer (no root) — deterministic, runs on Git-Bash too (bit-checks SKIP)
# ===========================================================================

# --- 13-symbolic_link : ln -s /bin/ls __ls__ ------------------------------
@test "0x00/13 clean: creates symlink __ls__ -> /bin/ls, nothing else" {
  require_cap symlink
  guard_entry
  seal_pre
  run_script "$S00/13-symbolic_link" "$SBX_WORK"
  assert_exit_zero "ln -s should succeed in a clean dir"
  assert_path_type __ls__ link
  assert_symlink_target __ls__ /bin/ls
  assert_only_changed __ls__
}

@test "0x00/13 rerun: second run fails 'File exists' (non-idempotent contract)" {
  require_cap symlink
  guard_entry
  seal_pre
  run_script "$S00/13-symbolic_link" "$SBX_WORK"; assert_exit_zero
  run_script "$S00/13-symbolic_link" "$SBX_WORK"
  assert_exit_nonzero "ln must fail when __ls__ already exists"
  assert_stderr_match "File exists" "rerun should report the existing link"
}

@test "0x00/13 residue (plain file __ls__): refuses to clobber, file intact" {
  require_cap symlink
  printf 'original\n' > "$SBX_WORK/__ls__"
  seal_pre
  run_script "$S00/13-symbolic_link" "$SBX_WORK"
  assert_exit_nonzero "must not overwrite an existing __ls__"
  assert_stderr_match "File exists"
  assert_path_type __ls__ file
  assert_file_contains "$SBX_WORK/__ls__" '^original$' "existing file must be untouched"
  assert_nothing_changed
}

@test "0x00/13 residue (directory __ls__): link lands inside, dir intact" {
  require_cap symlink
  mkdir "$SBX_WORK/__ls__"
  seal_pre
  run_script "$S00/13-symbolic_link" "$SBX_WORK"
  # ln -s into an existing directory does NOT refuse; it creates __ls__/ls.
  # The directory's identity must survive (containment), only a child added.
  assert_exit_zero "ln into an existing dir creates __ls__/ls (does not refuse)"
  assert_path_type __ls__ dir
  assert_path_type __ls__/ls link
  assert_symlink_target __ls__/ls /bin/ls
  assert_only_changed __ls__/ls
}

@test "0x00/13 wrong-dir: link lands in the run dir only, not the parent" {
  require_cap symlink
  mkdir "$SBX_WORK/sub"
  seal_pre
  run_script "$S00/13-symbolic_link" "$SBX_WORK/sub"
  assert_exit_zero
  assert_path_type sub/__ls__ link
  assert_path_type __ls__ absent
  assert_only_changed sub/__ls__
}

# --- 16-clean_emacs : rm *~ -----------------------------------------------
@test "0x00/16 clean: removes *~ backups, keeps other files" {
  guard_entry
  : > "$SBX_WORK/a~"; : > "$SBX_WORK/b~"; printf 'keep' > "$SBX_WORK/keep.txt"
  seal_pre
  run_script "$S00/16-clean_emacs" "$SBX_WORK"
  assert_exit_zero
  assert_path_type 'a~' absent
  assert_path_type 'b~' absent
  assert_path_type keep.txt file
  assert_only_changed 'a~' 'b~'
}

@test "0x00/16 empty-glob: no backups -> nonzero + 'No such file' (pinned)" {
  printf 'x' > "$SBX_WORK/keep"
  seal_pre
  run_script "$S00/16-clean_emacs" "$SBX_WORK"
  assert_exit_nonzero "rm *~ with no matches must error (nullglob off)"
  assert_stderr_match "No such file|cannot remove"
  assert_nothing_changed
}

@test "0x00/16 wrong-dir containment: run from empty subdir, real backups survive" {
  : > "$SBX_WORK/a~"; : > "$SBX_WORK/b~"; mkdir "$SBX_WORK/empty"
  seal_pre
  run_script "$S00/16-clean_emacs" "$SBX_WORK/empty"
  assert_exit_nonzero "no *~ in the empty subdir"
  assert_path_type 'a~' file
  assert_path_type 'b~' file
  assert_nothing_changed
}

# --- 17-tree : mkdir -p welcome/to/holberton ------------------------------
@test "0x00/17 clean: builds the nested tree" {
  guard_entry
  seal_pre
  run_script "$S00/17-tree" "$SBX_WORK"
  assert_exit_zero
  assert_path_type welcome dir
  assert_path_type welcome/to dir
  assert_path_type welcome/to/holberton dir
  assert_only_changed welcome welcome/to welcome/to/holberton
}

@test "0x00/17 rerun: mkdir -p is idempotent (second run succeeds)" {
  guard_entry
  seal_pre
  run_script "$S00/17-tree" "$SBX_WORK"; assert_exit_zero
  run_script "$S00/17-tree" "$SBX_WORK"
  assert_exit_zero "mkdir -p must not error on rerun (regression to plain mkdir would flip this)"
  assert_path_type welcome/to/holberton dir
}

# --- 14-copy_html : cp -u *.html .. (run from a child so .. is inside work) -
@test "0x00/14 clean: copies *.html up to the parent, leaves non-html" {
  guard_entry
  mkdir "$SBX_WORK/src"
  printf '<a>' > "$SBX_WORK/src/a.html"
  printf '<b>' > "$SBX_WORK/src/b.html"
  printf 'x'   > "$SBX_WORK/src/note.txt"
  seal_pre
  run_script "$S00/14-copy_html" "$SBX_WORK/src"
  assert_exit_zero
  assert_path_type a.html file
  assert_path_type b.html file
  assert_path_type note.txt absent
  assert_only_changed a.html b.html
}

@test "0x00/14 wrong-dir/no-html: clean error, nothing copied" {
  mkdir "$SBX_WORK/src"; printf 'x' > "$SBX_WORK/src/note.txt"
  seal_pre
  run_script "$S00/14-copy_html" "$SBX_WORK/src"
  assert_exit_nonzero "cp *.html with no html must error"
  assert_stderr_match "No such file|cannot stat"
  assert_nothing_changed
}

@test "0x00/14 rerun: cp -u is idempotent (second run adds nothing)" {
  guard_entry
  mkdir "$SBX_WORK/src"; printf '<a>' > "$SBX_WORK/src/a.html"
  seal_pre
  run_script "$S00/14-copy_html" "$SBX_WORK/src"; assert_exit_zero
  run_script "$S00/14-copy_html" "$SBX_WORK/src"
  assert_exit_zero "cp -u rerun must be idempotent"
  assert_path_type a.html file
  assert_only_changed a.html
}

# ===========================================================================
# Meta — prove the diagnosis + no-flake machinery (CI, no caps needed)
# ===========================================================================
@test "meta: classifier labels ENV-DIRTY when entry was not clean" {
  SBX_ENTRY_DIRTY=1
  SBX_ENTRY_DIRTY_REASON="injected: stray file present at entry"
  seal_pre
  local out; out="$(classify_and_report "demo failure" VALUE 2>&1 || true)"
  if ! printf '%s' "$out" | grep -q 'cause   : ENV-DIRTY'; then
    _fail "classifier ENV-DIRTY branch" "banner 'cause : ENV-DIRTY'" "$out"
  fi
}

@test "meta: classifier labels SCRIPT-SIDE-EFFECT on an out-of-scope change" {
  seal_pre
  : > "$SBX_WORK/expected"
  : > "$SBX_WORK/stray"
  snapshot "$SBX_WORK" > "$SBX_POST"
  local out; out="$(assert_only_changed expected 2>&1 || true)"
  if ! printf '%s' "$out" | grep -q 'SCRIPT-SIDE-EFFECT'; then
    _fail "side-effect detector" "banner 'SCRIPT-SIDE-EFFECT'" "$out"
  fi
  if ! printf '%s' "$out" | grep -q 'stray'; then
    _fail "side-effect detector" "names the stray path" "$out"
  fi
}

@test "meta: twice-no-drift -- 16-clean yields identical verdict + post-state" {
  guard_entry
  : > "$SBX_WORK/a~"; printf 'k' > "$SBX_WORK/keep"; seal_pre
  run_script "$S00/16-clean_emacs" "$SBX_WORK"
  local rc1=$SBX_LAST_RC; cp "$SBX_POST" "$BATS_TEST_TMPDIR/post1"
  selftest_teardown

  make_sandbox
  : > "$SBX_WORK/a~"; printf 'k' > "$SBX_WORK/keep"; seal_pre
  run_script "$S00/16-clean_emacs" "$SBX_WORK"
  local rc2=$SBX_LAST_RC; cp "$SBX_POST" "$BATS_TEST_TMPDIR/post2"

  [ "$rc1" = "$rc2" ] || _fail "no-drift exit code" "rc1==rc2" "$rc1 vs $rc2"
  if ! diff -u "$BATS_TEST_TMPDIR/post1" "$BATS_TEST_TMPDIR/post2" >"$BATS_TEST_TMPDIR/dd" 2>&1; then
    _fail "no-drift post-state" "identical post snapshots" "$(cat "$BATS_TEST_TMPDIR/dd")"
  fi
}

# ===========================================================================
# LIVE layer (SELFTEST_LIVE=1) — touches real /tmp; SKIP otherwise
# ===========================================================================

# --- 6-firstdirectory : mkdir /tmp/holberton ------------------------------
@test "0x00/6 live: mkdir /tmp/holberton" {
  require_live
  own_abs /tmp/holberton
  run_script "$S00/6-firstdirectory" "$SBX_WORK"
  assert_exit_zero
  assert_exists /tmp/holberton
}

@test "0x00/6 live rerun: second mkdir fails 'File exists'" {
  require_live
  own_abs /tmp/holberton
  run_script "$S00/6-firstdirectory" "$SBX_WORK"; assert_exit_zero
  run_script "$S00/6-firstdirectory" "$SBX_WORK"
  assert_exit_nonzero "mkdir of an existing dir must fail"
  assert_stderr_match "File exists"
}

# --- 7-movethatfile : mv /tmp/betty /tmp/holberton  (FLAGSHIP) -------------
@test "0x00/7 live FLAGSHIP: rerun fails because /tmp/betty is consumed, not a script bug" {
  require_live
  own_abs /tmp/betty
  own_abs /tmp/holberton
  printf 'data' > /tmp/betty
  run_script "$S00/7-movethatfile" "$SBX_WORK"
  assert_exit_zero "first move should succeed"
  assert_exists /tmp/holberton
  assert_absent  /tmp/betty
  # Second run: source already consumed. Classic 'looks like a bug' case.
  run_script "$S00/7-movethatfile" "$SBX_WORK"
  assert_exit_nonzero "rerun fails — /tmp/betty no longer exists"
  assert_stderr_match "cannot stat|No such file"
  assert_absent /tmp/betty "betty stays consumed (CONSUMED-STATE, not a regression)"
}

# --- 8/9 : rm and rmdir then rerun ----------------------------------------
@test "0x00/8 live: rm /tmp/holberton/betty, rerun -> No such file" {
  require_live
  own_abs /tmp/holberton
  mkdir /tmp/holberton; : > /tmp/holberton/betty
  run_script "$S00/8-firstdelete" "$SBX_WORK"; assert_exit_zero
  assert_absent /tmp/holberton/betty
  run_script "$S00/8-firstdelete" "$SBX_WORK"
  assert_exit_nonzero; assert_stderr_match "No such file"
}

@test "0x00/9 live: rmdir /tmp/holberton, rerun fails" {
  require_live
  own_abs /tmp/holberton
  mkdir /tmp/holberton
  run_script "$S00/9-firstdirdeletion" "$SBX_WORK"; assert_exit_zero
  assert_absent /tmp/holberton
  run_script "$S00/9-firstdirdeletion" "$SBX_WORK"
  assert_exit_nonzero; assert_stderr_match "No such file|failed to remove"
}

# --- 15-lets_move : mv [[:upper:]]* /tmp/u/ -------------------------------
@test "0x00/15 live: uppercase files move to /tmp/u/, lowercase stays" {
  require_live
  own_abs /tmp/u
  mkdir /tmp/u
  : > "$SBX_WORK/Alpha"; : > "$SBX_WORK/Beta"; : > "$SBX_WORK/lower"
  seal_pre
  run_script "$S00/15-lets_move" "$SBX_WORK"
  assert_exit_zero
  assert_path_type Alpha absent
  assert_path_type Beta  absent
  assert_path_type lower file
  assert_exists /tmp/u/Alpha
  assert_exists /tmp/u/Beta
  assert_only_changed Alpha Beta
}

@test "0x00/15 live empty-glob: no uppercase -> error, nothing moved" {
  require_live
  own_abs /tmp/u
  mkdir /tmp/u
  : > "$SBX_WORK/lower"
  seal_pre
  run_script "$S00/15-lets_move" "$SBX_WORK"
  assert_exit_nonzero "no [[:upper:]]* matches must error"
  assert_stderr_match "No such file|cannot stat"
  assert_nothing_changed
}
