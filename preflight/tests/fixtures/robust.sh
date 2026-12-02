#!/bin/bash
# A backup that is safe to interrupt.  Everything it creates is tracked in a
# single variable, and one trap cleans up however the script ends: success, an
# error under `set -e`, or SIGINT/SIGTERM.

set -euo pipefail

readonly SRC=${1:?usage: backup.sh <source-dir>}
readonly DEST=${2:-./backups}
LOCK=""
STAGE=""
CHILD=""

cleanup() {
  local rc=$?
  trap - EXIT INT TERM HUP
  set +e
  if [ -n "$CHILD" ]; then
    kill -TERM -- "-$CHILD" 2>/dev/null
    wait "$CHILD" 2>/dev/null
  fi
  [ -n "$STAGE" ] && rm -rf -- "$STAGE"
  [ -n "$LOCK" ] && rm -f -- "$LOCK"
  exit "$rc"
}

# INT, TERM and HUP all route through EXIT; set -e routes errors there too.
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

[ -d "$SRC" ] || { printf 'backup: no such directory: %s\n' "$SRC" >&2; exit 2; }
mkdir -p -- "$DEST"

LOCK="$DEST/.backup.lock"
# noclobber makes the create atomic: two runs cannot both win.
if ! ( set -o noclobber; : >"$LOCK" ) 2>/dev/null; then
  printf 'backup: another run holds %s\n' "$LOCK" >&2
  exit 3
fi

STAGE=$(mktemp -d "$DEST/.stage.XXXXXX")
archive="$DEST/backup-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"

# Compress in the background so the trap above has something to interrupt.
tar -czf "$STAGE/out.tar.gz" -C "$SRC" . &
CHILD=$!
wait "$CHILD"
CHILD=""

# Publish atomically: a half-written archive never appears under its final name.
mv -- "$STAGE/out.tar.gz" "$archive"
printf '%s\n' "$archive"
