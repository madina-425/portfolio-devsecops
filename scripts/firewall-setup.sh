#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  firewall-setup.sh - UFW Firewall Configuration
#  Usage: sudo ./scripts/firewall-setup.sh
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

log "Configuring UFW Firewall"

# Install UFW
apt-get install -y ufw
log "ufw installed/verified"

# Reset and apply rules from scratch
ufw --force reset
log "UFW reset to defaults"

ufw default deny incoming
ufw default allow outgoing
log "Default policies: deny incoming, allow outgoing"

ufw allow 2222/tcp comment 'SSH hardened port'
log "Allowed SSH on port 2222/tcp"

ufw allow 80/tcp comment 'HTTP - Nginx'
ufw allow 443/tcp comment 'HTTPS - Nginx TLS'
log "Allowed HTTP (80) and HTTPS (443)"

ufw logging low
log "UFW logging enabled (low)"

ufw --force enable
log "UFW enabled"

echo ""
echo "UFW Status"
ufw status verbose

# Save current UFW rules to configs for reference
ufw status verbose > "$CONFIGS_DIR/ufw-status.txt" 2>/dev/null || true
log "Saved UFW status to $CONFIGS_DIR/ufw-status.txt"

log "Firewall setup complete"