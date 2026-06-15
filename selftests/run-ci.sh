#!/usr/bin/env bash
# selftests/run-ci.sh
# CI-layer runner. Runs the bats cases WITHOUT the live layer, parses TAP into a
# 3-state PASS/FAIL/SKIP summary, and exits 0/1/2. Reuses the real exercise
# scripts as black boxes (no reimplementation); per-test sandboxes live in the
# system temp, so the repo working tree is never mutated.
#
# Usage: run-ci.sh [--strict] [--twice] [--help]
#   --strict  Promote SKIP[CAP:*] and SKIP[ENV-DIRTY] to failures: a CI box is
#             expected to have these capabilities, and a dirty-env skip in our
#             own temp sandbox would be a harness bug. SKIP[LIVE] and
#             SKIP[PREREQ:*] remain tolerated (the live layer is opt-in).
#   --twice   Run the whole suite twice and diff the verdict columns. Proves the
#             suite does not pass once then flake on a consecutive run.
#   --help    Show this header.
#
# Exit codes: 0 = all pass (skips tolerated unless --strict trips),
#             1 = at least one failure (or a strict-promoted skip),
#             2 = no failures but at least one skip.

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASES="$HERE/cases"

STRICT=0; TWICE=0
for a in "$@"; do
  case "$a" in
    --strict)  STRICT=1 ;;
    --twice)   TWICE=1 ;;
    -h|--help) grep -E '^#( |$)' "$0" | sed 's/^#\( \|$\)//'; exit 0 ;;
    *) echo "run-ci.sh: unknown arg '$a' (try --help)" >&2; exit 2 ;;
  esac
done

if ! command -v bats >/dev/null 2>&1; then
  {
    echo "SKIP[PREREQ:bats] bats not found on PATH."
    echo "  install: https://bats-core.readthedocs.io"
    echo "           e.g. 'npm install -g bats', 'brew install bats-core', or your distro package."
  } >&2
  [ "$STRICT" = 1 ] && exit 1 || exit 2
fi

# Run the cases once, with the live layer explicitly OFF, emitting TAP.
run_once() { ( unset SELFTEST_LIVE; bats --tap "$CASES"/*.bats ); }

# Normalize the TAP verdict column (drop diagnostics, timing, and skip reasons)
# so --twice compares only ok/not-ok/skip status per test.
norm_tap() { grep -E '^(ok|not ok) ' "$1" | sed -E 's/ # skip .*/ # skip/'; }

VERDICT=0
classify() { # <tapfile>
  local tap="$1"
  local pass=0 fail=0 skip=0 strictfail=0
  local failed=() strict_skips=() line reason
  while IFS= read -r line; do
    case "$line" in
      "not ok "*) fail=$((fail + 1)); failed+=("${line#not ok }") ;;
      "ok "*)
        if printf '%s\n' "$line" | grep -q '# skip'; then
          skip=$((skip + 1))
          reason="$(printf '%s\n' "$line" | sed -n 's/.*# skip \(SKIP\[[^]]*\]\).*/\1/p')"
          case "$reason" in
            SKIP\[CAP:*|SKIP\[ENV-DIRTY\])
              if [ "$STRICT" = 1 ]; then
                strictfail=$((strictfail + 1)); strict_skips+=("${line#ok }")
              fi ;;
          esac
        else
          pass=$((pass + 1))
        fi ;;
    esac
  done < "$tap"

  echo "----- [CI SUMMARY] --------------------------------------------"
  printf '  PASS=%d  FAIL=%d  SKIP=%d%s\n' "$pass" "$fail" "$skip" \
    "$([ "$STRICT" = 1 ] && printf '  (strict)')"
  if [ "$fail" -gt 0 ]; then
    echo "  FAILED:"; printf '    %s\n' "${failed[@]}"
  fi
  if [ "$strictfail" -gt 0 ]; then
    echo "  STRICT-FAIL (skips promoted to failures):"; printf '    %s\n' "${strict_skips[@]}"
  fi
  echo "---------------------------------------------------------------"

  if   [ "$fail" -gt 0 ] || [ "$strictfail" -gt 0 ]; then VERDICT=1
  elif [ "$skip" -gt 0 ];                              then VERDICT=2
  else                                                      VERDICT=0
  fi
}

TMP1="$(mktemp)"; TMP2=""; DD=""
trap 'rm -f "$TMP1" "$TMP2" "$DD"' EXIT INT TERM

run_once > "$TMP1" || true     # bats exits nonzero on failures; we own the verdict
cat "$TMP1"
classify "$TMP1"

if [ "$TWICE" = 1 ]; then
  TMP2="$(mktemp)"; DD="$(mktemp)"
  run_once > "$TMP2" || true
  if diff <(norm_tap "$TMP1") <(norm_tap "$TMP2") > "$DD" 2>&1; then
    echo "[--twice] identical verdicts across two runs (no flake)."
  else
    { echo "[--twice] DIVERGENCE across runs:"; cat "$DD"; } >&2
    VERDICT=1
  fi
fi

exit "$VERDICT"
