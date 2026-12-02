# Automation & debugging work — three case studies

Each case below is a real piece of work: a reproducible problem, a measured
result, and code you can read. Nothing here is a mock-up, and no number is
estimated.

---

## 1. An index that rewrote itself on every Windows checkout

**Problem.** A static-site generator published an index where each entry
carried a `sha256` of the file it pointed at. The index was written with
hard-coded `\n` line endings, but the digests were computed over whatever
bytes happened to be on disk. On Windows, `git`'s `core.autocrlf` hands the
working tree CRLF files — so every run rewrote *every* digest in the index,
and the deploy gate that checks "the generated output matches the generator"
failed with no obvious cause.

**What I did.**

- Reproduced it deterministically in a throwaway worktree pinned to the LF
  form, so the "clean" and "broken" states differed by exactly one variable.
- Measured both sides instead of guessing:

  | checkout | digests wrong | output vs committed |
  |---|---|---|
  | LF (clean) | 0 of 214 | identical |
  | CRLF | **214 of 214** | index rewritten |

- Normalised line endings on *both* sides of the comparison in the generator
  — the source bytes and the served copy. Doing only one side is worse than
  doing nothing: the membership test then silently matches nothing and the
  index comes out empty.
- Added a 159-line test that builds the same fixture tree twice, once with LF
  and once with CRLF, and asserts the two indexes are byte-identical.

**Result.** 214 wrong digests → 0. The index is byte-identical to the
committed file on either checkout. The new test fails 5 times before the
patch and passes after it.

Stack: Python, pytest, Git, GitHub Actions.
Pull request: <https://github.com/hanzoai/skills/pull/21>

---

## 2. A checker for the ways shell scripts fail silently

**Problem.** Cron jobs and deploy scripts tend to fail in ways that leave no
trace: a command fails and the script carries on, a `trap` never fires because
it only listens for `SIGINT`, a temp directory survives a `kill` because the
child processes became orphans, an unquoted variable explodes on the first
path containing a space.

**What I did.** A single-file, zero-dependency Bash tool with 29 checks. The
interesting part is the dynamic one: it runs each script twice — once
normally, once killed with `SIGTERM` — normalises timestamps and process ids
out of the file listings, and diffs the two resulting file sets. Anything left
over is real residue, not a heuristic.

Measuring false positives mattered more than adding checks. Scanning 59 real
scripts on the machine turned up three classes of noise:

- a `rm` appearing inside a `case` branch, matched as if it were a command
- a bare `$VAR` that expands to a *list* passed to `rm` — legitimate
- an email address like `${actor}@users.noreply.github.com` read as a `/tmp`
  path

Each became an explicit predicate rather than a regex, and the critical-
severity count went to zero on the corpus.

**Result.** 29 checks, 36 tests passing, zero critical findings across 59 real
scripts.

Stack: Bash, POSIX shell, sed, awk.

---

## 3. Two clients of one protocol, fuzzed against each other

**Problem.** The same wire format had two reference implementations — one in
Python, one in JavaScript. Their unit tests passed on both sides, which tells
you nothing about whether they agree with *each other*.

**What I did.** A differential fuzzer: every input goes to both
implementations, and the outcomes are compared as structured values, not as
strings. 61 hand-written seeds, 1,050 generated cases, 510 type-permutation
cases against signed receipts, and 441 mutations of the canonical JSON terms.

**Result.** 1,211 cases agreed; two real divergences surfaced.

1. **A helper under-reported capacity by 25%.** It computed "bytes that fit"
   and then multiplied by ¾, but the value it multiplied was already the
   number of bytes that fit. The client rejected a 1,708-byte payload the
   format actually accepts — confirmed by bisection, and by driving the
   primitive directly to build an envelope 692 characters larger than the
   helper claimed was possible.
2. **A lone UTF-16 surrogate produced two different hashes.** JavaScript's
   `TextEncoder` silently replaces it with `U+FFFD`; Python's `encode("utf-8")`
   raises. One of those hashes refers to a string nobody ever sent.

Both were written up with a minimal reproduction and a concrete fix, and the
fix for the second one deliberately refuses the input in both languages rather
than accepting the replacement character — a hash collision between two
different strings is worse than an error.

Stack: Python, JavaScript/Node, differential fuzzing.

---

## How I work

- I measure before I fix, and I report the numbers that make me look wrong.
- Every claim above is checkable; where something is unverified I say so.
- Deliveries ship with a reproduction, a test, and a note on what the code
  does *not* handle.

Contact: njy7648@users.noreply.github.com
