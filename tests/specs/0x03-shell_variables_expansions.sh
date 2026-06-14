#!/usr/bin/env bash
# tests/specs/0x03-shell_variables_expansions.sh — variables & expansions.
#
# Env-var tasks MUST have their variable set, otherwise the arithmetic errors out
# and a "passing" run would be a false green. Each sets the var via with_env.

case_0x03_0()   { task "0x03-shell_variables_expansions/0-alias"; desc 'alias ls="rm *" (defined only; latent footgun if sourced)'
  run; expect_rc 0; expect_out_empty; rerun_expect same; }

case_0x03_1()   { task "0x03-shell_variables_expansions/1-hello_you"; desc "echo hello \$USER"
  run; expect_rc 0; expect_out_eq "hello holberton"; rerun_expect same; }

case_0x03_2()   { task "0x03-shell_variables_expansions/2-path"; desc "export PATH=\$PATH:/action (no stdout)"
  run; expect_rc 0; expect_out_empty; rerun_expect same; }

case_0x03_3()   { task "0x03-shell_variables_expansions/3-paths"; desc "count PATH entries"
  run; expect_rc 0; expect_out_re '^[0-9]+$'; rerun_expect same; }

case_0x03_4()   { task "0x03-shell_variables_expansions/4-global_variables"; desc "printenv"
  run; expect_rc 0; expect_out_re 'HOME='; rerun_expect same; }

case_0x03_5()   { task "0x03-shell_variables_expansions/5-local_variables"; desc "set (lists volatile vars like RANDOM/SECONDS; not idempotent)"
  run; expect_rc 0; expect_out_re 'PATH='; }

case_0x03_6()   { task "0x03-shell_variables_expansions/6-create_local_variable"; desc 'BETTY="Holberton" (no stdout)'
  run; expect_rc 0; expect_out_empty; rerun_expect same; }

case_0x03_7()   { task "0x03-shell_variables_expansions/7-create_global_variable"; desc 'export HOLBERTON="Betty" (no stdout)'
  run; expect_rc 0; expect_out_empty; rerun_expect same; }

case_0x03_8()   { task "0x03-shell_variables_expansions/8-true_knowledge"; desc "128 + \$TRUEKNOWLEDGE"
  with_env TRUEKNOWLEDGE=63; run; expect_rc 0; expect_out_eq "191"; rerun_expect same; }

case_0x03_9()   { task "0x03-shell_variables_expansions/9-divide_and_rule"; desc "\$POWER / \$DIVIDE"
  with_env POWER=8 DIVIDE=2; run; expect_rc 0; expect_out_eq "4"; rerun_expect same; }

case_0x03_10()  { task "0x03-shell_variables_expansions/10-love_exponent_breath"; desc "\$BREATH ** \$LOVE"
  with_env BREATH=4 LOVE=3; run; expect_rc 0; expect_out_eq "64"; rerun_expect same; }

case_0x03_11()  { task "0x03-shell_variables_expansions/11-binary_to_decimal"; desc "2#\$BINARY"
  with_env BINARY=10100; run; expect_rc 0; expect_out_eq "20"; rerun_expect same; }

case_0x03_12()  { task "0x03-shell_variables_expansions/12-combinations"; desc "all 2-letter combos except 'oo' (675 lines)"
  run; expect_rc 0; expect_out_re '^aa$'; expect_out_nre '^oo$'; expect_out_lines 675; rerun_expect same; }

case_0x03_13()  { task "0x03-shell_variables_expansions/13-print_float"; desc "printf %.2f \$NUM"
  with_env NUM=3.14159; run; expect_rc 0; expect_out_eq "3.14"; rerun_expect same; }

case_0x03_14()  { task "0x03-shell_variables_expansions/14-decimal_to_hexadecimal"; desc "printf %x \$DECIMAL"
  with_env DECIMAL=255; run; expect_rc 0; expect_out_eq "ff"; rerun_expect same; }

case_0x03_100() { task "0x03-shell_variables_expansions/100-rot13"; desc "rot13"
  stdin_str $'Hello\n'; run; expect_rc 0; expect_out_eq "Uryyb"; rerun_expect same; }

case_0x03_101() { task "0x03-shell_variables_expansions/101-odd"; desc "print odd lines (paste - - | cut -f1)"
  stdin_str $'1\n2\n3\n4\n5\n'; run; expect_rc 0; expect_out_eq $'1\n3\n5'; rerun_expect same; }

case_0x03_102() { task "0x03-shell_variables_expansions/102-water_and_stir"; desc "base-5 puzzle (structural assert)"
  with_env WATER=water STIR=stir; run; expect_rc 0; expect_out_re '^[behlnort]+$'; rerun_expect same; }

register_spec "0x03-shell_variables_expansions" \
  case_0x03_0 case_0x03_1 case_0x03_2 case_0x03_3 case_0x03_4 case_0x03_5 case_0x03_6 \
  case_0x03_7 case_0x03_8 case_0x03_9 case_0x03_10 case_0x03_11 case_0x03_12 case_0x03_13 \
  case_0x03_14 case_0x03_100 case_0x03_101 case_0x03_102
