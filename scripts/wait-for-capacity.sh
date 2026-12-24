#!/usr/bin/env bash
# Retries `tofu apply` until Oracle has Always Free Ampere capacity.
#
#   INTERVAL=300 ON_SUCCESS=./my-hook.sh scripts/wait-for-capacity.sh
#
# Stops on success (and runs ON_SUCCESS once), or on any error that is not a
# capacity error, so a real misconfiguration never loops forever. Retrying every
# few minutes is what Oracle suggests for "Out of host capacity"; anything much
# faster only adds load to the API.
set -uo pipefail

INFRA="$(cd "$(dirname "$0")/../infra" && pwd)"
INTERVAL="${INTERVAL:-300}"
MARKER="${MARKER:-$INFRA/.capacity-done}"
ON_SUCCESS="${ON_SUCCESS:-}"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }

if [[ -f "$MARKER" ]]; then
  log "already provisioned ($MARKER exists), nothing to do"
  exit 0
fi

attempt=0
while true; do
  attempt=$((attempt + 1))
  out="$(tofu -chdir="$INFRA" apply -input=false -auto-approve -no-color 2>&1)"
  if grep -q "Apply complete" <<< "$out"; then
    log "attempt $attempt: provisioned"
    tofu -chdir="$INFRA" output -no-color url public_ip
    touch "$MARKER"
    if [[ -n "$ON_SUCCESS" ]]; then
      log "running $ON_SUCCESS"
      "$ON_SUCCESS"
    fi
    exit 0
  fi
  if grep -qi "out of host capacity\|out of capacity" <<< "$out"; then
    log "attempt $attempt: no capacity yet"
  elif grep -qi "TooManyRequests\|429" <<< "$out"; then
    log "attempt $attempt: rate limited, backing off"
    sleep "$INTERVAL"
  else
    log "attempt $attempt: stopped on an error that retrying will not fix:"
    grep -E "Error:" <<< "$out" | head -5
    exit 2
  fi
  sleep "$INTERVAL"
done
