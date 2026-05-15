#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  service_setup.sh - Services & Storage
#  Usage: sudo ./service_setup.sh
#
#  What this does:
#    1/ Installs and enables Nginx
#    2/ Creates LVM volume (webvg/webdata), formats ext4,
#           mounts at /srv/portfolio/data with noexec,nosuid
#    3/ Сonfigures Nginx to serve `../website/index.html` file
# ─────────────────────────────────────────────

LOG_FILE="/var/log/bootstrap.log"
PORTFOLIO_DIR="/srv/portfolio"
MOUNT_POINT="/srv/portfolio/data"
VG_NAME="webvg"
LV_NAME="webdata"
LV_SIZE="512M"
DISK="/dev/sdb" # dick device path can be different

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "$LOG_FILE"
}

die() { log "ERROR: $*"; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root (sudo)"
touch "$LOG_FILE"; chmod 640 "$LOG_FILE"

log " Installing Nginx "

apt-get update -qq
apt-get install -y nginx
log "Nginx installed"

systemctl enable nginx
log "Nginx enabled (starts on boot)"

systemctl start nginx
log "Nginx started"

# Verify
if systemctl is-active --quiet nginx; then
    log "Nginx is active (running)"
else
    die "Nginx failed to start — check: journalctl -xeu nginx.service"
fi

echo ""
echo "systemctl status nginx"
systemctl status nginx --no-pager

#  LVM Volume

log "Setting up LVM"

# Install lvm2 if not present
apt-get install -y lvm2
log "lvm2 installed"

# ── Auto-detect an unused disk ───────────────────────────────
# Finds a block device that is NOT already a PV and has no partitions
if [[ -z "$DISK" ]]; then
    for dev in $(lsblk -dn -o NAME,TYPE | awk '$2=="disk"{print "/dev/"$1}'); do
        if ! pvs "$dev" &>/dev/null && [[ $(lsblk -n "$dev" | wc -l) -eq 1 ]]; then
            DISK="$dev"
            break
        fi
    done
fi

[[ -n "$DISK" ]] || die "No unused disk found. Set DISK=/dev/sdX manually at top of script."
log "Using disk: $DISK"

# ── Create Physical Volume ────────────────────────────────────
if pvs "$DISK" &>/dev/null; then
    log "PV on $DISK already exists — skipping pvcreate"
else
    pvcreate "$DISK"
    log "Created PV on $DISK"
fi

# ── Create Volume Group ───────────────────────────────────────
if vgs "$VG_NAME" &>/dev/null; then
    log "VG '$VG_NAME' already exists — skipping vgcreate"
else
    vgcreate "$VG_NAME" "$DISK"
    log "Created VG '$VG_NAME'"
fi

# ── Create Logical Volume ─────────────────────────────────────
if lvs "$VG_NAME/$LV_NAME" &>/dev/null; then
    log "LV '$LV_NAME' already exists — skipping lvcreate"
else
    lvcreate -L "$LV_SIZE" -n "$LV_NAME" "$VG_NAME"
    log "Created LV '$LV_NAME' ($LV_SIZE) in '$VG_NAME'"
fi

LV_PATH="/dev/$VG_NAME/$LV_NAME"

# ── Format as ext4 ───────────────────────────────────────────
if ! blkid "$LV_PATH" | grep -q ext4; then
    mkfs.ext4 "$LV_PATH"
    log "Formatted $LV_PATH as ext4"
else
    log "LV already formatted as ext4 — skipping mkfs"
fi

# ── Mount at /srv/portfolio/data ──────────────────────────────
mkdir -p "$MOUNT_POINT"

if mountpoint -q "$MOUNT_POINT"; then
    log "$MOUNT_POINT already mounted — skipping"
else
    mount -o noexec,nosuid "$LV_PATH" "$MOUNT_POINT"
    log "Mounted $LV_PATH at $MOUNT_POINT (noexec,nosuid)"
fi

# ── Add to /etc/fstab (idempotent) ───────────────────────────
FSTAB_ENTRY="$LV_PATH   $MOUNT_POINT   ext4   defaults,noexec,nosuid   0 2"
if grep -q "$LV_PATH" /etc/fstab; then
    log "fstab entry already exists - skipping"
else
    echo ""                          >> /etc/fstab
    echo "# LVM - portfolio data volume" >> /etc/fstab
    echo "$FSTAB_ENTRY"              >> /etc/fstab
    log "Added fstab entry: $FSTAB_ENTRY"
fi

echo ""
echo "─── lsblk ───"
lsblk
echo ""
echo "─── df -h $MOUNT_POINT ───"
df -h "$MOUNT_POINT"

# ─────────────────────────────────────────────
#  Custom Web Page & Nginx Config
# ─────────────────────────────────────────────

log "─── Creating Nginx config ───"

mkdir -p "$PORTFOLIO_DIR"
cp ./website/index.html "$PORTFOLIO_DIR/"

chown root:webteam "$PORTFOLIO_DIR/index.html" 2>/dev/null || true
chmod 664 "$PORTFOLIO_DIR/index.html"
log "Created $PORTFOLIO_DIR/index.html"

# Add www-data to webteam so nginx can read the 2770 directory
usermod -aG webteam www-data 2>/dev/null || true
log "Added www-data to webteam group"

# Write Nginx site config
mkdir -p /etc/nginx/sites-available /etc/nginx/sites-enabled
cp ./configs/nginx.conf  /etc/nginx/sites-available/portfolio

ln -sf /etc/nginx/sites-available/portfolio /etc/nginx/sites-enabled/portfolio
rm -f /etc/nginx/sites-enabled/default
log "Nginx site config written and enabled"

# Test and reload
nginx -t
systemctl reload nginx
log "Nginx reloaded"

echo ""
echo "─── curl -s localhost | head -10 ───"
curl -s localhost | head -10

log "─────────────────────────────────────────────"
log "Setup complete. Summary:"
log "  Nginx:   active on port 80"
log "  LVM:     $LV_PATH -> $MOUNT_POINT"
log "  Web root: $PORTFOLIO_DIR"
log "─────────────────────────────────────────────"