#!/usr/bin/env bash
# =============================================================================
# Replace Pi Code logo with Kinder OS logo throughout the system
# =============================================================================
# This script replaces all instances of the Pi Code logo with the Kinder OS
# logo (<K>) in the system. Run after installing pi-coding-agent-bin.
#
# Usage:
#   sudo ./scripts/replace-pi-logo.sh
# =============================================================================

set -euo pipefail

KINDER_LOGO="/usr/share/pixmaps/kinder-logo.svg"
PI_LOGO_PATHS=(
    "/usr/lib/node_modules/@earendil-works/pi-coding-agent/dist/modes/interactive/components/pi-logo.js"
    "$HOME/.pi/agent/install/releases/"
)

step() { printf '\n==> %s\n' "$1"; }
info() { printf '  [ok] %s\n' "$1"; }
warn() { printf '  [warn] %s\n' "$1" >&2; }

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    echo "This script must be run as root (sudo)."
fi

# Check if Kinder OS logo exists
if [[ ! -f "$KINDER_LOGO" ]]; then
    echo "Error: Kinder OS logo not found at $KINDER_LOGO"
    echo "Please install the logo first."
    exit 1
fi

step "Replacing Pi Code logo with Kinder OS logo"

# 1. Replace pi-logo.js with a custom version that shows <K> instead
for pi_path in "${PI_LOGO_PATHS[@]}"; do
    if [[ -d "$pi_path" ]]; then
        # Find all pi-logo.js files in the directory
        find "$pi_path" -name "pi-logo.js" -type f 2>/dev/null | while read -r logo_file; do
            info "Backing up $logo_file"
            cp "$logo_file" "${logo_file}.bak"
            
            info "Replacing Pi logo with Kinder OS logo in $logo_file"
            cat > "$logo_file" <<'EOF'
import { backgroundAnsi, foregroundAnsi, isAppleTerminalSession } from "@earendil-works/pi-tui";
import { theme } from "../theme/theme.js";
const RESET = "\x1b[0m";
const WHITE = "\x1b[37m";
const BOLD = "\x1b[1m";
/**
 * Kinder OS logo: <K> symbol
 * Replaces the original Pi Code logo
 */
export function piLogoLines() {
    const mode = theme.getColorMode();
    const fg = (color) => foregroundAnsi(color, mode);
    // Display <K> in white bold
    const top = `${BOLD}${WHITE}<K>${RESET}`;
    const bottom = "";
    return [top, bottom];
}
export function supportsPiLogo() {
    return !isAppleTerminalSession();
}
export function piWordmark() {
    return `${BOLD}${WHITE}<K>${RESET}`;
}
EOF
        done
    elif [[ -f "$pi_path" ]]; then
        info "Backing up $pi_path"
        cp "$pi_path" "${pi_path}.bak"
        
        info "Replacing Pi logo with Kinder OS logo in $pi_path"
        cat > "$pi_path" <<'EOF'
import { backgroundAnsi, foregroundAnsi, isAppleTerminalSession } from "@earendil-works/pi-tui";
import { theme } from "../theme/theme.js";
const RESET = "\x1b[0m";
const WHITE = "\x1b[37m";
const BOLD = "\x1b[1m";
/**
 * Kinder OS logo: <K> symbol
 * Replaces the original Pi Code logo
 */
export function piLogoLines() {
    const mode = theme.getColorMode();
    const fg = (color) => foregroundAnsi(color, mode);
    const top = `${BOLD}${WHITE}<K>${RESET}`;
    const bottom = "";
    return [top, bottom];
}
export function supportsPiLogo() {
    return !isAppleTerminalSession();
}
export function piWordmark() {
    return `${BOLD}${WHITE}<K>${RESET}`;
}
EOF
    fi
done

step "Logo replacement complete"
info "All Pi Code logos have been replaced with Kinder OS logo (<K>)"
info "Original files backed up with .bak extension"
