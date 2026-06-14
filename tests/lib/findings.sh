#!/usr/bin/env bash
# tests/lib/findings.sh — READ-ONLY repo-hygiene / anomaly scan.
#
# Surfaces problems that batch-acceptance keeps tripping over but that are NOT
# per-task test failures: scripts committed without the execute bit, junk files,
# duplicate/garbage entries. Every finding is re-verified against the file's
# actual content/mode here, so it stays truthful if the repo changes. This file
# never modifies anything.

FINDINGS_COUNT=0

_finding() {  # $1 = message
  FINDINGS_COUNT=$((FINDINGS_COUNT + 1))
  printf '  %s•%s %s\n' "$C_SKIP" "$C_RESET" "$1"
}
_note() {     # informational, not counted
  printf '  %s·%s %s\n' "$C_DIM" "$C_RESET" "$1"
}

_has_shebang() { head -1 "$REPO/$1" 2>/dev/null | grep -q '^#!'; }

collect_findings() {
  FINDINGS_COUNT=0
  printf '%s== REPO HYGIENE FINDINGS (read-only) ==%s\n' "$C_BOLD" "$C_RESET"

  # 1) Scripts committed without the execute bit (git mode 100644). The harness
  #    runs them via `bash <file>` anyway, but on a clean Linux checkout `./x`
  #    will not run — a real acceptance problem.
  local nonexec=() mode sha stage path
  while read -r mode sha stage path; do
    [ "$mode" = "100644" ] || continue
    _has_shebang "$path" && nonexec+=("$path")
  done < <(cd "$REPO" && git ls-files -s -- '0x00-*' '0x01-*' '0x02-*' '0x03-*' '0x04-*' 2>/dev/null)
  if [ "${#nonexec[@]}" -gt 0 ]; then
    _finding "${#nonexec[@]} shebang scripts in 0x00–0x04 are committed WITHOUT +x (git mode 100644). Exercises are meant to be executable (\`./script\`); fix with: git update-index --chmod=+x <file>. e.g. ${nonexec[0]}, ${nonexec[1]:-}"
  fi

  # 2) Known junk / non-script anomalies — each re-verified before reporting.
  local f
  f="0x03-shell_variables_expansions/11-binary_to_decimalk"
  if [ -f "$REPO/$f" ] && ! _has_shebang "$f" && grep -qi 'man[[:space:]]\+grep' "$REPO/$f" 2>/dev/null; then
    _finding "$f — junk: no shebang, body is just \`man grep\`; duplicate of task 11 (\`11-binary_to_decimal\`). Looks accidental."
  fi

  f="0x01-shell_permissions/101-man_holberton"
  if [ -f "$REPO/$f" ] && ! _has_shebang "$f"; then
    _note "$f — troff/man-page source, not a shell script (correct for the task; excluded from execution)."
  fi

  f="0x02-shell_redirections/.gitignore"
  if [ -f "$REPO/$f" ]; then
    local n; n=$(grep -c '^\*~$' "$REPO/$f" 2>/dev/null || echo 0)
    [ "$n" -ge 2 ] && _finding "$f — \`*~\` listed $n times (duplicated lines)."
  fi

  f="0x05-processes_and_signals/67-kill_me_now_made_easy"
  if [ -f "$REPO/$f" ]; then
    _finding "$f — out-of-range task index (project uses 0–8/100–102); functional duplicate of \`6-kill_me_now_made_easy\`. Likely a fat-finger rename. (0x05 is out of this harness's test scope.)"
  fi

  f="0x00-shell_basics/holberton.mgc"
  [ -f "$REPO/$f" ] && _note "$f — libmagic source data for the \`file -m\` task, not a runnable script."

  # 3) Companion files that LOOK like duplicates but are intentional.
  if [ -f "$REPO/0x05-processes_and_signals/manage_my_process" ] \
     && [ -f "$REPO/0x05-processes_and_signals/101-manage_my_process" ]; then
    _note "0x05/manage_my_process + 101-manage_my_process — intentional worker/controller pair, NOT a duplicate."
  fi

  if [ "$FINDINGS_COUNT" -eq 0 ]; then
    printf '  %sno hygiene findings%s\n' "$C_PASS" "$C_RESET"
  else
    printf '  %s(%d finding(s); advisory — does not affect exit code unless --strict-findings)%s\n' \
      "$C_DIM" "$FINDINGS_COUNT" "$C_RESET"
  fi
}
