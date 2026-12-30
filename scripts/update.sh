#!/bin/sh
# Pull new images for the apps and recreate only the containers whose image
# changed. Run by the updater container on its schedule, or by `make update`.
# Each app is pulled on its own and retried, because registries sometimes refuse
# parallel or repeated requests. One app that fails does not hold back the others.
# The last line is "update: done" or "update: FAILED <apps>", for monitoring.
set -eu
cd "$(dirname "$0")/.."
apps="holyarrs qbittorrent jellyfin"
attempts=5
delay="${UPDATE_RETRY_DELAY:-30}"

log() { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) update: $*"; }

pull() {
  try=1
  until docker compose pull --quiet "$1"; do
    [ "$try" -lt "$attempts" ] || return 1
    log "$1 pull failed, attempt $try of $attempts"
    sleep $((delay * try))
    try=$((try + 1))
  done
}

failed=""
for app in $apps; do
  log "pulling $app"
  if ! pull "$app" || ! docker compose up -d --no-deps "$app"; then
    failed="$failed $app"
  fi
done
docker image prune -f >/dev/null || log "image cleanup failed"

if [ -n "$failed" ]; then
  log "FAILED$failed"
  exit 1
fi
log "done"
