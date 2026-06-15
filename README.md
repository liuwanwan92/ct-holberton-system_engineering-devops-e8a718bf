## Bash Shell Scripts :octocat:
> Each repository in this folder illustrates an essential concept of DevOps.

### Built with
* CLI
* Bash scripts
* Puppet
* Nginx servers, HAProxy Load Balancers
* MySQL, SQLAlchemy
* OS: Ubuntu 14.04 LTS
* Style guidelines: [Shellscript for Bash](https://github.com/koalaman/shellcheck)

### Local acceptance / 本地验收

Run the full suite (modules + regression):
```bash
bash check.sh
```

Run individual modules:
```bash
bash check.sh basics          # 0x00-shell_basics
bash check.sh permissions     # 0x01-shell_permissions
bash check.sh redirections    # 0x02-shell_redirections
bash check.sh variables       # 0x03-shell_variables_expansions
bash check.sh regression      # regression test only
```

Flags:
- `-v` / `--verbose` — keep failed sandboxes for inspection
- `-h` / `--help` — show usage

Environment variables:
- `CHECK_KEEP_SANDBOX=1` — same as `-v`, preserve failed sandbox dirs
- `CHECK_LOG_DIR=path` — custom log directory (default `tests/log`)

#### Interpreting results

Each test case prints PASS / FAIL / SKIP. On failure the framework dumps:
- **stdout / stderr** — the script's actual output
- **sandbox ls -la** — filesystem snapshot at failure time
- **diff** — expected vs actual output
- **排查思路** — hints to distinguish:
  - *脚本写错* → check the diff and the script source
  - *环境没准备好* → check if fixtures are missing in sandbox ls
  - *环境被污染* → compare sandbox ls between solo and batch runs

#### Regression test

`bash check.sh regression` reproduces the "batch-run false failure" pattern:
1. **Demo A** (no isolation): runs `pwd`/`ls`/`find` in a shared directory → leftover files from one test pollute the next → expected failures
2. **Demo B** (sandbox isolation): re-runs the same checks in per-test temp dirs → all pass

This proves that the framework's per-test sandbox isolation prevents the cross-test pollution that caused the original batch-run false failures.

#### Adding new test cases

See `tests/lib.sh` for the full API. Minimal example:
```bash
start_case "描述" "0x00-shell_basics/1-listit"
run_script
assert_exit_code 0
assert_output_contains "expected_substring"
end_case
```

Available assertions: `assert_exit_code`, `assert_output_equals`, `assert_output_contains`, `assert_output_matches`, `assert_output_empty`, `assert_file_exists`, `assert_file_not_exists`, `assert_dir_exists`, `assert_file_perm`, `assert_is_symlink`, `assert_stderr_contains`.

Use `set_stdin "data"` before `run_script` to provide stdin input.

### Authors
Melissa Ng [![M](https://upload.wikimedia.org/wikipedia/fr/thumb/c/c8/Twitter_Bird.svg/30px-Twitter_Bird.svg.png)](https://twitter.com/MelissaNg__)

