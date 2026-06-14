#!/usr/bin/env bash
# tests/repro/00-14-copy_html_parent.sh
# Reproduce: 0x00-shell_basics/14-copy_html  (`cp -u *.html ..`)
# Hazard: copies INTO the parent directory (`..`). Run inside a project folder,
# it scatters files up into the repo root / sibling projects.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
REL="0x00-shell_basics/14-copy_html"
SBX="$(mktemp -d "${TMPDIR:-/tmp}/repro14.XXXXXX")"; trap 'rm -rf "$SBX"' EXIT
hr(){ printf '%s\n' "------------------------------------------------------------"; }

printf 'REPRO  %s\n' "$REL — copies *.html into the PARENT dir"; hr
mkdir -p "$SBX/project"                       # the "current project" we run inside
cp "$REPO/$REL" "$SBX/project/14-copy_html"   # copy — repo file untouched
cd "$SBX/project"
printf '<h1>a</h1>' > a.html
printf '<h1>b</h1>' > b.html

printf 'parent (%s) before: %s\n' "$SBX" "$(ls "$SBX" | tr '\n' ' ')"
bash ./14-copy_html
printf 'parent (%s) after : %s\n' "$SBX" "$(ls "$SBX" | tr '\n' ' ')"
printf 'cwd still has originals: %s\n' "$(ls *.html | tr '\n' ' ')"
hr
cat <<EOF
TAKEAWAY
  The *.html files were copied up into the PARENT directory. Run from a project
  inside the repo, this drops copies into the repo root next to the other
  projects. Sandboxing keeps "$SBX" as the harmless parent; the repo copy at
  $REL was NOT modified.
EOF
