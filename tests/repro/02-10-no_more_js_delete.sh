#!/usr/bin/env bash
# tests/repro/02-10-no_more_js_delete.sh
# Reproduce: 0x02-shell_redirections/10-no_more_js  (`find . -name "*.js" -type f -delete`)
# Hazard: recursive, cwd-relative DELETE. Run from the repo root it would delete
# every *.js under the whole repository, across sibling projects.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
REL="0x02-shell_redirections/10-no_more_js"
SBX="$(mktemp -d "${TMPDIR:-/tmp}/repro10.XXXXXX")"; trap 'rm -rf "$SBX"' EXIT
hr(){ printf '%s\n' "------------------------------------------------------------"; }

printf 'REPRO  %s\n' "$REL — recursive delete of *.js relative to cwd"; hr
cp "$REPO/$REL" "$SBX/10-no_more_js"         # copy — repo file untouched
cd "$SBX"
touch app.js keep.txt
mkdir -p sub/deeper
touch sub/lib.js sub/keep.md sub/deeper/x.js

printf 'tree before:\n'; find . -type f ! -name 10-no_more_js | sort | sed 's/^/  /'
bash ./10-no_more_js
printf 'tree after :\n'; find . -type f ! -name 10-no_more_js | sort | sed 's/^/  /'
hr
cat <<EOF
TAKEAWAY
  Every *.js was removed, at every depth; non-.js files survived. Because the
  path is "." (the cwd) and the delete recurses, running this from the repo root
  — or any wrong directory — destroys .js files far outside the intended task.
  The harness contains it in a sandbox; the repo copy at $REL was NOT modified.
EOF
