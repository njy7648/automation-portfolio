# Case study 2 — a checker for the ways shell scripts fail silently

`bin/preflight` is a single-file, zero-dependency Bash tool that looks for the
failure modes that leave no trace in a cron job or a deploy script.

Run it against a script:

```sh
bin/preflight path/to/script.sh
```

It prints `LEVEL  check-id  line N  message`, exits 0 when nothing is found,
1 when findings reach `--fail-on` (default `high`), 2 on a usage error.
`--json` emits a report, `--list` shows all checks, `--only` selects a subset.

## Why the dynamic check works

Most linters only read the text. The interesting failures only show up when a
script is *interrupted*, so `preflight` runs the target twice in separate
scratch directories:

1. once normally, with a hardened environment (`</dev/null`, `PATH` narrowed to
   `/usr/local/bin:/usr/bin:/bin`, `HOME` and `TMPDIR` pointing into the
   scratch dir, `timeout --kill-after=1`);
2. once killed with `SIGTERM` at the same point.

Both runs produce a file listing. Timestamps of the form `YYYYMMDDTHHMMSSZ`
and bare integers (pids) are folded to `<ts>` and `<n>`, then the two file
sets are compared. Anything present after the kill but absent from the normal
run is residue that the script failed to clean up — measured, not guessed.

## The 29 checks

| group | checks |
|---|---|
| header | `shebang-missing`, `shebang-not-bash`, `shebang-posix-sh`, `crlf-line-endings`, `syntax-error` |
| shell options | `errexit-off`, `nounset-off`, `pipefail-off`, `errexit-not-last` |
| cleanup | `no-cleanup`, `exit-trap-only`, `background-without-trap` |
| quoting | `unquoted-rm`, `unquoted-glob-loop`, `read-without-r` |
| destructive | `rm-root`, `chmod-777`, `pipe-to-shell` |
| temp files | `predictable-tempdir`, `fixed-temp-path` |
| path handling | `unchecked-cd`, `breaks-on-spaces` |
| runtime | `plain-run-exit`, `plain-run-timeout`, `readonly-dir`, `leaks-on-signal`, `continues-after-failure` |

## The part that took the time: false positives

A checker that cries wolf is worse than no checker, so the work went into
accuracy rather than into more checks. Scanning 59 real scripts on the machine
surfaced three classes of noise, and each one became an explicit predicate
instead of a regex:

- **`rm` inside a `case` branch**, e.g. `case ... rm)` — matched as if it were
  a command. `is_rm_line` now only accepts `rm ` when what precedes it is
  empty or one of `; `, `&& `, `|| `, `| `, `if `, `then `, `do `, `else `,
  `( `.
- **a bare `$VAR` that expands to a list**, e.g. `$RSH "$1" rm -f $(build_list)`
  — legitimate. `rm_expands_bare_var` only flags a bare `$VAR` or `${VAR`,
  never a command substitution.
- **an email address containing `@`**, e.g.
  `user.email="${GITHUB_ACTOR}@users.noreply.github.com"` — read as a `/tmp`
  path. `is_address_line` neutralises a match when `@` appears before `/tmp/`.

One practical note: every predicate is written with `case` and parameter
expansion rather than `[[ =~ ]]`. A bare `&` or `'` inside an inline
`[[ =~ ... ]]` silently corrupts parsing of the whole function — it cost a
debugging session and produced
`syntax error in conditional expression: unexpected token '&'`.

One more aggregation fix: `check_mktemp` used to emit one finding per line.
It now emits a single finding per script,
`names its own temp paths under /tmp instead of asking mktemp (N line(s))`.

## Result

- 29 checks, single file, no dependencies beyond coreutils.
- `tests/run.sh` — **36 passed, 0 failed**.
- Corpus of **59 real scripts**: the critical-severity count is **zero**.
  The reduced findings are `pipefail-off` 43, `nounset-off` 42,
  `errexit-off` 22, `shebang-posix-sh` 14, `fixed-temp-path` 8.

## Layout

```
bin/preflight          the tool
tests/run.sh           36 assertions, includes the fixtures below
tests/corpus.sh        scans every .sh on the machine
tests/package.sh       builds a deterministic zip
tests/packagecheck.sh  verifies the zip unpacks and runs
tests/fixtures/        bad.sh, good.sh, midway.sh, orphan.sh,
                       posixsh.sh, robust.sh
```

`robust.sh` is the reference: `trap`/`trap - EXIT`, an atomic `mv` publish,
and it leaks nothing when killed.
