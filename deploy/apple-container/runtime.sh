#!/bin/bash
set -euo pipefail
# shellcheck source=runtime-common.sh
source "$(dirname "$0")/runtime-common.sh"

case "$1" in
  stop|stop-all|shutdown)
    command=$1
    shift
    status=$(runtime_status)
    if [ "$status" = stopped ]; then exit 0; fi
    if [ "$command" = shutdown ] && clients_active; then
      echo 'Wait for active CBRAIN commands to finish before shutdown.' >&2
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
