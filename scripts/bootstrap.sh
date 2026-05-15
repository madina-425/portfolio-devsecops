#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  bootstrap.sh - Portfolio server setup script
#  Usage: sudo ./bootstrap.sh --user webadmin

#  What this does:
#    1/ Creates webadmin user (with sudo) and visitor user (no sudo)
#    2/ Creates webteam group and adds webadmin to it
#    3/ Creates /srv/portfolio with SGID bit and correct permissions
#    4/ Logs every action with timestamp to /var/log/bootstrap.log
# ─────────────────────────────────────────────

LOG_FILE="/var/log/bootstrap.log"
VISITOR_USER="visitor"
GROUP_NAME="webteam"
PORTFOLIO_DIR="/srv/portfolio"
WEBADMIN_USER=""

# Helpers 

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "$LOG_FILE"
}

die() {
    log "ERROR: $*"
    exit 1
}

# Argument parsing 

usage() {
    echo "Usage: sudo $0 --user <webadmin_username>"
    exit 1
}

[[ $# -lt 2 ]] && usage

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)
            [[ -n "${2:-}" ]] || die "--user requires a non-empty argument"
            WEBADMIN_USER="$2"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1"
            usage
            ;;
    esac
done

[[ -n "$WEBADMIN_USER" ]] || die "--user argument is required"

# Must run as root 

[[ $EUID -eq 0 ]] || die "This script must be run as root (use sudo)"

# Ensure log file exists and is writable
touch "$LOG_FILE"
chmod 640 "$LOG_FILE"

log "Starting bootstrap for webadmin user: $WEBADMIN_USER"

# Create webadmin user 

if id "$WEBADMIN_USER" &>/dev/null; then
    log "User '$WEBADMIN_USER' already exists — skipping creation"
else
    useradd -m -s /bin/bash "$WEBADMIN_USER"
    log "Created user '$WEBADMIN_USER'"
fi

# Grant sudo privileges (add to sudo group)
if groups "$WEBADMIN_USER" | grep -qw sudo; then
    log "User '$WEBADMIN_USER' already in sudo group — skipping"
else
    usermod -aG sudo "$WEBADMIN_USER"
    log "Granted sudo privileges to '$WEBADMIN_USER'"
fi

# Create visitor user 

if id "$VISITOR_USER" &>/dev/null; then
    log "User '$VISITOR_USER' already exists — skipping creation"
else
    useradd -m -s /bin/bash "$VISITOR_USER"
    log "Created user '$VISITOR_USER' (no sudo)"
fi

# Create webteam group

if getent group "$GROUP_NAME" &>/dev/null; then
    log "Group '$GROUP_NAME' already exists — skipping creation"
else
    groupadd "$GROUP_NAME"
    log "Created group '$GROUP_NAME'"
fi

# Add webadmin to webteam
if groups "$WEBADMIN_USER" | grep -qw "$GROUP_NAME"; then
    log "User '$WEBADMIN_USER' already in group '$GROUP_NAME' — skipping"
else
    usermod -aG "$GROUP_NAME" "$WEBADMIN_USER"
    log "Added '$WEBADMIN_USER' to group '$GROUP_NAME'"
fi

# Create /srv/portfolio directory

if [[ -d "$PORTFOLIO_DIR" ]]; then
    log "Directory '$PORTFOLIO_DIR' already exists — skipping creation"
else
    mkdir -p "$PORTFOLIO_DIR"
    log "Created directory '$PORTFOLIO_DIR'"
fi

# Set ownership: root:webteam
chown root:"$GROUP_NAME" "$PORTFOLIO_DIR"
log "Set ownership of '$PORTFOLIO_DIR' to root:$GROUP_NAME"

# Set permissions:
#   2770 = SGID + rwxrwx--- 
#   - SGID (2): new files inherit webteam group
#   - owner (root): rwx
#   - group (webteam): rwx (read/write/cd into dir)
#   - others: --- (visitor and others: no access)
chmod 2770 "$PORTFOLIO_DIR"
log "Set permissions on '$PORTFOLIO_DIR' to 2770 (SGID + rwxrws---)"