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

### Self-check / testing
A repo-local, shell-only acceptance/regression harness for the shell projects
(`0x00`–`0x04`) lives in [`tests/`](tests/). It catches the things that break
when scripts move to a clean machine, run twice, or run from a different
directory — checking **stdout, exit code, side effects, and idempotency**, and
classifying each result as PASS / **FAIL** (script bug) / **SKIP** (environment
limitation, with a reason) / **ERROR** (harness). It is **read-only**: it runs
every script in a throwaway sandbox via `bash <file>` and never modifies the
exercises.

```bash
bash tests/run.sh            # run the suite + repo-hygiene findings
bash tests/run.sh --findings # just the read-only findings
```

See [`tests/README.md`](tests/README.md) for the verdict legend, how to add a
project, and a Docker recipe for the root/permission tasks.


