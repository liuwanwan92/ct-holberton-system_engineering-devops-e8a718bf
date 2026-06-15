## Bash Shell Scripts :octocat:
> Each repository in this folder illustrates an essential concept of DevOps.

### Built with
* CLI
* Bash scripts
* Puppet
* Nginx servers, HAProxy Load Balancers
* MySQL, SQLAlchemy
* OS: Ubuntu 14.04 LTS
* Style guidelines: [Shellscript for Bash](https://github.com/koalaman/shellcheck)

### Authors
Melissa Ng [![M](https://upload.wikimedia.org/wikipedia/fr/thumb/c/c8/Twitter_Bird.svg/30px-Twitter_Bird.svg.png)](https://twitter.com/MelissaNg__)

### Local acceptance (clean Ubuntu container)

A self-contained, dependency-free Bash harness under `tests/` checks the
`0x00-shell_basics` and `0x01-shell_permissions` task scripts. It is meant to be
run in a clean Ubuntu container as a normal user — it needs **no root and no
network**, and never modifies the task scripts.

Run all checks:

```bash
bash tests/run_checks.sh
```

Each result is one of:

* **PASS** — the task script produced the expected behaviour.
* **SKIP** — the case cannot run here, with the reason shown. Cases needing
  root, a special user/group, the network, or a capability the host lacks (e.g.
  no `/boot`, no symlink support, or an NTFS/Git-Bash filesystem that does not
  honour `chmod`) are skipped, not failed. A full pass is expected only in a
  clean Ubuntu container; elsewhere you will see some SKIPs.
* **FAIL** — printed with rich context (exit code, stdout, stderr, an
  expected-vs-actual diff, the sandbox tree and shared `/tmp` status) and a
  **class** that tells you where to look:
  * `SCRIPT_BUG` — the script ran in a clean, ready sandbox but behaved wrong.
  * `ENV_NOT_READY` — a required command or path was missing (fix the env).
  * `ENV_POLLUTED` — a shared path that should have been clean already existed
    (left over from a previous run or from external state).

`run_checks.sh` exits non-zero only on a real FAIL; SKIPs never fail it.

#### Why batch runs used to give false failures

Every case runs in its own throwaway sandbox — a fresh temporary working
directory, a controlled `HOME`, `LC_ALL=C`, a private `umask`, and a reset
`OLDPWD` — so a case can never inherit state left by a previous one. That is
what removes the "passes when run alone but fails in the batch" symptom, which
was caused by state leaking between cases (a `cd` changing the directory, a
created/moved/deleted file changing a listing, or a shared `/tmp/holberton`
colliding).

A regression test reproduces that exact symptom with a deliberately naive
shared-state runner, and proves the isolated runner stays green for the same
cases:

```bash
bash tests/regression_batch_isolation.sh
```

It exits non-zero if isolation ever regresses.

