#!/usr/bin/env bash
# dev helper: run preflight on every fixture and show only findings
cd "$(dirname "$0")/.." || exit 1
for f in tests/fixtures/*.sh; do
  printf '\n########## %s\n' "$f"
  bash bin/preflight "$f" 2>&1 | sed -n '/^static/,$p'
done
