#!/usr/bin/env bash
# selftests/run-live.sh
# LIVE-layer runner (opt-in). The live exercise scripts use hardcoded shared
# paths (/tmp/holberton, /tmp/betty, /tmp/u, /var/run/*.pid), so the layer is
# inherently serial: this runner takes an exclusive lock, exports
# SELFTEST_LIVE=1, runs the same bats cases, and maps TAP to a 3-state summary.
# It touches REAL /tmp and /var/run -- run it on a throwaway Linux box (root
# recommended for the /var/run cases). The CWD-relative parts still sandbox in
# the system temp; the owned-fixture guard refuses to clobber pre-existing paths.
#
# Usage: run-live.sh [--strict] [--help]
#   --strict  Promote ANY remaining skip (CAP / ENV-DIRTY / PREREQ) to a
#             failure. You explicitly asked for the live layer, so unmet
#             prerequisites (no root, missing users/groups, locked) are failures.
#   --help    Show this header.
#
# Exit codes: 0 = all pass, 1 = a failure (or a strict-promoted skip),
#             2 = no failures but at least one skip.

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASES="$HERE/cases"
LOCK="${TMPDIR:-/tmp}/.selftest.lock"

STRICT=0
for a in "$@"; do
  case "$a" in
    --strict)  STRICT=1 ;;
    -h|--help) grep -E '^#( |$)' "$0" | sed 's/^#\( \|$\)//'; exit 0 ;;
    *) echo "run-live.sh: unknown arg '$a' (try --help)" >&2; exit 2 ;;
  esac
done

if ! command -v bats >/dev/null 2>&1; then
  echo "SKIP[PREREQ:bats] bats not found on PATH (see run-ci.sh --help for install)." >&2
  [ "$STRICT" = 1 ] && exit 1 || exit 2
fi

# Serialize live runs with an atomic mkdir lock; release it on exit.
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "SKIP[PREREQ:locked] another live run holds $LOCK (remove it if stale)." >&2
  [ "$STRICT" = 1 ] && exit 1 || exit 2
fi

TMP1="$(mktemp)"
trap 'rm -f "$TMP1"; rmdir "$LOCK" 2>/dev/null' EXIT INT TERM

( export SELFTEST_LIVE=1; bats --tap "$CASES"/*.bats ) > "$TMP1" || true
cat "$TMP1"

pass=0; fail=0; skip=0; strictfail=0
failed=(); strict_skips=(); line=""
while IFS= read -r line; do
  case "$line" in
    "not ok "*) fail=$((fail + 1)); failed+=("${line#not ok }") ;;
    "ok "*)
      if printf '%s\n' "$line" | grep -q '# skip'; then
        skip=$((skip + 1))
        # Under --strict, every remaining skip is a failure: you asked for live.
        if [ "$STRICT" = 1 ]; then strictfail=$((strictfail + 1)); strict_skips+=("${line#ok }"); fi
      else
        pass=$((pass + 1))
      fi ;;
  esac
done < "$TMP1"

echo "----- [LIVE SUMMARY] ------------------------------------------"
printf '  PASS=%d  FAIL=%d  SKIP=%d%s\n' "$pass" "$fail" "$skip" \
  "$([ "$STRICT" = 1 ] && printf '  (strict)')"
if [ "$fail" -gt 0 ]; then
  echo "  FAILED:"; printf '    %s\n' "${failed[@]}"
fi
if [ "$strictfail" -gt 0 ]; then
  echo "  STRICT-FAIL (skips promoted to failures):"; printf '    %s\n' "${strict_skips[@]}"
fi
echo "---------------------------------------------------------------"

if   [ "$fail" -gt 0 ] || [ "$strictfail" -gt 0 ]; then exit 1
elif [ "$skip" -gt 0 ];                              then exit 2
else                                                      exit 0
fi
