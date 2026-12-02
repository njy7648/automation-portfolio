#!/usr/bin/env bash
# A careful script: the same job, with the mistakes fixed.  preflight should
# report nothing above "info" for it.  It does real work only on $1, so it is
# safe to run in a scratch directory.

set -euo pipefail

work=$(mktemp -d)
cleanup() {
  local rc=$?
  rm -rf -- "$work"
  return $rc
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

target=${1:-./data}
[ -d "$target" ] || { printf 'no such directory: %s\n' "$target" >&2; exit 2; }

shopt -s nullglob
files=("$target"/*.txt)
if [ ${#files[@]} -eq 0 ]; then
  printf 'nothing to do in %s\n' "$target"
  exit 0
fi
for f in "${files[@]}"; do
  printf 'processing %s\n' "$f"
  cp -- "$f" "$work/"
done
printf 'done, %d file(s)\n' "${#files[@]}"
