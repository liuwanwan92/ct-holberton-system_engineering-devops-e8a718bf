#!/usr/bin/env bash
# tests/run_checks.sh — acceptance/diagnostic entry point for the shell tasks in
# 0x00-shell_basics and 0x01-shell_permissions.
#
# Each case runs in its own isolated sandbox (see harness.sh), so results are
# identical whether you run one case or the whole batch. Cases that would need
# root, a missing user/group, or the network are SKIPPED with a reason rather
# than failing. Run directly:  bash tests/run_checks.sh
#
# Sourcing this file (the regression test does) defines the case bodies and the
# catalogue WITHOUT running anything, so they can be reused.

set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/harness.sh"

# ===========================================================================
# 0x00-shell_basics case bodies
# ===========================================================================
c_pwd() {  # pwd
  exec_script
  assert_rc 0 || return 1
  local expected; expected="$(cd "$WORK" && pwd)"
  assert_eq "$OUT" "$expected" "pwd prints the working directory" || return 1
}
c_ls() {  # ls
  : > "$WORK/alpha"; : > "$WORK/beta"
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "alpha" || return 1
  assert_contains "$OUT" "beta"  || return 1
}
c_cd_home() {  # cd  (effect only persists when sourced)
  local final expected
  # shellcheck source=/dev/null
  final="$(cd "$WORK" && HOME="$SANDBOX/home" && source "$CASE_SCRIPT" >/dev/null 2>&1; pwd)"
  expected="$(cd "$SANDBOX/home" && pwd)"
  assert_eq "$final" "$expected" "cd with no args goes to HOME" || return 1
}
c_ls_l() {  # ls -l
  : > "$WORK/alpha"
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "alpha"  || return 1
  assert_contains "$OUT" "total " || return 1
}
c_ls_al() {  # ls -al  (hidden files shown)
  : > "$WORK/.secret"; : > "$WORK/visible"
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" ".secret" || return 1
  assert_contains "$OUT" "visible" || return 1
}
c_ls_anl() {  # ls -anl  (numeric owner/group)
  : > "$WORK/alpha"
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "alpha"  || return 1
  assert_contains "$OUT" "total " || return 1
}
c_mkdir_tmp() {  # mkdir /tmp/holberton  (literal shared path)
  if ! require_absent_shared /tmp/holberton; then env_polluted "/tmp/holberton already exists before mkdir"; return; fi
  register_shared_artifact /tmp/holberton
  exec_script
  assert_rc 0 || return 1
  assert_path_exists /tmp/holberton || return 1
  rmdir /tmp/holberton 2>/dev/null
}
c_mv_tmp() {  # mv /tmp/betty /tmp/holberton
  if ! require_absent_shared /tmp/holberton || ! require_absent_shared /tmp/betty; then
    env_polluted "/tmp/holberton or /tmp/betty already exists before mv"; return
  fi
  register_shared_artifact /tmp/holberton; register_shared_artifact /tmp/betty
  mkdir /tmp/holberton; : > /tmp/betty
  exec_script
  assert_rc 0 || return 1
  assert_path_exists /tmp/holberton/betty || return 1
  rm -rf /tmp/holberton /tmp/betty 2>/dev/null
}
c_rm_tmp() {  # rm /tmp/holberton/betty
  if ! require_absent_shared /tmp/holberton; then env_polluted "/tmp/holberton already exists before setup"; return; fi
  register_shared_artifact /tmp/holberton
  mkdir -p /tmp/holberton; : > /tmp/holberton/betty
  exec_script
  assert_rc 0 || return 1
  assert_path_absent /tmp/holberton/betty || return 1
  rm -rf /tmp/holberton 2>/dev/null
}
c_rmdir_tmp() {  # rmdir /tmp/holberton
  if ! require_absent_shared /tmp/holberton; then env_polluted "/tmp/holberton already exists before setup"; return; fi
  register_shared_artifact /tmp/holberton
  mkdir /tmp/holberton
  exec_script
  assert_rc 0 || return 1
  assert_path_absent /tmp/holberton || return 1
}
c_cd_back() {  # cd -  (needs OLDPWD; effect only persists when sourced)
  mkdir -p "$WORK/a" "$WORK/b"
  local final expected_a
  expected_a="$(cd "$WORK/a" && pwd)"
  # shellcheck source=/dev/null
  final="$(cd "$WORK/a" && cd "$WORK/b" && source "$CASE_SCRIPT" >/dev/null 2>&1; pwd)"
  assert_eq "$final" "$expected_a" "cd - returns to the previous directory" || return 1
}
c_ls_boot() {  # ls -al . .. /boot
  if [ ! -d /boot ]; then skip_env_not_ready "/boot is not present on this host"; return; fi
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "/boot" || return 1
}
c_file_type() {  # file /tmp/iamafile
  if ! have_cmd file; then skip_env_not_ready "'file' command is not installed"; return; fi
  if ! require_absent_shared /tmp/iamafile; then env_polluted "/tmp/iamafile already exists before setup"; return; fi
  register_shared_artifact /tmp/iamafile
  : > /tmp/iamafile
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "/tmp/iamafile" || return 1
  rm -f /tmp/iamafile 2>/dev/null
}
c_symlink() {  # ln -s /bin/ls __ls__
  if ! fs_supports_symlink; then skip_env_not_ready "filesystem does not support symbolic links"; return; fi
  exec_script
  assert_rc 0 || return 1
  assert_symlink "$WORK/__ls__" || return 1
}
c_cp_html() {  # cp -u *.html ..   (run one level deep so ".." stays in the sandbox)
  mkdir -p "$WORK/sub"; : > "$WORK/sub/page.html"
  exec_script "$WORK/sub"
  assert_rc 0 || return 1
  assert_path_exists "$WORK/page.html" || return 1
}
c_lets_move() {  # mv [[:upper:]]* /tmp/u/
  if ! require_absent_shared /tmp/u; then env_polluted "/tmp/u already exists before setup"; return; fi
  register_shared_artifact /tmp/u
  mkdir /tmp/u
  : > "$WORK/Foo"; : > "$WORK/Bar"; : > "$WORK/lower"
  exec_script
  assert_rc 0 || return 1
  assert_path_exists /tmp/u/Foo  || return 1
  assert_path_exists /tmp/u/Bar  || return 1
  assert_path_exists "$WORK/lower" || return 1   # lowercase must NOT be moved
  rm -rf /tmp/u 2>/dev/null
}
c_clean_emacs() {  # rm *~
  : > "$WORK/notes.txt~"; : > "$WORK/keep.txt"
  exec_script
  assert_rc 0 || return 1
  assert_path_absent "$WORK/notes.txt~" || return 1
  assert_path_exists "$WORK/keep.txt"   || return 1
}
c_tree() {  # mkdir -p welcome/to/holberton
  exec_script
  assert_rc 0 || return 1
  assert_path_exists "$WORK/welcome/to/holberton" || return 1
}
c_ls_commas() {  # ls -ampv  (comma separated)
  : > "$WORK/alpha"; : > "$WORK/beta"
  exec_script
  assert_rc 0 || return 1
  assert_contains "$OUT" "," || return 1
}

