#!/usr/bin/env bash
# tests/specs/0x00-shell_basics.sh — pwd/ls/cp/mv/rm/ln, the /tmp chain, symlinks.

case_0x00_0()  { task "0x00-shell_basics/0-current_working_directory"; desc "pwd prints the sandbox cwd"
  run; expect_rc 0; expect_out_eq "$(cd "$CASE_DIR" && pwd)"; rerun_expect same; }

case_0x00_1()  { task "0x00-shell_basics/1-listit"; desc "ls lists cwd"
  seed 'touch alpha'; run; expect_rc 0; expect_out_re 'alpha'; rerun_expect same; }

case_0x00_2()  { task "0x00-shell_basics/2-bring_me_home"; desc "cd to HOME (no stdout)"
  run; expect_rc 0; expect_out_empty; rerun_expect same; }

case_0x00_3()  { task "0x00-shell_basics/3-listfiles"; desc "ls -l"
  seed 'touch beta'; run; expect_rc 0; expect_out_re 'beta'; rerun_expect same; }

case_0x00_4()  { task "0x00-shell_basics/4-listmorefiles"; desc "ls -la (hidden + ..)"
  seed 'touch gamma'; run; expect_rc 0; expect_out_re '\.\.'; expect_out_re 'gamma'; rerun_expect same; }

case_0x00_5()  { task "0x00-shell_basics/5-listfilesdigitonly"; desc "ls -anl (numeric ids)"
  seed 'touch delta'; run; expect_rc 0; expect_out_re '^total'; rerun_expect same; }

case_0x00_6()  { task "0x00-shell_basics/6-firstdirectory"; desc "mkdir /tmp/holberton (non-idempotent)"
  tmp_claim /tmp/holberton; run; expect_rc 0; expect_dir /tmp/holberton; rerun_expect fail; }

case_0x00_7()  { task "0x00-shell_basics/7-movethatfile"; desc "mv /tmp/betty -> /tmp/holberton/"
  tmp_claim /tmp/betty /tmp/holberton; seed 'mkdir -p /tmp/holberton; echo x > /tmp/betty'
  run; expect_rc 0; expect_file /tmp/holberton/betty; expect_absent /tmp/betty; rerun_expect fail; }

case_0x00_8()  { task "0x00-shell_basics/8-firstdelete"; desc "rm /tmp/holberton/betty (non-idempotent)"
  tmp_claim /tmp/holberton; seed 'mkdir -p /tmp/holberton; echo x > /tmp/holberton/betty'
  run; expect_rc 0; expect_absent /tmp/holberton/betty; rerun_expect fail; }

case_0x00_9()  { task "0x00-shell_basics/9-firstdirdeletion"; desc "rmdir /tmp/holberton (non-idempotent)"
  tmp_claim /tmp/holberton; seed 'mkdir -p /tmp/holberton'
  run; expect_rc 0; expect_absent /tmp/holberton; rerun_expect fail; }

case_0x00_10() { task "0x00-shell_basics/10-back"; desc "cd - (DEPENDS on \$OLDPWD being set)"
  with_env "OLDPWD=$CASE_HOME"; run; expect_rc 0; expect_out_eq "$CASE_HOME"; rerun_expect same; }

case_0x00_11() { task "0x00-shell_basics/11-lists"; desc "ls -al . .. /boot (reads system /boot)"
  requires HAVE_BOOT; run; expect_rc 0; expect_out_re '\.\.'; rerun_expect same; }

case_0x00_12() { task "0x00-shell_basics/12-file_type"; desc "file /tmp/iamafile"
  requires HAVE_FILE_CMD; tmp_claim /tmp/iamafile; seed 'printf "plain text\n" > /tmp/iamafile'
  run; expect_rc 0; expect_out_re 'text|ASCII'; rerun_expect same; }

case_0x00_13() { task "0x00-shell_basics/13-symbolic_link"; desc "ln -s /bin/ls __ls__ (non-idempotent)"
  run; expect_rc 0; expect_symlink __ls__; rerun_expect fail; }

case_0x00_14() { task "0x00-shell_basics/14-copy_html"; desc "cp -u *.html .. (copies into PARENT dir — pollution)"
  seed 'echo "<a>" > a.html; echo "<b>" > b.html'
  run; expect_rc 0; expect_file a.html; expect_sh 'test -f ../a.html'; expect_sh 'test -f ../b.html'; rerun_expect same; }

case_0x00_15() { task "0x00-shell_basics/15-lets_move"; desc "mv [[:upper:]]* /tmp/u/ (globs every uppercase name)"
  tmp_claim /tmp/u; seed 'mkdir -p /tmp/u; touch Apple Banana lower'
  run; expect_rc 0; expect_file /tmp/u/Apple; expect_file /tmp/u/Banana; expect_file lower; expect_absent Apple; rerun_expect fail; }

case_0x00_16() { task "0x00-shell_basics/16-clean_emacs"; desc "rm *~ (deletes all backups in cwd)"
  seed 'touch "foo~" "bar~" keep'
  run; expect_rc 0; expect_absent "foo~"; expect_absent "bar~"; expect_file keep; rerun_expect fail; }

case_0x00_17() { task "0x00-shell_basics/17-tree"; desc "mkdir -p welcome/to/holberton (idempotent)"
  run; expect_rc 0; expect_dir welcome/to/holberton; rerun_expect same; }

case_0x00_18() { task "0x00-shell_basics/18-commas"; desc "ls -ampv (comma-separated)"
  seed 'touch x y z'; run; expect_rc 0; expect_out_re ','; rerun_expect same; }

register_spec "0x00-shell_basics" \
  case_0x00_0 case_0x00_1 case_0x00_2 case_0x00_3 case_0x00_4 case_0x00_5 case_0x00_6 \
  case_0x00_7 case_0x00_8 case_0x00_9 case_0x00_10 case_0x00_11 case_0x00_12 case_0x00_13 \
  case_0x00_14 case_0x00_15 case_0x00_16 case_0x00_17 case_0x00_18
