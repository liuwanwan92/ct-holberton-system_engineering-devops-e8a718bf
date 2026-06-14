#!/usr/bin/env bash
# tests/repro/03-11-binary_to_decimal_env.sh
# Reproduce: 0x03-shell_variables_expansions/11-binary_to_decimal  (`echo $(( 2#$BINARY ))`)
# Hazard: depends on the env var $BINARY. With it set the script works; with it
# UNSET the arithmetic errors out — a `./11-binary_to_decimal` that "looks fine"
# in the author's shell (where BINARY happens to be set) breaks in a clean shell.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
REL="0x03-shell_variables_expansions/11-binary_to_decimal"
SBX="$(mktemp -d "${TMPDIR:-/tmp}/repro0311.XXXXXX")"; trap 'rm -rf "$SBX"' EXIT
hr(){ printf '%s\n' "------------------------------------------------------------"; }

printf 'REPRO  %s\n' "$REL — depends on \$BINARY"; hr
cp "$REPO/$REL" "$SBX/11-binary_to_decimal"   # copy — repo file untouched

printf 'With BINARY=10100 (correct usage):\n'
out="$(BINARY=10100 bash "$SBX/11-binary_to_decimal" 2>&1)"; rc=$?
printf '  stdout=[%s] rc=%s\n' "$out" "$rc"

printf 'With BINARY unset (clean shell — the footgun):\n'
out="$(env -u BINARY bash "$SBX/11-binary_to_decimal" 2>&1)"; rc=$?
printf '  stdout/stderr=[%s] rc=%s\n' "$out" "$rc"
hr
cat <<EOF
TAKEAWAY
  The script only works if \$BINARY is exported in the environment. Unset, the
  "2#" arithmetic errors. Acceptance must set the variable (the harness does:
  with_env BINARY=10100); a bare ./11-binary_to_decimal in a clean shell fails.
  The repo copy at $REL was NOT modified.
EOF
