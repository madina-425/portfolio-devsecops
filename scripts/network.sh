#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────
#  network.sh — Network Configuration
#  Usage: sudo ./network.sh
#
#  What this does:
#    1/ Shows all network interfaces and IP addresses
#    2/ Shows the routing table
#    3/ Shows DNS resolver configuration
#    4/ Resolves google.com via DNS
#    5/ Tests external connectivity with ping
# ─────────────────────────────────────────────

LOG_FILE="/var/log/bootstrap.log"

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    echo "$msg" >> "$LOG_FILE"
}

[[ $EUID -eq 0 ]] || { echo "Run with sudo"; exit 1; }
touch "$LOG_FILE"; chmod 640 "$LOG_FILE"

log "Network Configuration"

# Network interfaces and IP addresses 
echo ""
echo "ip addr show"
ip addr show
log "Network interfaces listed"

# Routing table 
echo ""
echo "ip route"
ip route
log "Routing table displayed"

# DNS resolver configuration
echo ""
echo "cat /etc/resolv.conf"
cat /etc/resolv.conf
log "DNS config displayed"

# DNS resolution test
echo ""
echo "dig google.com +short"
dig google.com +short
log "DNS resolution test complete"

# Connectivity test 
echo ""
echo "ping -c 4 8.8.8.8"
ping -c 4 8.8.8.8
log "Ping test complete"