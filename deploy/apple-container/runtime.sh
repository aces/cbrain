#!/bin/bash
# Coordinate the shared Apple runtime across checkouts and concurrent spec runs.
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
tests_active() {
  local marker
  for marker in "$state"/test-*; do
    [ -f "$marker" ] || continue
    if kill -0 "${marker##*-}" 2>/dev/null; then return 0; fi
    rm -f "$marker"
  done
  return 1
}

case "$1" in
  test-start)
    status=$(runtime_status)
    if ! tests_active; then
      rm -f "$state/stop-runtime" "$state/stop-builder"
      if [ "$status" = stopped ]; then
        touch "$state/stop-runtime"
      fi
    fi
    touch "$state/test-$2"
    if [ "$status" = stopped ]; then
      container system start
    fi
    ;;
  test-build)
    active=$(container list --quiet)
    if ! grep -Fxq buildkit <<< "$active"; then touch "$state/stop-builder"; fi
    ;;
  test-end)
    [ -f "$state/test-$2" ] || exit 0
    rm -f "$state/test-$2"
    if tests_active; then exit 0; fi
    status=$(runtime_status)
    if [ "$status" = running ]; then
      active=$(container list --quiet)
      if [ -f "$state/stop-builder" ] && grep -Fxq buildkit <<< "$active"; then
        container stop buildkit
        active=$(container list --quiet)
        if grep -Fxq buildkit <<< "$active"; then
          echo 'BuildKit is still running.' >&2
          exit 1
        fi
      fi
      if [ -f "$state/stop-runtime" ]; then
        if [ -z "$active" ]; then
          shutdown_runtime
        else
          echo "Leaving the runtime up for containers started during tests: $active" >&2
        fi
      fi
    fi
    rm -f "$state/stop-runtime" "$state/stop-builder"
    ;;
  stop|stop-all|shutdown)
    command=$1
    shift
    status=$(runtime_status)
    if [ "$status" = stopped ]; then exit 0; fi
    if [ "$command" = shutdown ] && tests_active; then
      echo 'Wait for isolated CBRAIN tests to finish before shutdown.' >&2
      exit 1
    fi
    active=$(container list --quiet)
    for service in "$@"; do
      if grep -Fxq "$service" <<< "$active"; then container stop "$service"; fi
    done
    active=$(container list --quiet)
    for service in "$@"; do
      if grep -Fxq "$service" <<< "$active"; then
        echo "$service is still running." >&2
        exit 1
      fi
    done
    if [ "$command" = shutdown ]; then shutdown_runtime; fi
    ;;
esac
