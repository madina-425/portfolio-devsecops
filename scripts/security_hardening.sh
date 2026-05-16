#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  security_hardening.sh - Orchestrator
#  Usage: sudo ./scripts/security_hardening.sh
#
#  Runs all hardening scripts in order:
#    1/ ssh-hardening.sh
#    2/ firewall-setup.sh
#    3/ nginx-setup.sh
# ─────────────────────────────────────────────

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPTS_DIR="${REPO_DIR}/scripts"

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "/var/log/bootstrap.log"
}

die() { log "ERROR: $*"; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root (sudo)"

log "Starting Security Hardening"

# Run each hardening script
bash "${SCRIPTS_DIR}/ssh-hardening.sh" || die "ssh-hardening.sh failed"
bash "${SCRIPTS_DIR}/firewall-setup.sh" || die "firewall-setup.sh failed"
bash "${SCRIPTS_DIR}/nginx-setup.sh" || die "nginx-setup.sh failed"

log "Security Hardening Complete"