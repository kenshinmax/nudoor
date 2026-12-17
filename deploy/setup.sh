#!/usr/bin/env bash
# One-time setup for a fresh Ubuntu 24.04 Droplet. Run as root:
#   bash setup.sh nudoor.biz https://github.com/kenshinmax/nudoor.git
set -euo pipefail

DOMAIN="${1:?usage: setup.sh <domain> <git-repo-url>}"
REPO="${2:?usage: setup.sh <domain> <git-repo-url>}"
APP_DIR=/opt/nudoor

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y curl git ufw ca-certificates gnupg debian-keyring debian-archive-keyring apt-transport-https unattended-upgrades

# Swap: next build needs more than 512 MB of RAM. Harmless on a 1 GB Droplet.
if ! swapon --show | grep -q /swapfile; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Node 22 (the project requires 22.x)
if ! command -v node >/dev/null || ! node -v | grep -q '^v22'; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi

# Caddy (automatic HTTPS)
if ! command -v caddy >/dev/null; then
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update
  apt-get install -y caddy
fi

# Firewall: SSH, HTTP, HTTPS only. The app listens on localhost, never exposed directly.
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

# App user and code
id nudoor >/dev/null 2>&1 || useradd --system --create-home --shell /usr/sbin/nologin nudoor
[ -d "$APP_DIR/.git" ] || git clone "$REPO" "$APP_DIR"
chown -R nudoor:nudoor "$APP_DIR"

# Secrets file (root-readable only). Fill it in, then run deploy.sh.
if [ ! -f /etc/nudoor.env ]; then
  cp "$APP_DIR/site/.env.example" /etc/nudoor.env
  sed -i "s#^NEXT_PUBLIC_SITE_URL=.*#NEXT_PUBLIC_SITE_URL=https://$DOMAIN#" /etc/nudoor.env
  chmod 600 /etc/nudoor.env
  chown root:root /etc/nudoor.env
fi

install -m 644 "$APP_DIR/deploy/nudoor.service" /etc/systemd/system/nudoor.service
sed "s/__DOMAIN__/$DOMAIN/g" "$APP_DIR/deploy/Caddyfile" > /etc/caddy/Caddyfile
systemctl daemon-reload
systemctl enable nudoor
systemctl reload caddy || systemctl restart caddy

echo
echo "Setup done. Next:"
echo "  1. Edit /etc/nudoor.env and fill in the real keys."
echo "  2. Run: bash $APP_DIR/deploy/deploy.sh"
