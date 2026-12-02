#!/usr/bin/env bash
# Does the shipped archive actually work on a clean machine?  Unzip it into a
# fresh directory, run it there, and check the two things a buyer does first.
set -uo pipefail
cd "$(dirname "$0")/.."

VER=$(sed -n 's/^readonly VER="\(.*\)"/\1/p' bin/preflight)
ZIP="dist/preflight-${VER}.zip"
[ -f "$ZIP" ] || { echo "no archive: run tests/package.sh first" >&2; exit 2; }

WORK=$(mktemp -d) || exit 2
trap 'rm -rf "$WORK"' EXIT
unzip -q "$ZIP" -d "$WORK" || { echo "cannot unzip $ZIP" >&2; exit 2; }
DIR="$WORK/preflight-${VER}"

fail=0
ok() { if [ "$2" = "1" ]; then printf 'PASS  %s\n' "$1"; else printf 'FAIL  %s%s\n' "$1" "${3:+ - $3}"; fail=$((fail+1)); fi; }

ok "the archive holds the tool" "$([ -x "$DIR/preflight" ] && echo 1)" "not executable at $DIR/preflight"
ok "the archive holds the licence" "$([ -s "$DIR/LICENSE" ] && echo 1)"
ok "the archive holds the README" "$([ -s "$DIR/README.md" ] && echo 1)"
ok "the archive holds the acceptance suite" "$([ -x "$DIR/tests/run.sh" ] && echo 1)"

OUT=$(bash "$DIR/preflight" --version 2>&1)
ok "--version prints the version" "$(case $OUT in *"$VER"*) echo 1;; *) echo 0;; esac)" "got: $OUT"

OUT=$(cd "$DIR" && bash "$DIR/preflight" tests/fixtures/bad.sh 2>&1)
RC=$?
ok "it still finds a real problem from the archive" "$([ "$RC" = "1" ] && echo 1)" "exit $RC"
ok "and it names the line" "$(case $OUT in *"unquoted-rm"*) echo 1;; *) echo 0;; esac)"

OUT=$(cd "$DIR" && bash "$DIR/preflight" --fail-on info tests/fixtures/good.sh 2>&1)
RC=$?
ok "a clean script still passes" "$([ "$RC" = "0" ] && echo 1)" "exit $RC"

# the archive must not carry the work-in-progress files
ok "no scratch or debug files shipped" \
  "$(unzip -l "$ZIP" | grep -qE 'dbg|devrun|\.venv|node_modules|scan-report' && echo 0 || echo 1)"

echo
[ "$fail" -eq 0 ] && echo "package ok" || echo "$fail failed"
exit "$([ "$fail" -eq 0 ] && echo 0 || echo 1)"
