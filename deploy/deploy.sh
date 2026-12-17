#!/usr/bin/env bash
# Pull, build and restart. Run as root on the Droplet (also used for every later deploy).
set -euo pipefail

APP_DIR=/opt/nudoor
cd "$APP_DIR"
sudo -u nudoor git pull --ff-only

cd "$APP_DIR/site"
# NEXT_PUBLIC_* values are inlined at build time, so load the env file for the build.
set -a
. /etc/nudoor.env
set +a
sudo -u nudoor --preserve-env bash -c 'npm ci && npm run build'

systemctl restart nudoor
sleep 3
systemctl is-active nudoor
curl -fsS -o /dev/null -w "local check: HTTP %{http_code}\n" http://127.0.0.1:3000/
