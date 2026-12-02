#!/usr/bin/env bash
# preflight's own test suite.  Runs the tool against fixture scripts whose
# defects (and absence of defects) are known, and fails if the report diverges.
#
#   bash tests/run.sh            # quiet: one line per case
#   bash tests/run.sh -v         # also print each tool run
#
# Exits non-zero if any case fails.

set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
tool="$root/bin/preflight"
fixtures="$here/fixtures"
verbose=""
[ "${1:-}" = "-v" ] && verbose=1

pass=0
fail=0

ok() {
  pass=$((pass + 1))
  printf 'PASS  %s\n' "$1"
}
no() {
  fail=$((fail + 1))
  printf 'FAIL  %s\n' "$1"
  [ -n "${2:-}" ] && printf '      %s\n' "$2"
}

# run TOOL-ARGS... -> REPORT, STATUS
run() {
  local out rc
  out=$(bash "$tool" "$@" 2>&1)
  rc=$?
  REPORT=$out
  STATUS=$rc
  [ -n "$verbose" ] && printf '%s\n' "$out"
  return 0
}

expect_status() {
  local want=$1 name=$2
  if [ "$STATUS" -eq "$want" ]; then
    ok "$name (exit $STATUS)"
  else
    no "$name" "expected exit $want, got $STATUS"
  fi
}

expect_finding() {
  local id=$1 name=$2
  case $REPORT in
    *"$id"*) ok "$name" ;;
    *) no "$name" "no '$id' in the report" ;;
  esac
}

expect_no_finding() {
  local id=$1 name=$2
  case $REPORT in
    *"$id"*) no "$name" "'$id' should not be reported" ;;
    *) ok "$name" ;;
  esac
}

# ---------------------------------------------------------------------------
printf '\n== a script full of mistakes ==\n'
run --fail-on high "$fixtures/bad.sh"
expect_status 1 "bad.sh fails the gate"
expect_finding unquoted-rm   "sees the unquoted rm"
expect_finding unchecked-cd  "sees the unchecked cd"
expect_finding pipe-to-shell "sees the pipe-to-shell install"
expect_finding errexit-off   "sees the missing set -e"
expect_finding nounset-off   "sees the missing set -u"
expect_finding pipefail-off  "sees the missing pipefail"
expect_finding breaks-on-spaces "sees the space-in-path failure"
expect_no_finding syntax-error "bad.sh is still valid bash"

# ---------------------------------------------------------------------------
printf '\n== a careful script ==\n'
run --fail-on high "$fixtures/good.sh"
expect_status 0 "good.sh passes the gate"
expect_no_finding unquoted-rm   "no false unquoted rm"
expect_no_finding unchecked-cd  "no false unchecked cd"
expect_no_finding errexit-off   "set -euo pipefail is understood"
expect_no_finding breaks-on-spaces "quoted paths survive a space"

# ---------------------------------------------------------------------------
printf '\n== an interrupted run ==\n'
run --fail-on high "$fixtures/orphan.sh"
expect_status 1 "orphan.sh fails the gate"
expect_finding no-cleanup      "sees that nothing ever cleans up"
expect_finding leaks-on-signal "sees the file a killed run leaves behind"
expect_no_finding fixed-temp-path "mktemp -d without a /tmp template is not flagged"

# ---------------------------------------------------------------------------
printf '\n== a script that does it right ==\n'
run --fail-on high "$fixtures/robust.sh"
expect_status 0 "robust.sh passes the gate"
expect_no_finding leaks-on-signal "a trapping script leaks nothing when killed"
expect_no_finding unchecked-cd    "no false positive on conditional cd"
expect_no_finding fixed-temp-path "a trap that cleans /tmp is not flagged"
expect_no_finding background-without-trap "backgrounding is fine when a trap exists"

# ---------------------------------------------------------------------------
printf '\n== a POSIX sh script ==\n'
run --fail-on high "$fixtures/posixsh.sh"
expect_status 1 "posixsh.sh fails the gate"
expect_finding shebang-posix-sh "says the sh EXIT trap is not guaranteed"
expect_finding exit-trap-only   "notices the EXIT-trap-only cleanup"

# ---------------------------------------------------------------------------
printf '\n== reports ==\n'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

run --json "$tmp/r.json" "$fixtures/bad.sh"
if [ -s "$tmp/r.json" ]; then ok "writes a json report"; else no "writes a json report" "file missing or empty"; fi
# A JSON check that does not depend on python being installed.
json_ok() {
  local f=$1
  grep -q '"findings"[[:space:]]*:' "$f" || return 1
  grep -q '"level"' "$f" || return 1
  # braces balance
  local open close
  open=$(tr -cd '{' <"$f" | wc -c | tr -d ' ')
  close=$(tr -cd '}' <"$f" | wc -c | tr -d ' ')
  [ "$open" = "$close" ] || return 1
  # quotes per line are even, after removing each maximal \" pair (catches an
  # unescaped quote in a message)
  awk '{ line = $0; gsub(/\\"/, "", line); n = gsub(/"/, "", line); if (n % 2 != 0) { bad = 1; print "      odd quotes on line " NR } } END { exit bad }' "$f" || return 1
  return 0
}
if json_ok "$tmp/r.json"; then ok "json report is structurally sound"; else no "json report is structurally sound"; fi
# The json parse check uses python when a real interpreter is reachable; Git
# Bash on Windows resolves python3 to a Microsoft Store stub that is not one.
py=""
for cand in python python3 py; do
  if command -v "$cand" >/dev/null 2>&1 && "$cand" -c 'import sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
    py=$cand
    break
  fi
done
if [ -n "$py" ]; then
  if "$py" "$here/jsoncheck.py" "$tmp/r.json" >/dev/null 2>&1; then
    ok "python parses the json"
  else
    no "python parses the json" "$("$py" "$here/jsoncheck.py" "$tmp/r.json" 2>&1 | head -3 | tr '\n' ' ')"
  fi
else
  printf 'SKIP  python parses the json (no working python3)\n'
fi
# the report must be valid JSON: no unescaped newline inside a string
if grep -q '\\n' "$tmp/r.json"; then no "json has no raw newlines inside strings"; else ok "json has no raw newlines inside strings"; fi

# ---------------------------------------------------------------------------
printf '\n== arguments ==\n'
run --list
expect_status 0 "--list works"
run --version
expect_status 0 "--version works"
expect_finding 0.1.0 "--version prints the version"
run "$tmp/nope.sh"
expect_status 2 "a missing file is a hard error"

# ---------------------------------------------------------------------------
printf '\n== never touches the target ==\n'
cp "$fixtures/good.sh" "$tmp/untouched.sh"
before=$(cksum <"$tmp/untouched.sh")
run "$tmp/untouched.sh"
after=$(cksum <"$tmp/untouched.sh")
if [ "$before" = "$after" ]; then ok "target unchanged after a run"; else no "target unchanged after a run"; fi
leftover=$(ls -d "${TMPDIR:-/tmp}"/preflight.* 2>/dev/null | wc -l | tr -d ' ')
if [ "$leftover" -eq 0 ]; then ok "scratch directory removed"; else no "scratch directory removed" "$leftover left behind"; fi

# ---------------------------------------------------------------------------
printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
