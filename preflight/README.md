preflight 0.1.0
==============

Find what breaks in a shell script before your users do.

`preflight` runs a bash script under the conditions it will really meet:
interrupted by a deploy system, missing a dependency, stdin not a terminal,
a directory with a space in its name, a read-only filesystem, and a command
that fails halfway through.  Then it tells you what broke, and on which line.

No dependencies beyond bash and coreutils.  No network.  Nothing leaves your
machine, and nothing is written to the script under test.

    $ preflight tools/backup.sh

    preflight 0.1.0  tools/backup.sh
      54 lines, 1402 bytes, timeout 5s

    static
    HIGH      no-cleanup                  no trap at all: an interrupted run leaves its temp directory and any background work behind
    MEDIUM    nounset-off                 no 'set -u': an unset variable expands to nothing, so 'rm -rf "$DIR"/' becomes 'rm -rf /'
    MEDIUM    pipefail-off                no 'set -o pipefail': 'producer | grep x' hides a producer that died

    dynamic  (scratch directory, stdin closed, PATH emptied)
    HIGH      leaks-on-signal             an interrupted run leaves state behind that a completed run does not: ./tmp.SsBEaVHZkL/state.tmp

    summary
      high      2
      medium    2

    $ echo $?
    1

(Taken from the acceptance fixtures; your script will differ.)

WHY THIS EXISTS
---------------
Most shell scripts are tested once, by hand, on the happy path.  The failures
that reach production are the other paths:

  * a trap that never fires, because it was never installed, because the
    script only set `trap cleanup EXIT`, which `dash` does not promise to run
    on a signal;
  * background jobs that outlive the parent and keep writing to files that a
    half-succeeded run has already reported as done;
  * `set -e` that does not apply inside the pipeline or the subshell you
    thought it did;
  * an unquoted `$VAR` in a `rm -rf` that takes one empty variable to delete
    the working directory;
  * `cd` without a check, so everything after it acts on the wrong files.

`preflight` looks for those specific things, then proves the ones that can be
proved by running the script.

WHAT IT CHECKS
--------------
Static (reads the script, runs `bash -n`, never executes it):

    shebang-missing            no shebang: your `bash script.sh` is not what cron runs
    shebang-posix-sh           `#!/bin/sh`: on Debian/Ubuntu that is dash, and the
                               bashisms below will break
    shebang-other              a shell this tool does not model
    crlf-line-endings          CRLF in a script: `bad interpreter: /bin/bash^M`
    syntax-error               `bash -n` disagrees
    errexit-off                `set -e` is off: a failed command does not stop the script
    nounset-off                `set -u` is off: an unset variable is silently empty
    pipefail-off               `set -o pipefail` is off: `cmd | tee log` hides cmd's failure
    pipefail-unknown           a pipeline whose status cannot be determined
    no-cleanup                 no trap at all, while the script makes temp files or
                               starts background work
    exit-trap-only             `trap … EXIT` only: bash runs it on a signal, dash
                               does not promise to    background-without-trap    `&` with no trap to reap it: the child outlives you
    unquoted-rm                `rm` with a bare `$VAR`: one empty variable deletes
                               the wrong directory
    unquoted-glob-loop         `for f in *.txt` without nullglob: no matches and
                               the body runs once with the literal `*.txt`
    unchecked-cd               `cd` whose failure is ignored: the rest of the script
                               runs in the directory you thought you left
    rm-root                    `rm -rf /` or a path that expands to it
    chmod-777                  world-writable on a path you just created
    pipe-to-shell              `curl … | sh`: review-free code execution
    predictable-tempdir        `mktemp -d /tmp/fixed`: the template must end in XXXXXX
    fixed-temp-path            temp files named by hand under /tmp: two runs collide
    read-without-r             `read` without `-r`: backslashes are eaten

Dynamic (runs the script, each in its own scratch directory, stdin closed,
PATH trimmed to /usr/local/bin:/usr/bin:/bin, HOME and TMPDIR pointing at the
scratch directory, under `timeout`):

    plain-run-exit             exits non-zero with no arguments and no input
    plain-run-timeout          hangs past the timeout
    readonly-dir               fails when its working directory is read-only
    breaks-on-spaces           fails when the directory name contains a space
    continues-after-failure    keeps going past a command that failed
    leaks-on-signal            killed with SIGTERM, leaves files a clean run does
                               not (the orphaned-child signature)

The last one is the check that finds the bug nobody writes a test for: run the
script to completion, note the files; run it again and kill it; diff.  What is
left over is what your next run has to work around.

USAGE
-----
    preflight [options] <script.sh>
    preflight --list

    -j, --json FILE       also write a machine-readable report
        --fail-on LEVEL   exit 1 on a finding at LEVEL or worse
                          (critical|high|medium|low|info), default: high
    -o, --only FRAGMENT   only run checks whose id contains FRAGMENT (repeatable)
    -l, --list            list the checks
    -t, --timeout SECS    per-run timeout for the script under test (default 5)
        --keep            keep the scratch directory and print its path
    -h, --help
    -V, --version

EXIT STATUS
-----------
    0   nothing found at or above --fail-on
    1   something at or above --fail-on
    2   usage error, unreadable target, or bash/timeout missing

IN CI
-----
    - name: shell preflight
      run: |
        ./preflight --fail-on high --json preflight.json tools/*.sh

The JSON report is stable: `version`, `target`, `findings[]` with `level`,
`id`, `line`, `message`.  Line is `null` for findings that come from a run
rather than a line.

HONEST LIMITS
-------------
  * It reports what it knows how to look for.  "Nothing found" is not a
    clean bill of health; it is a short list.
  * Middle severity defaults are judgement calls, not compatibility rules.
    Turn a check off with `--only` and a narrower list if it does not apply.
  * It models bash and the POSIX sh your system ships as /bin/sh.  It does not
    model zsh, ksh93, busybox, or Windows cmd.
  * It does not execute on Linux-only paths for you; run it where the script
    runs.  A script that needs GNU coreutils will look different under macOS.
  * No fix suggestions beyond the message.  Rewriting your script for you is
    the part that needs a human.

INSTALL
-------
Single file, no build step:

    install -m 0755 preflight /usr/local/bin/preflight

Windows: run it from Git Bash (`C:\Program Files\Git\bin\bash.exe`), with
`C:\Program Files\Git\bin` and `C:\Program Files\Git\usr\bin` on PATH so that
bash and coreutils are found.

TESTS
-----
    tests/run.sh        the acceptance suite (36 checks, ~2 minutes)
    tests/corpus.sh     runs it over every .sh on this machine and writes a
                        report; used to keep the false-positive rate honest

LICENCE
-------
Single-user commercial licence: see LICENSE.  Use it on your own machines and
in your own company's builds.  Do not redistribute it or sell it.
