#!/usr/bin/env bash
# =============================================================================
# Kinder OS - System Audit Script
# Audita el sistema en busca de problemas comunes
# =============================================================================

set -euo pipefail

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

ok() { echo -e "  ${GREEN}✓${NC} $1"; }
warn() { echo -e "  ${YELLOW}⚠${NC} $1"; }
fail() { echo -e "  ${RED}✗${NC} $1"; }
section() { echo -e "\n${BLUE}==>${NC} $1"; }

# =============================================================================
section "System Information"
# =============================================================================

echo "  Hostname: $(hostname)"
echo "  Kernel: $(uname -r)"
echo "  Uptime: $(uptime -p 2>/dev/null || uptime)"
echo "  Users logged in: $(who | wc -l)"

# =============================================================================
section "Disk Usage"
# =============================================================================

df -h / | tail -1 | awk '{
    usage=$5; gsub(/%/,"",usage);
    if (usage > 90) printf "  \033[31m⚠ Disk usage: %s\033[0m\n", $0;
    else if (usage > 80) printf "  \033[33m⚠ Disk usage: %s\033[0m\n", $0;
    else printf "  \033[32m✓ Disk usage: %s\033[0m\n", $0;
}'

# Btrfs specific
if mount | grep -q "btrfs"; then
    echo "  Filesystem: Btrfs"
    btrfs filesystem usage / 2>/dev/null | grep "Device size" || true
fi

# =============================================================================
section "Memory"
# =============================================================================

free -h | awk '/^Mem:/ {
    total=$2; used=$3;
    pct=int(used*100/total);
    if (pct > 90) printf "  \033[31m⚠ Memory: %s/%s (%d%%)\033[0m\n", used, total, pct;
    else if (pct > 80) printf "  \033[33m⚠ Memory: %s/%s (%d%%)\033[0m\n", used, total, pct;
    else printf "  \033[32m✓ Memory: %s/%s (%d%%)\033[0m\n", used, total, pct;
}'

# =============================================================================
section "System Services"
# =============================================================================

failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l)
if [[ $failed -gt 0 ]]; then
    fail "$failed failed service(s)"
    systemctl --failed --no-legend 2>/dev/null | head -5 | while read -r line; do
        echo "    - $line"
    done
else
    ok "No failed services"
fi

# =============================================================================
section "User Services"
# =============================================================================

user_failed=$(systemctl --user --failed --no-legend 2>/dev/null | wc -l)
if [[ $user_failed -gt 0 ]]; then
    warn "$user_failed failed user service(s)"
else
    ok "No failed user services"
fi

# =============================================================================
section "Package System"
# =============================================================================

# Check for orphaned packages
orphans=$(pacman -Qdtq 2>/dev/null | wc -l)
if [[ $orphans -gt 0 ]]; then
    warn "$orphans orphaned package(s)"
else
    ok "No orphaned packages"
fi

# Check for AUR packages
aur_pkgs=$(pacman -Qm 2>/dev/null | wc -l)
echo "  AUR packages: $aur_pkgs"

# Pacman cache size
cache_size=$(du -sh /var/cache/pacman/pkg 2>/dev/null | cut -f1)
echo "  Pacman cache: $cache_size"

# =============================================================================
section "Security"
# =============================================================================

# Check for users with empty passwords
empty_pass=$(awk -F: '($2 == "") {print $1}' /etc/shadow 2>/dev/null | grep -v "^$" | wc -l)
if [[ $empty_pass -gt 0 ]]; then
    fail "$empty_pass user(s) with empty password"
else
    ok "No empty passwords"
fi

# Check SSH root login
if grep -q "^PermitRootLogin yes" /etc/ssh/sshd_config 2>/dev/null; then
    warn "SSH root login enabled"
else
    ok "SSH root login disabled"
fi

# Check firewall
if command -v ufw >/dev/null 2>&1; then
    ufw_status=$(sudo ufw status 2>/dev/null | head -1)
    if echo "$ufw_status" | grep -q "active"; then
        ok "Firewall (UFW) is active"
    else
        warn "Firewall (UFW) is not active"
    fi
else
    echo "  UFW not installed"
fi

# =============================================================================
section "Network"
# =============================================================================

# Check connectivity
if ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
    ok "Internet connectivity"
else
    fail "No internet connectivity"
fi

# Check DNS
if ping -c 1 -W 2 google.com >/dev/null 2>&1; then
    ok "DNS resolution"
else
    fail "DNS resolution failed"
fi

# =============================================================================
section "Updates"
# =============================================================================

# Check if system is up to date
if command -v checkupdates >/dev/null 2>&1; then
    pending=$(checkupdates 2>/dev/null | wc -l)
    if [[ $pending -gt 0 ]]; then
        warn "$pending package(s) pending update"
    else
        ok "System is up to date"
    fi
else
    echo "  checkupdates not available (install pacman-contrib)"
fi

# =============================================================================
section "SMART Disk Health"
# =============================================================================

for disk in /dev/sd[a-z]; do
    if [[ -b "$disk" ]]; then
        if command -v smartctl >/dev/null 2>&1; then
            health=$(sudo smartctl -H "$disk" 2>/dev/null | grep "SMART overall-health" | awk -F': ' '{print $2}')
            if [[ "$health" == "PASSED" ]]; then
                ok "$disk: $health"
            elif [[ -n "$health" ]]; then
                fail "$disk: $health"
            fi
        fi
    fi
done

# =============================================================================
echo -e "\n${BLUE}Audit complete.${NC}"
echo "Run with sudo for full security checks."
