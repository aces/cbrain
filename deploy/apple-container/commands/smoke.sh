#!/bin/bash
set -euo pipefail
container exec -w /opt/cbrain/BrainPortal "$3" bundle exec rake \
  -r /opt/cbrain/deploy/apple-container/smoke.rb db:local:smoke
