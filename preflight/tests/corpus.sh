#!/usr/bin/env bash
# Scan real shell scripts on this machine.  Two questions:
#   1. does the tool survive scripts it did not write?
#   2. does it report anything that is obviously not a finding?

set -uo pipefail

tool=/c/Users/njy76/.dsh-earn/product/preflight/bin/preflight
out=/c/Users/njy76/.dsh-earn/product/scan-report.txt

list=$(grep -rIl --include='*.sh' -m1 '^#!' /usr /c/Users/njy76/AppData/Local/hermes 2>/dev/null | head -60)

: >"$out"
n=0
skipped=0
for f in $list; do
  if ! bash -n "$f" 2>/dev/null; then
    skipped=$((skipped + 1))
    continue
  fi
  n=$((n + 1))
  printf '\n########## %s\n' "$f" >>"$out"
  timeout 90 bash "$tool" --only shebang --only errexit --only quot --only danger --only temp "$f" >>"$out" 2>&1
  printf 'exit=%s\n' "$?" >>"$out"
done
printf 'scanned %d valid scripts (%d skipped as invalid bash), report: %s\n' "$n" "$skipped" "$out"