# ===========================================================================
# 0x01-shell_permissions case bodies (root/user/network cases are skipped)
# ===========================================================================
c_whoami() {  # whoami
  if ! have_cmd whoami; then skip_env_not_ready "'whoami' is not installed"; return; fi
  exec_script
  assert_rc 0 || return 1
  local me; me="$(id -un 2>/dev/null)"
  assert_eq "$OUT" "$me" "whoami prints the current user" || return 1
}
c_groups() {  # groups
  exec_script
  if [ "${RC:-1}" != "0" ]; then
    case "$ERR" in
      *"cannot find name for group"*) skip_env_not_ready "host group database has no name for the current GID"; return;;
    esac
    assert_rc 0 || return 1
  fi
  [ -n "$OUT" ] || { _fail_case "groups produced no output"; return 1; }
}
c_touch() {  # touch hello
  exec_script
  assert_rc 0 || return 1
  assert_path_exists "$WORK/hello" || return 1
}
c_chmod_ux() {  # chmod u+x hello   644 -> 744
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/hello"; chmod 644 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 744)" || return 1
}
c_chmod_multi() {  # chmod ug+x,o+r hello   600 -> 714
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/hello"; chmod 600 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 714)" || return 1
}
c_chmod_ax() {  # chmod a+x hello   644 -> 755
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/hello"; chmod 644 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 755)" || return 1
}
c_chmod_007() {  # chmod 007 hello
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/hello"; chmod 644 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 007)" || return 1
}
c_chmod_753() {  # chmod 753 hello
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/hello"; chmod 644 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 753)" || return 1
}
c_chmod_ref() {  # chmod --reference=olleh hello
  if ! fs_honors_chmod; then skip_env_not_ready "filesystem does not honor chmod on files"; return; fi
  : > "$WORK/olleh"; chmod 750 "$WORK/olleh"
  : > "$WORK/hello"; chmod 644 "$WORK/hello"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/hello" "$(expected_mode 750)" || return 1
}
c_chmod_aX() {  # chmod a+X *   dir gains +x, plain non-exec file does NOT
  if ! fs_honors_dir_mode; then skip_env_not_ready "filesystem does not honor directory permission bits"; return; fi
  mkdir "$WORK/d"; chmod 700 "$WORK/d"
  : > "$WORK/f"; chmod 644 "$WORK/f"
  exec_script
  assert_rc 0 || return 1
  assert_mode "$WORK/d" "$(expected_mode 711)" || return 1
  assert_mode "$WORK/f" "$(expected_mode 644)" || return 1
}
c_mkdir_mode() {  # mkdir -m 751 dir_holberton
  if ! fs_honors_dir_mode; then skip_env_not_ready "filesystem does not honor directory permission bits"; return; fi
  exec_script
  assert_rc 0 || return 1
  assert_path_exists "$WORK/dir_holberton" || return 1
  assert_mode "$WORK/dir_holberton" "$(expected_mode 751)" || return 1
}

