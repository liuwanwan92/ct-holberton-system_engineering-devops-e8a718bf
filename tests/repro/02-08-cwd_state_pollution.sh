#!/usr/bin/env bash
# tests/repro/02-08-cwd_state_pollution.sh
# Reproduce: 0x02-shell_redirections/8-cwd_state  (`ls -la > ls_cwd_content`)
# Hazard: writes a file INTO the current directory, and its content depends on
# the cwd. Run inside a project folder it leaves an untracked ls_cwd_content
# behind and "passes" differently depending on where you ran it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
REL="0x02-shell_redirections/8-cwd_state"
SBX="$(mktemp -d "${TMPDIR:-/tmp}/repro08.XXXXXX")"; trap 'rm -rf "$SBX"' EXIT
hr(){ printf '%s\n' "------------------------------------------------------------"; }

printf 'REPRO  %s\n' "$REL — writes ls_cwd_content into the cwd"; hr
cp "$REPO/$REL" "$SBX/8-cwd_state"          # copy — the repo file is never touched
cd "$SBX"
: > existing_a; : > existing_b               # pretend the cwd already has files

printf 'cwd before running: contains -> %s\n' "$(ls | tr '\n' ' ')"
bash ./8-cwd_state
printf 'cwd after  running: contains -> %s\n' "$(ls | tr '\n' ' ')"
hr
printf 'A new file "ls_cwd_content" was created IN the cwd. Its content even lists itself:\n'
grep -n 'ls_cwd_content' ls_cwd_content || true
hr
cat <<EOF
TAKEAWAY
  Run from a project directory, this litters that directory with an untracked
  ls_cwd_content file, and its output changes with the working directory.
  Safe usage: run it inside a throwaway dir (which is exactly what the harness
  does). The repo copy at $REL was NOT modified by this repro.
EOF
