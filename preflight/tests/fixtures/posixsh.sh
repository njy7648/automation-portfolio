#!/bin/sh
# Asks for /bin/sh, where an EXIT trap is not guaranteed to run when a signal
# arrives -- the difference between "cleaned up" and "left a lock behind".
trap 'rm -f /tmp/lockfile' EXIT
: >/tmp/lockfile
echo working
