#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  nginx-setup.sh - Nginx Installation & Config
#  Usage: sudo ./scripts/nginx-setup.sh
# ─────────────────────────────────────────────

LOG_FILE="/var/log/bootstrap.log"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIGS_DIR="${REPO_DIR}/configs"

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "$LOG_FILE"
}

die() { log "ERROR: $*"; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root (sudo)"
mkdir -p "$CONFIGS_DIR"

log "Configuring Nginx"

# Install Nginx
apt-get install -y nginx
log "nginx installed/verified"

# Apply hardened nginx config from repo
if [[ -f "$CONFIGS_DIR/nginx.conf" ]]; then
    cp "$CONFIGS_DIR/nginx.conf" /etc/nginx/nginx.conf
    log "Applied nginx.conf from $CONFIGS_DIR/nginx.conf"
fi

# Test nginx config
nginx -t && log "nginx config syntax OK" || die "nginx config has errors!"

# Enable and start Nginx
systemctl enable nginx
systemctl restart nginx
log "nginx enabled and restarted"

log "Nginx setup complete"