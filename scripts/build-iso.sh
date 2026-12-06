#!/usr/bin/env bash
# =============================================================================
# Kinder OS - ISO Build Script
# Builds the bootable ISO from the archiso profile
# =============================================================================

set -euo pipefail

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

# ── Configuration ─────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISO_DIR="${SCRIPT_DIR}/../iso"
OUTPUT_DIR="${SCRIPT_DIR}/../out"
WORK_DIR="/tmp/kinder-os-build"

# ── Preflight ─────────────────────────────────────────────────────────────────
preflight() {
    info "Checking prerequisites..."
    
    # Must be root
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root (sudo ./scripts/build-iso.sh)"
        exit 1
    fi
    
    # Check archiso
    if ! command -v mkarchiso &>/dev/null; then
        error "mkarchiso not found. Install with: sudo pacman -S archiso"
        exit 1
    fi
    
    # Check ISO directory
    if [[ ! -f "${ISO_DIR}/profiledef.sh" ]]; then
        error "ISO profile not found at ${ISO_DIR}/profiledef.sh"
        exit 1
    fi
    
    # Check offline repo
    if [[ ! -d "${ISO_DIR}/airootfs/opt/repo" ]] || [[ -z "$(ls -A ${ISO_DIR}/airootfs/opt/repo/ 2>/dev/null)" ]]; then
        warn "Offline repository is empty. Run ./scripts/setup-offline-repo.sh first"
        warn "ISO will require internet connection during installation"
    fi
    
    # Clean work directory
    if [[ -d "$WORK_DIR" ]]; then
        info "Cleaning previous work directory..."
        rm -rf "$WORK_DIR"
    fi
    
    # Create output directory
    mkdir -p "$OUTPUT_DIR"
}

# ── Build ISO ─────────────────────────────────────────────────────────────────
build_iso() {
    info "Building Kinder OS ISO..."
    info "Profile: ${ISO_DIR}"
    info "Output: ${OUTPUT_DIR}"
    info "Work: ${WORK_DIR}"
    echo ""
    
    # Build with mkarchiso
    mkarchiso -v -w "$WORK_DIR" -o "$OUTPUT_DIR" "$ISO_DIR"
    
    if [[ $? -eq 0 ]]; then
        info "ISO built successfully!"
        echo ""
        ls -lh "${OUTPUT_DIR}"/*.iso 2>/dev/null || true
    else
        error "ISO build failed"
        exit 1
    fi
}

# ── Generate Checksum ─────────────────────────────────────────────────────────
generate_checksum() {
    local iso_file
    iso_file=$(ls -t "${OUTPUT_DIR}"/*.iso 2>/dev/null | head -1)
    
    if [[ -n "$iso_file" ]]; then
        info "Generating SHA256 checksum..."
        sha256sum "$iso_file" > "${iso_file}.sha256"
        info "Checksum saved to: ${iso_file}.sha256"
        cat "${iso_file}.sha256"
    else
        warn "No ISO file found to checksum"
    fi
}

# ── Main ──────────────────────────────────────────────────────────────────────
main() {
    echo -e "${BLUE}"
    cat <<'EOF'

  <K>

  <K>

  <K>

  Kinder OS ISO Builder
  Version 1.0.0

EOF
    echo -e "${NC}"
    
    preflight
    build_iso
    generate_checksum
    
    info ""
    info "Build complete!"
    info "ISO location: ${OUTPUT_DIR}"
    info ""
    info "To flash to USB:"
    info "  sudo dd if=${OUTPUT_DIR}/kinder-os-*.iso of=/dev/sdX bs=4M status=progress oflag=sync"
    info ""
    info "Or use Ventoy / BalenaEtcher for easier flashing"
}

main "$@"
