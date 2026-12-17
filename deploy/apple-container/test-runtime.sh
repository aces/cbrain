#!/bin/bash
# Take the same lock as stop and shutdown before changing shared state.
set -euo pipefail
# shellcheck source=runtime-common.sh
source "$(dirname "$0")/runtime-common.sh"

case "$1" in
  test-start)
    status=$(runtime_status)
    if ! clients_active; then
      rm -f "$state/stop-runtime" "$state/stop-builder"
      if [ "$status" = stopped ]; then
        touch "$state/stop-runtime"
      fi
    fi
    touch "$state/client-$2"
    if [ "$status" = stopped ]; then
      container system start
    fi
    ;;
  test-build)
    active=$(container list --quiet)
    if ! grep -Fxq buildkit <<< "$active"; then touch "$state/stop-builder"; fi
    ;;
  test-end)
    [ -f "$state/client-$2" ] || exit 0
    rm -f "$state/client-$2"
    if clients_active; then exit 0; fi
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
esac
