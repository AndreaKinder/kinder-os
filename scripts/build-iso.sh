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
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ISO_DIR="${REPO_ROOT}/iso"
OUTPUT_DIR="${REPO_ROOT}/out"
WORK_DIR="${WORK_DIR:-/var/tmp/kinder-os-build}"

# Fuente única de las listas de paquetes: packages/ (la copia dentro del perfil
# de la ISO es un artefacto de build, no se versiona).
PKG_SRC_DIR="${REPO_ROOT}/packages"
PKG_ISO_DIR="${ISO_DIR}/airootfs/opt/packages"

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

  # Las listas de paquetes deben existir en la fuente única
  if [[ ! -f "${PKG_SRC_DIR}/pacman-core.txt" ]]; then
    error "No se encontró ${PKG_SRC_DIR}/pacman-core.txt"
    exit 1
  fi

  sync_package_lists
  sync_iso_scripts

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

# ── Sincronizar listas de paquetes ────────────────────────────────────────────
# packages/ es la fuente única; iso/airootfs/opt/packages/ se regenera aquí.
# Así el instalador usa exactamente las mismas listas con las que se generó el
# repositorio offline (antes eran dos copias versionadas que podían divergir).
sync_package_lists() {
  info "Syncing package lists from packages/ ..."

  if [[ ! -d "$PKG_ISO_DIR" ]]; then
    mkdir -p "$PKG_ISO_DIR"
  fi

  local f base changed=0
  local -a sources=("${PKG_SRC_DIR}"/pacman-*.txt)
  [[ -f "${PKG_SRC_DIR}/aur.txt" ]] && sources+=("${PKG_SRC_DIR}/aur.txt")

  for f in "${sources[@]}"; do
    [[ -e "$f" ]] || continue
    base="$(basename "$f")"
    if ! cmp -s "$f" "${PKG_ISO_DIR}/${base}" 2>/dev/null; then
      cp -f "$f" "${PKG_ISO_DIR}/${base}"
      info "  updated ${base}"
      changed=1
    fi
  done

  # Eliminar de la ISO listas que ya no existen en la fuente
  for f in "${PKG_ISO_DIR}"/*.txt; do
    [[ -e "$f" ]] || continue
    base="$(basename "$f")"
    if [[ ! -f "${PKG_SRC_DIR}/${base}" ]]; then
      rm -f "$f"
      warn "  removed stale ${base}"
      changed=1
    fi
  done

  [[ "$changed" -eq 0 ]] && info "  package lists already in sync"
}

# ── Sincronizar scripts compartidos hacia la ISO ─────────────────────────────
sync_iso_scripts() {
  local src="${SCRIPT_DIR}/replace-pi-logo.sh"
  local dst="${ISO_DIR}/airootfs/usr/local/bin/replace-pi-logo.sh"
  if [[ -f "$src" ]] && ! cmp -s "$src" "$dst" 2>/dev/null; then
    install -Dm755 "$src" "$dst"
    info "Synced replace-pi-logo.sh into ISO airootfs"
  fi
}

# ── Build ISO ─────────────────────────────────────────────────────────────────
build_iso() {
  info "Building Kinder OS ISO..."
  info "Profile: ${ISO_DIR}"
  info "Output: ${OUTPUT_DIR}"
  info "Work: ${WORK_DIR}"
  echo ""

  # Build with mkarchiso
  # Con `set -e`, si mkarchiso falla el script ya termina aquí; el antiguo
  # `if [[ $? -eq 0 ]]` era código muerto (la rama else era inalcanzable).
  mkarchiso -v -w "$WORK_DIR" -o "$OUTPUT_DIR" "$ISO_DIR"

  info "ISO built successfully!"
  echo ""
  ls -lh "${OUTPUT_DIR}"/*.iso 2>/dev/null || true
}

# ── Generate Checksum ─────────────────────────────────────────────────────────
generate_checksum() {
  local iso_file
  iso_file=$(ls -t "${OUTPUT_DIR}"/*.iso 2>/dev/null | head -1)

  if [[ -n "$iso_file" ]]; then
    info "Generating SHA256 checksum..."
    sha256sum "$iso_file" >"${iso_file}.sha256"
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

                     @@@@@@@@@+
                  @@@@@@@@@@@@@@@
                @@@@@@@@@@@@@@@@@@@
               @@@@@@@@@@@@@@@@@@@@@#
             *@@@@@@@@@@@@@@@@@@@@@@@@
            %@@@@@@@@@@@@@@@@@@@@@@@@@@
            @@@@@@@@@.  @@@@   @@@@@@@@
           @@@@@@@@@@.  @@@   @@@@@@@@@@
           @@@@@   @@   @-  @@@@   @@@@@@
          @@@@  @@@@@.     @@@@@@@@   @@@
          @@@@   @@@@.   @  #@@@@@   @@@@
          @@@@@@@  @@   @@@   @@  @@@@@@@
          -@@@@@@@@@@   @@@@   @@@@@@@@@@
           @@@@@@@@@@@@@@@@@@@@@@@@@@@@@
            @@@@@@@@@@@@@@@@@@@@@@@@@@@*
             @@@@@@@@@@@@@@@@@@@@@@@@@
              .@@@@@@@@@@@@@@@@@@@@@@
                 @@@@@@@@@@@@@@@@@
                     *@@@@@@@@
  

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
