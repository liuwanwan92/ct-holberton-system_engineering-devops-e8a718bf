# Self-check / regression harness (`tests/`)

A repo-local, shell-only acceptance harness for the exercise scripts in
**0x00–0x04**. It exists because these scripts pass in the author's own
directory but break when you change directory, run them twice, or move to a
clean machine — especially the permission, symlink, redirection, and
filesystem-mutating ones.

The harness verifies, per task: **stdout**, **exit code**, **side effects**
(files created/deleted/grown, directories, symlinks, mode/owner/group), and
**idempotency** (it runs each task twice and checks the second run against a
declared expectation). When something doesn't pass it tells you *why* —
distinguishing an **environment** limitation from an actual **script** bug.

> **Read-only on the repo.** The harness never modifies, deletes, renames, or
> chmods any exercise script or repo file. Every task runs in a throwaway
> sandbox and is launched via `bash <file>` (so the missing execute bit on the
> committed scripts doesn't matter). The only real paths it touches are the
> handful of `/tmp` locations a few tasks hardcode — and only ones it created
> itself (see *Hardcoded /tmp* below).

## Run it

```bash
bash tests/run.sh                 # all of 0x00–0x04, then the hygiene findings
bash tests/run.sh 0x02            # one project (0x02 or 0x02-shell_redirections)
bash tests/run.sh 0x00 0x03       # several projects
bash tests/run.sh --findings      # only the read-only repo-hygiene findings
bash tests/run.sh --lint          # shellcheck the in-scope scripts (skips if absent)
bash tests/run.sh --strict-findings   # let hygiene findings affect the exit code
```

**Exit code:** `0` = no failures · `1` = a script-level **FAIL** · `2` = a
harness/setup **ERROR**. (`SKIP` and findings never fail the run unless
`--strict-findings`.)

## Reading the results

| Verdict | Meaning | What to do |
|--------|---------|-----------|
| **PASS**  | Ran; every *checkable* assertion passed. | nothing |
| **FAIL**  | A **script** problem — wrong output/exit, an unmet side effect, or a hang (timeout *with* stdin fed). | inspect the script |
| **SKIP**  | An **environment** limitation, with a reason (e.g. `needs HAVE_MODE_BITS`, `needs IS_ROOT`, `needs HAVE_REV`). Not a defect. | re-run where the capability exists (see Docker below) |
| **ERROR** | A **harness/setup** problem (bad seed, missing target, spec bug). | fix the spec/harness |

The first lines of a run print the detected environment (root? symlink? mode
bits? `rev`/`groups`/weird filenames? `/etc/passwd`? users/groups?), so the
SKIP reasons are easy to map back to your platform.

### Why so many SKIPs on Windows / Git Bash?

Git Bash can't reproduce a lot of Linux semantics, and the harness reports that
honestly instead of failing:

- **No root / no users `betty`,`guillaume` / no group `holberton`** → `chown`,
  `chgrp`, `su` tasks SKIP.
- **Mode bits not observable** (NTFS) → `chmod` / `mkdir -m` tasks SKIP.
- **`rev` not installed** (util-linux) → `21-reverse`, `101-gifs`,
  `103-the_biggest_fan` SKIP.
- **Windows/NTFS forbids `\ " * ? :` in filenames** (and `\` is a path
  separator) → `0x02/7-file` SKIP.
- **No `/etc/passwd`, `/etc/ssh/sshd_config`, `/boot`** → the tasks that read
  them SKIP.

On a clean Ubuntu (the real acceptance target) most of these flip to PASS — see
the Docker recipe.

## Run the root / permission tasks (Docker)

```bash
docker run --rm -it -v "$PWD":/repo -w /repo ubuntu:22.04 bash -lc '
  apt-get update -qq && apt-get install -y -qq util-linux >/dev/null
  groupadd holberton; useradd -m -g holberton betty; useradd -m guillaume
  bash tests/run.sh
'
```

As root with those users/group present, the `chown`/`chgrp`/`mkdir -m`/`chmod`
tasks become checkable, `/etc/passwd` is populated, and `--lint` runs
shellcheck (add `shellcheck` to the install line). Same engine, same specs.

## Layout

```
tests/
  run.sh              entry point (arg parsing, dispatch, exit code)
  lib/
    preflight.sh      capability probes -> HAVE_* flags
    harness.sh        engine: sandbox+trap, run, assertions, verdicts, /tmp manifest
    findings.sh       read-only repo-hygiene scan
  specs/0xNN-*.sh     one file per project: case_* functions + register_spec
  repro/*.sh          standalone "reproduce the problem in one command" drivers
```

## Add coverage (e.g. 0x05)

1. Create `tests/specs/0x05-processes_and_signals.sh`.
2. Write one `case_*` function per task using the primitives (below) and end the
   file with `register_spec "0x05-processes_and_signals" case_a case_b …`.
3. `run.sh` auto-sources every `specs/*.sh`; nothing else to wire up.

### Spec primitives (defined in `lib/harness.sh`)

`task REL` · `desc TEXT` · `requires CAP…` (SKIP if a flag is off) ·
`seed 'SH'` (build fixtures in the sandbox) · `tmp_claim /tmp/…` (own+guard a
real /tmp path) · `with_env VAR=VAL…` · `args …` · `stdin_str S` /
`stdin_file P` · `timeout_s N` · `run` (sets `RC`/`OUT`/`ERR`) ·
`rerun_expect same|differ|fail` (idempotency).

Assertions: `expect_rc` · `expect_out_eq` · `expect_out_re` · `expect_out_nre` ·
`expect_out_empty` · `expect_out_lines` · `expect_err_re` · `expect_file` ·
`expect_absent` · `expect_dir` · `expect_grew F N` · `expect_sh 'TEST'`
(arbitrary check in the sandbox). Platform-sensitive (auto-SKIP when
unsupported): `expect_symlink` · `expect_mode F OCTAL` · `expect_owner F USER` ·
`expect_group F GROUP`.

Capabilities you can gate on (`requires`): `IS_ROOT`, `HAVE_MODE_BITS`,
`HAVE_SYMLINK`, `HAVE_CHOWN_EFFECT`, `HAVE_CHGRP_EFFECT`, `HAVE_GROUP_holberton`,
`HAVE_USER_betty`, `HAVE_USER_guillaume`, `HAVE_FILE_CMD`, `HAVE_TELNET`,
`HAVE_REV`, `HAVE_GROUPS_CMD`, `HAVE_WEIRD_FILENAMES`,
`HAVE_ETC_PASSWD_NONEMPTY`, `HAVE_SSHD_CONFIG`, `HAVE_BOOT`, `HAVE_TIMEOUT`.

## Hazards the engine handles for you

- **cwd isolation / pollution** — every task runs in a fresh `mktemp -d`, one
  level below the run root, so even `cp … ..` stays inside the throwaway tree.
  Nothing the scripts do can reach the repo.
- **Hardcoded /tmp** (`/tmp/holberton`, `/tmp/betty`, `/tmp/u`, `/tmp/iamafile`)
  — tracked in a manifest, created only when absent, and **refused** (task →
  SKIP) if a path already exists and isn't ours, so a real `/tmp/holberton`
  from doing the exercise is never clobbered. These tasks run serially.
- **stdin-reading filters** (`rev`, `tr`, `sort|uniq`, `rot13`, …) are always
  fed input and wrapped in `timeout`, so they can't hang the run.
- **non-idempotent tasks** (`mkdir`, `mv`, `rm`, `ln -s`, append-to-file) declare
  their second-run behaviour with `rerun_expect`, so an expected second-run
  failure is a PASS, not a surprise.
- **determinism** — runs use a controlled env (`LC_ALL=C`, `TZ=UTC`, fixed
  `HOME`/`USER`, minimal `PATH`).

## Repro drivers (`tests/repro/`)

One-command, self-contained demonstrations of the nastiest scripts — each copies
the target into its own sandbox (never touches the original) and shows both the
hazard and the safe usage:

| Driver | Shows |
|--------|-------|
| `02-08-cwd_state_pollution.sh` | `ls -la > ls_cwd_content` litters the cwd and lists itself |
| `02-10-no_more_js_delete.sh`   | `find . -delete` removes `*.js` recursively (blast radius) |
| `0new4-copy_html_parent.sh`    | `cp -u *.html ..` escapes into the parent directory |
| `01-14-recursive_chown.sh`     | `chown -R betty:holberton ./` rewrites the whole subtree |
| `03-11-binary_to_decimal_env.sh` | `2#$BINARY` works set, errors unset (env-var footgun) |

```bash
bash tests/repro/02-10-no_more_js_delete.sh
```

## Requirements / portability

`bash` ≥ 3.2 (no associative arrays used; 4+ recommended) and GNU `timeout`.
On macOS install coreutils (`gtimeout`) or run-based cases SKIP. The harness
itself runs anywhere; coverage depends on the detected capabilities.
