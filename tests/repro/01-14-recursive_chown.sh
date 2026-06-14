#!/usr/bin/env bash
# tests/repro/01-14-recursive_chown.sh
# Reproduce: 0x01-shell_permissions/14-change_owner_and_group  (`chown -R betty:holberton ./`)
# Hazard: recursive ownership rewrite of the ENTIRE cwd subtree, as root. Run in
# the repo it reassigns every file's owner/group. Needs root + users to run live;
# otherwise we show the blast radius without changing anything.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
REL="0x01-shell_permissions/14-change_owner_and_group"
SBX="$(mktemp -d "${TMPDIR:-/tmp}/repro0114.XXXXXX")"; trap 'rm -rf "$SBX"' EXIT
hr(){ printf '%s\n' "------------------------------------------------------------"; }
have_user(){ id "$1" >/dev/null 2>&1 || grep -q "^$1:" /etc/passwd 2>/dev/null; }
have_group(){ getent group "$1" >/dev/null 2>&1 || grep -q "^$1:" /etc/group 2>/dev/null; }

printf 'REPRO  %s\n' "$REL — chown -R over the whole cwd subtree"; hr
cp "$REPO/$REL" "$SBX/14-change_owner_and_group"   # copy — repo file untouched
cd "$SBX"
touch top_file; mkdir -p dir/sub; touch dir/sub/deep_file

printf 'Files this command would recursively chown (everything under ./):\n'
find . ! -name 14-change_owner_and_group -printf '  %p\n'
hr
if [ "$(id -u)" = 0 ] && have_user betty && have_group holberton; then
  printf 'root + betty + holberton present -> running it live:\n'
  printf '  owner:group before: %s\n' "$(stat -c '%U:%G' top_file)"
  bash ./14-change_owner_and_group
  printf '  owner:group after : %s (and recursively for dir/sub/deep_file: %s)\n' \
    "$(stat -c '%U:%G' top_file)" "$(stat -c '%U:%G' dir/sub/deep_file)"
else
  printf 'SKIP live run: needs root + users betty/holberton (not present here).\n'
  printf 'On a clean Ubuntu/Docker root, every path listed above would be reassigned.\n'
fi
hr
cat <<EOF
TAKEAWAY
  "chown -R betty:holberton ./" rewrites ownership of the entire current subtree.
  Run as root from the repo, it reassigns every tracked file — which then shows
  up as permission/ownership breakage for later exercises. The harness gates this
  on root+users and sandboxes it; the repo copy at $REL was NOT modified.
EOF
