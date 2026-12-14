#!/bin/bash
# Run the checkout's portal specs with disposable application and database containers.
set -euo pipefail

if [ "${1:-}" = inside ]; then
  shift
  cd /opt/cbrain
  rsync -a --delete --exclude-from=/source/.dockerignore --exclude=Gemfile.lock --exclude=.DS_Store /source/ ./
  cd BrainPortal
  bundle check
  bash ../.github/workflows/scripts/make_database_yml.sh > config/database.yml
  bundle exec rake cbrain:plugins:install:plugins
  echo 'Preparing disposable test database...'
  if ! bundle exec rake db:schema:load db:seed db:seed:test:bourreau db:sanity:check > /tmp/cbrain-test-prepare.log 2>&1; then
    cat /tmp/cbrain-test-prepare.log >&2
    exit 1
  fi
  if [ "$#" -eq 0 ]; then
    set -- spec
  fi
  exec bundle exec rspec "$@"
fi

root=$1
image=$2
shift 3
command -v python3 >/dev/null || { echo 'Python 3 is required.' >&2; exit 1; }
state=$(mktemp -d)
name="cbrain-test-$(openssl rand -hex 6)"
db="$name-db"
runner="$name-app"
runtime="$root/deploy/apple-container/test-runtime.sh"
cleanup() {
  local result=$? failed=0 service
  trap '' INT TERM
  for service in "$runner" "$db"; do
    container delete --force "$service" >/dev/null 2>&1 || true
  done
  container network delete "$name" >/dev/null 2>&1 || true
  if container list --all --quiet | grep -Fx -e "$runner" -e "$db" >/dev/null ||
     container network list --quiet | grep -Fx "$name" >/dev/null; then
    echo "Disposable test resources remain for $name." >&2
    failed=1
  fi
  rm -rf "$state" || failed=1
  /bin/bash "$runtime" test-end "$$" || failed=1
  if [ "$result" = 0 ]; then result=$failed; fi
  exit "$result"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

/bin/bash "$runtime" test-start "$$"
if ! container image inspect "$image" >/dev/null 2>&1; then
  /bin/bash "$runtime" test-build
  "$root/deploy/apple-container/apple-container.sh" build
fi

umask 077
{
  echo 'RAILS_ENV=test'
  echo 'MARIADB_DATABASE=cbrain_test'
  echo 'MARIADB_USER=cbrain_user'
  echo 'MARIADB_PORT=3306'
  echo "MARIADB_PASSWORD=$(openssl rand -hex 24)"
  echo "MARIADB_ROOT_PASSWORD=$(openssl rand -hex 24)"
  echo 'CBRAIN_RAILS_APP_NAME=LocalPortalTest'
} > "$state/env"
container network create "$name" >/dev/null
container run -d --name "$db" --network "$name" --memory 1G \
  --env-file "$state/env" docker.io/library/mariadb:10.11 >/dev/null
ready=false
for _attempt in {1..60}; do
  if container exec "$db" healthcheck.sh --connect --innodb_initialized >/dev/null 2>&1; then
    ready=true
    break
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  echo 'Test database did not become ready.' >&2
  container logs "$db" >&2
  exit 1
fi
address=$(container inspect "$db" | python3 -c 'import json,sys; print(json.load(sys.stdin)[0]["status"]["networks"][0]["ipv4Address"].split("/")[0])')
container run --name "$runner" --network "$name" --cpus 2 --memory 3G \
  --env-file "$state/env" -e "MARIADB_HOST=$address" -e "CI=${CI:-}" \
  -v "$root:/source:ro" --entrypoint /bin/bash "$image" \
  /source/deploy/apple-container/commands/test.sh inside "$@"
