#!/usr/bin/env bash
# wait-for-greeter GREETER waits, for up to 10 seconds, until GREETER's login-chime is done. The
# session's WirePlumber runs it before it starts, so that it doesn't find the sound card busy when
# it sets it up, in case of a login before the chime is done.
set -euo pipefail

greeter=$1
for _ in $(seq 200); do
  if ! pgrep -u "$greeter" -f login-chime >/dev/null; then
    exit 0
  fi
  sleep 0.05
done
echo "$greeter's login-chime is still running after 10s; setting up the sound cards anyway." >&2
