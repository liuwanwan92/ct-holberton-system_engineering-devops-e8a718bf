#!/usr/bin/env bash
# tests/specs/0x04-loops_conditions_and_parsing.sh — loops, conditions, parsing.
#
# 7-clock is a FIXED 0–12h × 1–59m nested loop (NOT current-time dependent), so
# its 780-line output is asserted exactly. Apache-log tasks are fed a seeded log.

case_0x04_1()   { task "0x04-loops_conditions_and_parsing/1-for_holberton_school"; desc "for: 10x"
  run; expect_rc 0; expect_out_lines 10; expect_out_re 'Holberton School'; rerun_expect same; }

case_0x04_2()   { task "0x04-loops_conditions_and_parsing/2-while_holberton_school"; desc "while: 10x"
  run; expect_rc 0; expect_out_lines 10; rerun_expect same; }

case_0x04_3()   { task "0x04-loops_conditions_and_parsing/3-until_holberton_school"; desc "until: 10x"
  run; expect_rc 0; expect_out_lines 10; rerun_expect same; }

case_0x04_4()   { task "0x04-loops_conditions_and_parsing/4-if_9_say_hi"; desc "10x + Hi after 9th (11 lines)"
  run; expect_rc 0; expect_out_lines 11; expect_out_re 'Hi'; rerun_expect same; }

case_0x04_5()   { task "0x04-loops_conditions_and_parsing/5-4_bad_luck_8_is_your_chance"; desc "bad luck @4, good luck @8"
  run; expect_rc 0; expect_out_lines 10; expect_out_re 'bad luck'; expect_out_re 'good luck'; rerun_expect same; }

case_0x04_6()   { task "0x04-loops_conditions_and_parsing/6-superstitious_numbers"; desc "1..20 + 3 messages (23 lines)"
  run; expect_rc 0; expect_out_lines 23; expect_out_re 'bad luck from China'; rerun_expect same; }

case_0x04_7()   { task "0x04-loops_conditions_and_parsing/7-clock"; desc "fixed 0-12h x 1-59m (780 lines, deterministic)"
  timeout_s 20; run; expect_rc 0; expect_out_lines 780; expect_out_re '^Hour: 0$'; rerun_expect same; }

case_0x04_8()   { task "0x04-loops_conditions_and_parsing/8-for_ls"; desc "ls names, cut field after first '-'"
  seed 'touch 0-aaa 1-bbb plain'; run; expect_rc 0; expect_out_eq $'aaa\nbbb\nplain'; rerun_expect same; }

case_0x04_9()   { task "0x04-loops_conditions_and_parsing/9-to_file_or_not_to_file"; desc "exists + non-empty + regular file"
  seed 'echo data > holbertonschool'; run; expect_rc 0
  expect_out_re 'file exists'; expect_out_re 'not empty'; expect_out_re 'regular file'; rerun_expect same; }

case_0x04_9b()  { task "0x04-loops_conditions_and_parsing/9-to_file_or_not_to_file"; desc "absent file -> 'does not exist'"
  run; expect_rc 0; expect_out_re 'does not exist'; rerun_expect same; }

case_0x04_10()  { task "0x04-loops_conditions_and_parsing/10-fizzbuzz"; desc "FizzBuzz 1..100 (100 lines)"
  run; expect_rc 0; expect_out_lines 100; expect_out_re '^FizzBuzz$'; expect_out_re '^Fizz$'; expect_out_re '^Buzz$'; rerun_expect same; }

case_0x04_100() { task "0x04-loops_conditions_and_parsing/100-read_and_cut"; desc "read /etc/passwd, cut fields"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re ':'; rerun_expect same; }

case_0x04_101() { task "0x04-loops_conditions_and_parsing/101-tell_the_story_of_passwd"; desc "story from /etc/passwd"
  requires HAVE_ETC_PASSWD_NONEMPTY; run; expect_rc 0; expect_out_re 'gang'; rerun_expect same; }

case_0x04_102() { task "0x04-loops_conditions_and_parsing/102-lets_parse_apache_logs"; desc "awk IP + status from log"
  seed 'printf "%s\n%s\n" "1.2.3.4 - - [10/Oct/2000:13:55:36 -0700] \"GET /a HTTP/1.0\" 200 2326" "5.6.7.8 - - [10/Oct/2000:13:55:37 -0700] \"GET /b HTTP/1.0\" 404 12" > apache-access.log'
  run; expect_rc 0; expect_out_re '1\.2\.3\.4 200'; rerun_expect same; }

case_0x04_103() { task "0x04-loops_conditions_and_parsing/103-dig_the-data"; desc "count + sort IP/status from log"
  seed 'printf "%s\n%s\n%s\n" "1.2.3.4 - - [d1 -0700] \"GET /a HTTP/1.0\" 200 1" "1.2.3.4 - - [d2 -0700] \"GET /a HTTP/1.0\" 200 1" "5.6.7.8 - - [d3 -0700] \"GET /b HTTP/1.0\" 404 1" > apache-access.log'
  run; expect_rc 0; expect_out_re '2 1\.2\.3\.4 200'; rerun_expect same; }

register_spec "0x04-loops_conditions_and_parsing" \
  case_0x04_1 case_0x04_2 case_0x04_3 case_0x04_4 case_0x04_5 case_0x04_6 case_0x04_7 \
  case_0x04_8 case_0x04_9 case_0x04_9b case_0x04_10 case_0x04_100 case_0x04_101 case_0x04_102 case_0x04_103
