#!/usr/bin/env bash
# tests/lib/preflight.sh — detect platform capabilities and export HAVE_* flags.
#
# The harness's `requires` gate and the platform-downgrade rule read these.
# Detection is by REAL probes (create a file, try ln -s, read it back) rather
# than guessing from $OSTYPE, so the verdict reflects what actually works here.
# A flag is the string "1" (available) or "0" (not).

preflight_detect() {
  local probe; probe="$(mktemp -d "${TMPDIR:-/tmp}/l1011pf.XXXXXX")"

  BASH_MAJOR="${BASH_VERSINFO[0]:-0}"

  command -v timeout  >/dev/null 2>&1 && HAVE_TIMEOUT=1   || HAVE_TIMEOUT=0
  command -v file     >/dev/null 2>&1 && HAVE_FILE_CMD=1  || HAVE_FILE_CMD=0
  command -v telnet   >/dev/null 2>&1 && HAVE_TELNET=1    || HAVE_TELNET=0
  command -v rev      >/dev/null 2>&1 && HAVE_REV=1       || HAVE_REV=0   # util-linux; missing on some MSYS2/Git-Bash

  # `groups` errors on Cygwin when the Windows GID has no /etc/group name.
  groups >/dev/null 2>&1 && HAVE_GROUPS_CMD=1 || HAVE_GROUPS_CMD=0

  # Filenames containing chars Windows/NTFS forbids. Critically, '\' is a PATH
  # SEPARATOR on Windows, so a name with a backslash becomes a nonexistent dir
  # path (ENOENT) — the exact failure 0x02/7-file hits. Probe a representative
  # name with \ " * ? : ; created fine on Linux, rejected on Windows.
  HAVE_WEIRD_FILENAMES=0
  _wf='a\b"c*d?e:f'
  if ( : > "$probe/$_wf" ) 2>/dev/null && [ -e "$probe/$_wf" ]; then HAVE_WEIRD_FILENAMES=1; fi

  [ "$(id -u 2>/dev/null)" = "0" ] && IS_ROOT=1 || IS_ROOT=0

  # System files some tasks read (content/existence differs per machine).
  [ -s /etc/passwd ]          && HAVE_ETC_PASSWD_NONEMPTY=1 || HAVE_ETC_PASSWD_NONEMPTY=0
  [ -s /etc/ssh/sshd_config ] && HAVE_SSHD_CONFIG=1         || HAVE_SSHD_CONFIG=0
  [ -d /boot ]                && HAVE_BOOT=1                 || HAVE_BOOT=0

  # Symlinks: actually create one and confirm it reads back as a symlink.
  HAVE_SYMLINK=0
  if ln -s /bin/ls "$probe/lnk" 2>/dev/null && [ -L "$probe/lnk" ]; then
    HAVE_SYMLINK=1
  fi

  # Unix mode bits observable: set an unusual mode and read it back exactly.
  HAVE_MODE_BITS=0
  : > "$probe/m"
  if chmod 642 "$probe/m" 2>/dev/null && [ "$(stat -c '%a' "$probe/m" 2>/dev/null)" = "642" ]; then
    HAVE_MODE_BITS=1
  fi

  # chown/chgrp to ARBITRARY users/groups (as these exercises require) needs
  # root. On non-root systems the exercises' targets (betty/holberton/...) are
  # not the caller's own ids, so treat ownership changes as root-gated.
  if [ "$IS_ROOT" = "1" ]; then HAVE_CHOWN_EFFECT=1; HAVE_CHGRP_EFFECT=1
  else HAVE_CHOWN_EFFECT=0; HAVE_CHGRP_EFFECT=0; fi

  # Specific users/groups the 0x01 tasks reference.
  _has_group()  { getent group  "$1" >/dev/null 2>&1 || grep -q "^$1:" /etc/group  2>/dev/null; }
  _has_user()   { id "$1" >/dev/null 2>&1            || grep -q "^$1:" /etc/passwd 2>/dev/null; }
  _has_group holberton && HAVE_GROUP_holberton=1 || HAVE_GROUP_holberton=0
  _has_user  betty     && HAVE_USER_betty=1      || HAVE_USER_betty=0
  _has_user  guillaume && HAVE_USER_guillaume=1  || HAVE_USER_guillaume=0

  rm -rf "$probe"
}

preflight_report() {
  printf '%sEnvironment%s  bash %s | root=%s | symlink=%s | mode-bits=%s | chown/chgrp=%s\n' \
    "$C_BOLD" "$C_RESET" "$BASH_MAJOR" \
    "$([ "$IS_ROOT" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_SYMLINK" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_MODE_BITS" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_CHOWN_EFFECT" = 1 ] && echo yes || echo no)"
  printf '             tools: timeout=%s file=%s telnet=%s rev=%s groups=%s weird-filenames=%s\n' \
    "$([ "$HAVE_TIMEOUT" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_FILE_CMD" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_TELNET" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_REV" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_GROUPS_CMD" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_WEIRD_FILENAMES" = 1 ] && echo yes || echo no)"
  printf '             system: /etc/passwd=%s sshd_config=%s /boot=%s | groups: holberton=%s users: betty=%s guillaume=%s\n' \
    "$([ "$HAVE_ETC_PASSWD_NONEMPTY" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_SSHD_CONFIG" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_BOOT" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_GROUP_holberton" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_USER_betty" = 1 ] && echo yes || echo no)" \
    "$([ "$HAVE_USER_guillaume" = 1 ] && echo yes || echo no)"
  if [ "${HAVE_TIMEOUT}" != "1" ]; then
    printf '  %s! GNU timeout not found — run-based cases will SKIP (macOS: install coreutils for gtimeout).%s\n' "$C_SKIP" "$C_RESET"
  fi
}
