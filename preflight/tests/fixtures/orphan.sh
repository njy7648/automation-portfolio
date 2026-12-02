#!/bin/bash
# Deletes its own scratch directory at the end -- but not when it is killed.
# The classic "trap cleanup EXIT with no signal trap and no $?-preserving
# cleanup" shape: kill it during the sleep and the temp file survives.
set -euo pipefail

work=$(mktemp -d)
tmpfile="$work/state.tmp"
printf 'run started\n' >"$tmpfile"

# Long enough that preflight's SIGTERM lands in the middle of it.
sleep 3

rm -rf -- "$work"
echo finished