# ===========================================================================
# catalogue:  id | script-relpath | case-fn | skip-reason
# (exactly one of case-fn / skip-reason is set per row)
# ===========================================================================
CASES=(
  "0x00:0-current_working_directory|0x00-shell_basics/0-current_working_directory|c_pwd|"
  "0x00:1-listit|0x00-shell_basics/1-listit|c_ls|"
  "0x00:2-bring_me_home|0x00-shell_basics/2-bring_me_home|c_cd_home|"
  "0x00:3-listfiles|0x00-shell_basics/3-listfiles|c_ls_l|"
  "0x00:4-listmorefiles|0x00-shell_basics/4-listmorefiles|c_ls_al|"
  "0x00:5-listfilesdigitonly|0x00-shell_basics/5-listfilesdigitonly|c_ls_anl|"
  "0x00:6-firstdirectory|0x00-shell_basics/6-firstdirectory|c_mkdir_tmp|"
  "0x00:7-movethatfile|0x00-shell_basics/7-movethatfile|c_mv_tmp|"
  "0x00:8-firstdelete|0x00-shell_basics/8-firstdelete|c_rm_tmp|"
  "0x00:9-firstdirdeletion|0x00-shell_basics/9-firstdirdeletion|c_rmdir_tmp|"
  "0x00:10-back|0x00-shell_basics/10-back|c_cd_back|"
  "0x00:11-lists|0x00-shell_basics/11-lists|c_ls_boot|"
  "0x00:12-file_type|0x00-shell_basics/12-file_type|c_file_type|"
  "0x00:13-symbolic_link|0x00-shell_basics/13-symbolic_link|c_symlink|"
  "0x00:14-copy_html|0x00-shell_basics/14-copy_html|c_cp_html|"
  "0x00:15-lets_move|0x00-shell_basics/15-lets_move|c_lets_move|"
  "0x00:16-clean_emacs|0x00-shell_basics/16-clean_emacs|c_clean_emacs|"
  "0x00:17-tree|0x00-shell_basics/17-tree|c_tree|"
  "0x00:18-commas|0x00-shell_basics/18-commas|c_ls_commas|"
  "0x01:0-iam_betty|0x01-shell_permissions/0-iam_betty||requires root + interactive su"
  "0x01:1-who_am_i|0x01-shell_permissions/1-who_am_i|c_whoami|"
  "0x01:2-groups|0x01-shell_permissions/2-groups|c_groups|"
  "0x01:3-new_owner|0x01-shell_permissions/3-new_owner||requires root + user 'betty'"
  "0x01:4-empty|0x01-shell_permissions/4-empty|c_touch|"
  "0x01:5-execute|0x01-shell_permissions/5-execute|c_chmod_ux|"
  "0x01:6-multiple_permissions|0x01-shell_permissions/6-multiple_permissions|c_chmod_multi|"
  "0x01:7-everybody|0x01-shell_permissions/7-everybody|c_chmod_ax|"
  "0x01:8-James_Bond|0x01-shell_permissions/8-James_Bond|c_chmod_007|"
  "0x01:9-John_Doe|0x01-shell_permissions/9-John_Doe|c_chmod_753|"
  "0x01:10-mirror_permissions|0x01-shell_permissions/10-mirror_permissions|c_chmod_ref|"
  "0x01:11-directories_permissions|0x01-shell_permissions/11-directories_permissions|c_chmod_aX|"
  "0x01:12-directory_permissions|0x01-shell_permissions/12-directory_permissions|c_mkdir_mode|"
  "0x01:13-change_group|0x01-shell_permissions/13-change_group||requires root + group 'holberton'"
  "0x01:14-change_owner_and_group|0x01-shell_permissions/14-change_owner_and_group||requires root + users betty/holberton"
  "0x01:15-symbolic_link_permissions|0x01-shell_permissions/15-symbolic_link_permissions||requires root + users betty/holberton"
  "0x01:16-if_only|0x01-shell_permissions/16-if_only||requires root + users betty/guillaume"
  "0x01:100-Star_Wars|0x01-shell_permissions/100-Star_Wars||requires network (telnet)"
  "0x01:101-man_holberton|0x01-shell_permissions/101-man_holberton||man-page data, not an executable script"
)

main() {
  echo "Shell acceptance / diagnostic checks"
  echo "scope: 0x00-shell_basics, 0x01-shell_permissions  (normal user, no root, no network)"
  echo "note : some cases SKIP off-Ubuntu (e.g. /boot, symlinks, 'file'); SKIP is not failure"
  echo
  local row id script fn skip
  for row in "${CASES[@]}"; do
    IFS='|' read -r id script fn skip <<<"$row"
    run_case "$id" "$script" "$fn" "$skip"
  done
  print_summary
  if harness_exit_code; then exit 0; else exit 1; fi
}

# Run the catalogue only when executed directly; stay quiet when sourced.
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
  main "$@"
fi
