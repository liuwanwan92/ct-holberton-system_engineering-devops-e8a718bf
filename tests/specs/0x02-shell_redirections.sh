#!/usr/bin/env bash
# tests/specs/0x02-shell_redirections.sh — redirections, filters, find.
#
# stdin-reading filters are fed deterministic input (they would hang otherwise).
# Tasks that read /etc/passwd or /etc/ssh/sshd_config gate on their presence and
# assert STRUCTURE (not exact content), since that content differs per machine.

case_0x02_0()   { task "0x02-shell_redirections/0-hello_world"; desc 'echo "Hello, World"'
  run; expect_rc 0; expect_out_eq "Hello, World"; rerun_expect same; }

case_0x02_1()   { task "0x02-shell_redirections/1-confused_smiley"; desc "prints the confused smiley"
  run; expect_rc 0; expect_out_re '\(.*o\)'; rerun_expect same; }

case_0x02_2()   { task "0x02-shell_redirections/2-hellofile"; desc "cat /etc/passwd (env-specific content)"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re ':'; rerun_expect same; }

case_0x02_3()   { task "0x02-shell_redirections/3-twofiles"; desc "cat /etc/passwd /etc/hosts"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; rerun_expect same; }

case_0x02_4()   { task "0x02-shell_redirections/4-lastlines"; desc "tail /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re ':'; rerun_expect same; }

case_0x02_5()   { task "0x02-shell_redirections/5-firstlines"; desc "head /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re ':'; rerun_expect same; }

case_0x02_6()   { task "0x02-shell_redirections/6-third_line"; desc "head -n3 iacta | tail -1"
  seed 'printf "l1\nl2\nl3\nl4\n" > iacta'; run; expect_rc 0; expect_out_eq "l3"; rerun_expect same; }

case_0x02_7()   { task "0x02-shell_redirections/7-file"; desc "appends to an oddly-escaped filename in cwd"
  requires HAVE_WEIRD_FILENAMES; run; expect_rc 0; expect_sh "grep -qrF 'Holberton School' ."; rerun_expect same; }

case_0x02_8()   { task "0x02-shell_redirections/8-cwd_state"; desc "ls -la > ls_cwd_content (writes a file INTO cwd; lists itself)"
  seed 'touch marker'; run; expect_rc 0; expect_file ls_cwd_content
  expect_sh "grep -q marker ls_cwd_content"; expect_sh "grep -q ls_cwd_content ls_cwd_content"; rerun_expect same; }

case_0x02_9()   { task "0x02-shell_redirections/9-duplicate_last_line"; desc "tail -1 iacta >> iacta (grows the file)"
  seed 'printf "a\nb\nc\n" > iacta'; run; expect_rc 0; expect_grew iacta 4
  expect_sh 'test "$(tail -1 iacta)" = c'; rerun_expect same; }

case_0x02_10()  { task "0x02-shell_redirections/10-no_more_js"; desc "find . -name '*.js' -delete (only .js, recursively)"
  seed 'touch a.js keep.txt; mkdir d; touch d/c.js d/keep.md'
  run; expect_rc 0; expect_absent a.js; expect_absent d/c.js; expect_file keep.txt; expect_file d/keep.md; rerun_expect same; }

case_0x02_11()  { task "0x02-shell_redirections/11-directories"; desc "count subdirectories"
  seed 'mkdir -p a/b c'; run; expect_rc 0; expect_out_eq "3"; rerun_expect same; }

case_0x02_12()  { task "0x02-shell_redirections/12-newest_files"; desc "ls -t1 | head"
  seed 'touch one two three'; run; expect_rc 0; expect_out_re 'one|two|three'; rerun_expect same; }

case_0x02_13()  { task "0x02-shell_redirections/13-unique"; desc "sort | uniq -u"
  stdin_str $'a\nb\na\nc\nb\n'; run; expect_rc 0; expect_out_eq "c"; rerun_expect same; }

case_0x02_14()  { task "0x02-shell_redirections/14-findthatword"; desc "grep root /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re 'root'; rerun_expect same; }

case_0x02_15()  { task "0x02-shell_redirections/15-countthatword"; desc "count 'bin' lines in /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re '^[0-9]+$'; rerun_expect same; }

case_0x02_16()  { task "0x02-shell_redirections/16-whatsnext"; desc "grep -A3 root /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re 'root'; rerun_expect same; }

case_0x02_17()  { task "0x02-shell_redirections/17-hidethisword"; desc "grep -v bin /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_nre 'bin'; rerun_expect same; }

case_0x02_18()  { task "0x02-shell_redirections/18-letteronly"; desc "uppercase-starting lines of sshd_config"
  requires HAVE_SSHD_CONFIG; run; expect_rc 0; expect_out_re '^[A-Z]'; rerun_expect same; }

case_0x02_19()  { task "0x02-shell_redirections/19-AZ"; desc "tr Ac Ze"
  stdin_str $'Acdc\n'; run; expect_rc 0; expect_out_eq "Zede"; rerun_expect same; }

case_0x02_20()  { task "0x02-shell_redirections/20-hiago"; desc "tr -d cC"
  stdin_str $'Chicago\n'; run; expect_rc 0; expect_out_eq "hiago"; rerun_expect same; }

case_0x02_21()  { task "0x02-shell_redirections/21-reverse"; desc "rev"
  requires HAVE_REV; stdin_str $'Hello\n'; run; expect_rc 0; expect_out_eq "olleH"; rerun_expect same; }

case_0x02_22()  { task "0x02-shell_redirections/22-users_and_homes"; desc "user:home from /etc/passwd (structural)"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re '^[^:]+:'; rerun_expect same; }

case_0x02_100() { task "0x02-shell_redirections/100-empty_casks"; desc "find empty files/dirs"
  seed 'mkdir ed; touch ef; echo x > nf'; run; expect_rc 0; expect_out_re 'ef|ed'; rerun_expect same; }

case_0x02_101() { task "0x02-shell_redirections/101-gifs"; desc "list .gif basenames (no ext), sorted"
  requires HAVE_REV; seed 'touch a.gif b.gif c.txt'; run; expect_rc 0; expect_out_eq $'a\nb'; rerun_expect same; }

case_0x02_102() { task "0x02-shell_redirections/102-acrostic"; desc "first letter of each line -> word"
  stdin_str $'Apple\nBee\nCat\n'; run; expect_rc 0; expect_out_eq "ABC"; rerun_expect same; }

case_0x02_103() { task "0x02-shell_redirections/103-the_biggest_fan"; desc "top hosts from TSV (skip header)"
  requires HAVE_REV; stdin_str $'h1\th2\nalpha\tA\nalpha\tB\nbeta\tC\n'; run; expect_rc 0; expect_out_eq $'alpha\nbeta'; rerun_expect same; }

register_spec "0x02-shell_redirections" \
  case_0x02_0 case_0x02_1 case_0x02_2 case_0x02_3 case_0x02_4 case_0x02_5 case_0x02_6 \
  case_0x02_7 case_0x02_8 case_0x02_9 case_0x02_10 case_0x02_11 case_0x02_12 case_0x02_13 \
  case_0x02_14 case_0x02_15 case_0x02_16 case_0x02_17 case_0x02_18 case_0x02_19 case_0x02_20 \
  case_0x02_21 case_0x02_22 case_0x02_100 case_0x02_101 case_0x02_102 case_0x02_103
