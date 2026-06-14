#!/usr/bin/env bash
# tests/run.sh — entry point for the self-check / regression harness.
#
#   bash tests/run.sh [PROJECT ...] [--findings] [--lint] [--strict-findings]
#
#   (no args)         run all spec cases for 0x00–0x04, then the hygiene findings
#   PROJECT ...       restrict to one or more projects, e.g. 0x00  or  0x02-shell_redirections
#   --findings        print ONLY the read-only repo-hygiene findings and exit
#   --lint            run shellcheck over the in-scope scripts (skips cleanly if absent)
#   --strict-findings let hygiene findings influence the exit code
#   -h, --help        this help
#
# Exit code: 0 = all good; 1 = a script-level FAIL; 2 = a harness/setup ERROR.
# The harness NEVER modifies the repository — every script runs in a throwaway
# sandbox, launched via `bash <file>` (the exercises are committed without +x).

set -o pipefail

SELF="${BASH_SOURCE[0]}"
TESTS_DIR="$(cd "$(dirname "$SELF")" && pwd)"
REPO="$(cd "$TESTS_DIR/.." && pwd)"
export REPO

# shellcheck source=tests/lib/preflight.sh
. "$TESTS_DIR/lib/preflight.sh"
# shellcheck source=tests/lib/harness.sh
. "$TESTS_DIR/lib/harness.sh"
# shellcheck source=tests/lib/findings.sh
. "$TESTS_DIR/lib/findings.sh"

usage() { sed -n '2,18p' "$SELF" | sed 's/^# \{0,1\}//'; }

PROJECTS=(); MODE="run"; STRICT_FINDINGS=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --findings)        MODE="findings" ;;
    --lint)            MODE="lint" ;;
    --strict-findings) STRICT_FINDINGS=1 ;;
    -h|--help)         usage; exit 0 ;;
    -*)                echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    *)                 PROJECTS+=("$1") ;;
  esac
  shift
done

# Does case-project $1 match any requested PROJECT filter? (empty filter = all)
_wanted() {
  local proj="$1" a
  [ "${#PROJECTS[@]}" -eq 0 ] && return 0
  for a in "${PROJECTS[@]}"; do
    if [ "$proj" = "$a" ] || [ "${proj#"$a"-}" != "$proj" ] || [ "${proj%%-*}" = "$a" ]; then
      return 0
    fi
  done
  return 1
}

do_lint() {
  printf '%s== shellcheck (style guide is non-enforced; advisory) ==%s\n' "$C_BOLD" "$C_RESET"
  if ! command -v shellcheck >/dev/null 2>&1; then
    echo "  shellcheck not installed; skipping. (e.g. apt-get install shellcheck)"
    return 0
  fi
  local f files=()
  while IFS= read -r f; do
    head -1 "$REPO/$f" 2>/dev/null | grep -q '^#!' && files+=("$f")
  done < <(cd "$REPO" && git ls-files -- '0x00-*' '0x01-*' '0x02-*' '0x03-*' '0x04-*' 2>/dev/null)
  [ "${#files[@]}" -eq 0 ] && { echo "  no shebang scripts found in 0x00–0x04"; return 0; }
  ( cd "$REPO" && shellcheck -s bash "${files[@]}" ) && echo "  shellcheck: clean"
}

# -------------------------------- modes ------------------------------------
case "$MODE" in
  lint)
    do_lint
    exit 0
    ;;
  findings)
    collect_findings
    exit $(( STRICT_FINDINGS && FINDINGS_COUNT > 0 ? 1 : 0 ))
    ;;
esac

# -------------------------------- run --------------------------------------
preflight_detect
printf '%s%s self-check / regression harness %s\n' "$C_BOLD" "============" "$C_RESET"
preflight_report
echo

harness_init

# Load all specs (each calls register_spec). Sourced in 0x00..0x04 order.
for f in "$TESTS_DIR"/specs/*.sh; do
  [ -e "$f" ] || continue
  # shellcheck source=/dev/null
  . "$f"
done

cur_proj=""
ran_any=0
for entry in "${ALL_CASES[@]}"; do
  proj="${entry%%|*}"; fn="${entry#*|}"
  _wanted "$proj" || continue
  if [ "$proj" != "$cur_proj" ]; then
    harness_flush
    printf '\n%s%s%s\n' "$C_BOLD" "$proj" "$C_RESET"
    cur_proj="$proj"
  fi
  ran_any=1
  if declare -F "$fn" >/dev/null; then
    "$fn"
  else
    _CASE_STARTED=""; CUR_REL="$fn"; _print_result ERROR "$fn" "registered case function not defined"
    RESULTS+=("ERROR|$fn|registered case function not defined"); N_ERROR=$((N_ERROR + 1))
  fi
done
harness_flush

if [ "$ran_any" -eq 0 ]; then
  echo "No cases matched: ${PROJECTS[*]:-<all>}" >&2
  exit 2
fi

harness_summary
echo
collect_findings

code="$(harness_exit_code)"
if [ "$STRICT_FINDINGS" -eq 1 ] && [ "${FINDINGS_COUNT:-0}" -gt 0 ] && [ "$code" -eq 0 ]; then
  code=1
fi
exit "$code"
