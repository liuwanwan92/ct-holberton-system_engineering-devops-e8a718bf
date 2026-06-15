#!/usr/bin/env bash
# tests/regression_batch_isolation.sh
#
# Reproduces the reported symptom — a case that PASSES when run alone but FAILS
# when run as part of a batch — and proves the hardened harness is immune to it.
#
# It runs the SAME pollution-prone cases two ways:
#   1) through a deliberately NAIVE shared-state runner (one working dir, no
#      isolation, shared /tmp) -> the batch-only false positive appears;
#   2) through the hardened isolated runner from run_checks.sh -> stays green.
#
# Verdict: the naive run MUST reproduce a spurious failure, and the hardened run
# MUST stay green. If isolation ever regresses, the hardened side starts failing
# like the naive one and this test exits non-zero.

set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Pulls in the harness engine and the c_* case bodies WITHOUT running the catalogue.
. "$HERE/run_checks.sh"

echo "Regression: batch-run isolation (reproduces 'passes alone, fails in batch')"
echo

naive_spurious_fail=0

# ---------------------------------------------------------------------------
# 1) NAIVE shared-state runner — the broken pattern we are guarding against
# ---------------------------------------------------------------------------
echo "1) naive shared-state runner (no per-case isolation)"

# Scenario A — listing pollution (maps to the 'listing' tasks + 'unhelpful diff')
naive_dir="$(mktemp -d)"
(
  cd "$naive_dir" || exit 1
  : > alpha; : > beta
  clean_listing="$(ls)"
  bash "$REPO_ROOT/0x00-shell_basics/17-tree" >/dev/null 2>&1   # a PRIOR case creates welcome/
  dirty_listing="$(ls)"
  if [ "$clean_listing" != "$dirty_listing" ]; then
    echo "   '1-listit' would FAIL only because a previous case left state behind:"
    diff <(printf '%s\n' "$clean_listing") <(printf '%s\n' "$dirty_listing") | sed 's/^/      /'
    exit 7
  fi
  exit 0
)
[ $? -eq 7 ] && naive_spurious_fail=1

# Scenario C — /tmp/holberton collision (only when the path is clean; we never
# touch a pre-existing real /tmp/holberton)
if [ ! -e /tmp/holberton ]; then
  err="$(mktemp)"
  bash "$REPO_ROOT/0x00-shell_basics/6-firstdirectory" >/dev/null 2>&1   # first batch run
  if ! bash "$REPO_ROOT/0x00-shell_basics/6-firstdirectory" >/dev/null 2>"$err"; then  # second run
    echo "   '6-firstdirectory' would FAIL on a second batch run:"
    sed 's/^/      /' "$err"
    naive_spurious_fail=1
  fi
  rm -f "$err"
  rmdir /tmp/holberton 2>/dev/null
else
  echo "   (skipped /tmp/holberton collision scenario: path pre-exists; left untouched)"
fi
rm -rf "$naive_dir"
echo

# ---------------------------------------------------------------------------
# 2) HARDENED isolated runner — same cases, each in its own sandbox
# ---------------------------------------------------------------------------
echo "2) hardened isolated runner (same cases, must stay green)"
pre_fail=$FAIL_COUNT
run_case "regression:17-tree"   "0x00-shell_basics/17-tree"  c_tree ""
run_case "regression:1-listit"  "0x00-shell_basics/1-listit" c_ls   ""
if [ ! -e /tmp/holberton ]; then
  run_case "regression:6-firstdirectory(run#1)" "0x00-shell_basics/6-firstdirectory" c_mkdir_tmp ""
  run_case "regression:6-firstdirectory(run#2)" "0x00-shell_basics/6-firstdirectory" c_mkdir_tmp ""
fi
hardened_new_fail=$(( FAIL_COUNT - pre_fail ))
echo

# ---------------------------------------------------------------------------
# verdict
# ---------------------------------------------------------------------------
echo "── regression verdict ──"
rc=0
if [ "$naive_spurious_fail" -eq 1 ]; then
  echo "PASS  reproduced the batch-only false positive with the naive runner"
else
  echo "FAIL  could not reproduce the batch-only false positive (test is no longer meaningful)"
  rc=1
fi
if [ "$hardened_new_fail" -eq 0 ]; then
  echo "PASS  hardened isolated runner stayed green for the same cases (isolation holds)"
else
  echo "FAIL  hardened isolated runner had $hardened_new_fail failure(s) -> ISOLATION REGRESSED"
  rc=1
fi
exit $rc
