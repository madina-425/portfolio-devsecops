#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  ssh-hardening.sh - SSH Key & Config Hardening
#  Usage: sudo ./scripts/ssh-hardening.sh
# ─────────────────────────────────────────────

LOG_FILE="/var/log/bootstrap.log"
WEBADMIN_USER="webadmin"
SSH_KEY_PATH="/root/.ssh/id_ed25519"
SSHD_CONFIG="/etc/ssh/sshd_config"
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

log "SSH Hardening"

# Install OpenSSH server
apt-get install -y openssh-server 2>/dev/null
log "openssh-server installed/verified"

# Generate Ed25519 key pair
mkdir -p /root/.ssh
chmod 700 /root/.ssh

if [[ -f "$SSH_KEY_PATH" ]]; then
    log "Ed25519 key already exists at $SSH_KEY_PATH — skipping"
else
    ssh-keygen -t ed25519 \
        -f "$SSH_KEY_PATH" \
        -N "" \
        -C "webadmin@portfolio-server"
    log "Generated Ed25519 key pair at $SSH_KEY_PATH"
fi

echo ""
echo "Public key:"
cat "${SSH_KEY_PATH}.pub"

# Install public key for webadmin
WEBADMIN_HOME=$(getent passwd "$WEBADMIN_USER" | cut -d: -f6)
[[ -n "$WEBADMIN_HOME" ]] || die "User '$WEBADMIN_USER' not found. Run bootstrap.sh first."

mkdir -p "${WEBADMIN_HOME}/.ssh"
chmod 700 "${WEBADMIN_HOME}/.ssh"

# Append key only if not already present
if grep -qF "$(cat ${SSH_KEY_PATH}.pub)" "${WEBADMIN_HOME}/.ssh/authorized_keys" 2>/dev/null; then
    log "Public key already in authorized_keys — skipping"
else
    cat "${SSH_KEY_PATH}.pub" >> "${WEBADMIN_HOME}/.ssh/authorized_keys"
    log "Added public key to ${WEBADMIN_HOME}/.ssh/authorized_keys"
fi

chmod 600 "${WEBADMIN_HOME}/.ssh/authorized_keys"
chown -R "$WEBADMIN_USER:$WEBADMIN_USER" "${WEBADMIN_HOME}/.ssh"
log "Fixed ownership and permissions on .ssh/"

# Apply hardened sshd config from repo
if [[ -f "$CONFIGS_DIR/sshd_config" ]]; then
    cp "$CONFIGS_DIR/sshd_config" "$SSHD_CONFIG"
    log "Applied hardened sshd_config from $CONFIGS_DIR/sshd_config"
fi

# Validate config
mkdir -p /run/sshd
sshd -t && log "sshd config syntax OK" || die "sshd config has errors!"

echo ""
echo "Current sshd settings:"
sshd -T | grep -E 'passwordauthentication|permitrootlogin|^port |maxauthtries'

# Restart sshd
systemctl restart sshd 2>/dev/null || service ssh restart 2>/dev/null || true
log "sshd restarted"

log "SSH Hardening complete"