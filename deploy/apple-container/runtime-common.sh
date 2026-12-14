#!/bin/bash
# Coordinate the shared Apple runtime across checkouts and concurrent clients.
set -euo pipefail
umask 077
state="${TMPDIR:-/tmp}/cbrain-apple-runtime-$UID"
if [ "$1" != locked ]; then
  mkdir -p "$state"
  exec lockf -k "$state/lock" /bin/bash "$0" locked "$@"
fi
shift

runtime_status() {
  local status
  if status=$(container system status --format json); then
    echo running
  elif [[ "${status//[[:space:]]/}" == *'"status":"unregistered"'* ]]; then
    echo stopped
  else
    echo "Cannot determine Apple container runtime status: $status" >&2
    return 1
  fi
}

shutdown_runtime() {
  local active status
  active=$(container list --quiet)
  if [[ -n "$active" && "$active" != buildkit ]]; then
    echo "Leaving the runtime up because other containers are running: $active" >&2
    return 1
  fi
  container system stop
  status=$(runtime_status)
  if [ "$status" != stopped ]; then
    echo 'Apple container runtime is still running.' >&2
    return 1
  fi
}

# Ignore abandoned registrations after an untrappable exit.
clients_active() {
  local marker
  for marker in "$state"/client-*; do
    [ -f "$marker" ] || continue
    if kill -0 "${marker##*-}" 2>/dev/null; then return 0; fi
    rm -f "$marker"
  done
  return 1
}
