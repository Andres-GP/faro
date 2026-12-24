#!/usr/bin/env bash
# Runs on the server every 5 minutes (faro-update.timer) and once on first boot.
# Pull-based deploy: the server needs no inbound access from CI and holds no
# GitHub credentials. Merging to main is the deploy.
set -euo pipefail

SRC=/opt/faro/src
ENV_FILE=/opt/faro/.env
RUNTIME=/opt/faro/runtime.env
exec 9>/run/faro-update.lock
flock -n 9 || exit 0

cd "$SRC"
git fetch --quiet --depth 1 origin main
if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
  git reset --quiet --hard origin/main
  echo "faro: updated to $(git rev-parse --short HEAD)"
  # The new script may differ from the one running; hand over to it.
  exec "$SRC/deploy/update.sh"
fi

# The public IPv4 never shows up in instance metadata on OCI, so ask the internet.
ip=""
for url in https://checkip.amazonaws.com https://ifconfig.me/ip https://api.ipify.org; do
  ip="$(curl -fsS --max-time 5 "$url" | tr -d '[:space:]')" && [[ "$ip" =~ ^[0-9.]+$ ]] && break
  ip=""
done
if [[ -z "$ip" ]] && [[ -f "$RUNTIME" ]]; then
  echo "faro: could not resolve public ip, keeping the last one"
else
  [[ -n "$ip" ]] || { echo "faro: no public ip yet" >&2; exit 1; }
  echo "FARO_DOMAIN=faro-${ip//./-}.sslip.io" > "$RUNTIME"
fi

docker compose \
  --project-name faro \
  --project-directory "$SRC/deploy" \
  --file "$SRC/deploy/compose.yml" \
  --env-file "$ENV_FILE" \
  --env-file "$RUNTIME" \
  up --detach --pull missing --remove-orphans --wait --wait-timeout 600 \
  || { echo "faro: compose up did not settle" >&2; exit 1; }

docker image prune --force --filter "until=168h" > /dev/null
