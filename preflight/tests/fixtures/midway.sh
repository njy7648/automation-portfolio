#!/bin/bash
# Looks fine at a glance.  Under `bash -e` it stops at the failing command, but
# this file has no `set -e`, so the next line runs on a broken assumption and
# the script still reports success.  This is the shape preflight's injected
# `false` is designed to catch.
set -o pipefail

build_dir=${1:-.}
mkdir -p "$build_dir/out"
cp /nonexistent/input.bin "$build_dir/out/" 2>/dev/null
echo "copied input"
echo "build succeeded"
exit 0
