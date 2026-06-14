#!/usr/bin/env bash
# tests/specs/0x01-shell_permissions.sh — chmod/chgrp/chown.
#
# Mode-only tasks gate on HAVE_MODE_BITS (so they SKIP with a clear reason on
# platforms where mode bits aren't observable, rather than reporting a hollow
# PASS). Ownership tasks gate on root + the required users/groups. On a clean
# Ubuntu/Docker root with betty/guillaume/holberton created, these flip to PASS.
# 101-man_holberton is troff (not a script) and is intentionally excluded.

case_0x01_0()  { task "0x01-shell_permissions/0-iam_betty"; desc "su betty (interactive; needs root+user)"
  requires IS_ROOT HAVE_USER_betty; timeout_s 5; run; expect_rc 0; rerun_expect same; }

case_0x01_1()  { task "0x01-shell_permissions/1-who_am_i"; desc "whoami (output is machine-specific)"
  run; expect_rc 0; expect_out_re '.'; rerun_expect same; }

case_0x01_2()  { task "0x01-shell_permissions/2-groups"; desc "groups (output is machine-specific)"
  requires HAVE_GROUPS_CMD; run; expect_rc 0; rerun_expect same; }

case_0x01_3()  { task "0x01-shell_permissions/3-new_owner"; desc "chown betty hello"
  requires HAVE_CHOWN_EFFECT HAVE_USER_betty; seed 'touch hello'
  run; expect_rc 0; expect_owner hello betty; rerun_expect same; }

case_0x01_4()  { task "0x01-shell_permissions/4-empty"; desc "touch hello"
  run; expect_rc 0; expect_file hello; rerun_expect same; }

case_0x01_5()  { task "0x01-shell_permissions/5-execute"; desc "chmod u+x hello (644 -> 744)"
  requires HAVE_MODE_BITS; seed 'touch hello; chmod 644 hello'
  run; expect_rc 0; expect_mode hello 744; rerun_expect same; }

case_0x01_6()  { task "0x01-shell_permissions/6-multiple_permissions"; desc "chmod ug+x,o+r hello (644 -> 754)"
  requires HAVE_MODE_BITS; seed 'touch hello; chmod 644 hello'
  run; expect_rc 0; expect_mode hello 754; rerun_expect same; }

case_0x01_7()  { task "0x01-shell_permissions/7-everybody"; desc "chmod a+x hello (644 -> 755)"
  requires HAVE_MODE_BITS; seed 'touch hello; chmod 644 hello'
  run; expect_rc 0; expect_mode hello 755; rerun_expect same; }

case_0x01_8()  { task "0x01-shell_permissions/8-James_Bond"; desc "chmod 007 hello"
  requires HAVE_MODE_BITS; seed 'touch hello'
  run; expect_rc 0; expect_mode hello 007; rerun_expect same; }

case_0x01_9()  { task "0x01-shell_permissions/9-John_Doe"; desc "chmod 753 hello"
  requires HAVE_MODE_BITS; seed 'touch hello'
  run; expect_rc 0; expect_mode hello 753; rerun_expect same; }

case_0x01_10() { task "0x01-shell_permissions/10-mirror_permissions"; desc "chmod --reference=olleh hello"
  requires HAVE_MODE_BITS; seed 'touch hello olleh; chmod 642 olleh; chmod 600 hello'
  run; expect_rc 0; expect_mode hello 642; rerun_expect same; }

case_0x01_11() { task "0x01-shell_permissions/11-directories_permissions"; desc "chmod a+X * (dirs get +x, files unchanged)"
  requires HAVE_MODE_BITS; seed 'mkdir d; touch f; chmod 644 d; chmod 644 f'
  run; expect_rc 0; expect_mode d 755; expect_mode f 644; rerun_expect same; }

case_0x01_12() { task "0x01-shell_permissions/12-directory_permissions"; desc "mkdir -m 751 dir_holberton (non-idempotent)"
  requires HAVE_MODE_BITS; run; expect_rc 0; expect_dir dir_holberton; expect_mode dir_holberton 751; rerun_expect fail; }

case_0x01_13() { task "0x01-shell_permissions/13-change_group"; desc "chgrp holberton hello (needs root + group)"
  requires HAVE_CHGRP_EFFECT HAVE_GROUP_holberton; seed 'touch hello'
  run; expect_rc 0; expect_group hello holberton; rerun_expect same; }

case_0x01_14() { task "0x01-shell_permissions/14-change_owner_and_group"; desc "chown -R betty:holberton ./ (recursive — blast radius)"
  requires HAVE_CHOWN_EFFECT HAVE_USER_betty HAVE_GROUP_holberton; seed 'touch a; mkdir d; touch d/b'
  run; expect_rc 0; expect_owner a betty; expect_group a holberton; expect_owner d/b betty; rerun_expect same; }

case_0x01_15() { task "0x01-shell_permissions/15-symbolic_link_permissions"; desc "chown -h betty:holberton _hello (symlink)"
  requires HAVE_CHOWN_EFFECT HAVE_USER_betty HAVE_GROUP_holberton HAVE_SYMLINK; seed 'touch t; ln -s t _hello'
  run; expect_rc 0; rerun_expect same; }

case_0x01_16() { task "0x01-shell_permissions/16-if_only"; desc "chown betty --from=guillaume hello (conditional)"
  requires HAVE_CHOWN_EFFECT HAVE_USER_betty HAVE_USER_guillaume; seed 'touch hello'
  run; expect_rc 0; rerun_expect same; }

case_0x01_100() { task "0x01-shell_permissions/100-Star_Wars"; desc "telnet towel.blinkenlights.nl (external host; may FAIL if down)"
  requires HAVE_TELNET; timeout_s 5; run; expect_rc 0; rerun_expect same; }

register_spec "0x01-shell_permissions" \
  case_0x01_0 case_0x01_1 case_0x01_2 case_0x01_3 case_0x01_4 case_0x01_5 case_0x01_6 \
  case_0x01_7 case_0x01_8 case_0x01_9 case_0x01_10 case_0x01_11 case_0x01_12 case_0x01_13 \
  case_0x01_14 case_0x01_15 case_0x01_16 case_0x01_100
