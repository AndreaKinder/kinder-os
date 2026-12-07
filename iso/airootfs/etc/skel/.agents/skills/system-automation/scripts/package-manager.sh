#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Package Manager Wrapper
# Wrapper para pacman/yay con logging y operaciones comunes
# =============================================================================

set -euo pipefail

# Logging
LOG_FILE="${LOG_FILE:-/tmp/package-manager.log}"
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

usage() {
    cat <<EOF
Usage: $0 <command> [options]

Commands:
  install <package(s)>     Instalar paquete(s)
  remove <package(s)>      Remover paquete(s)
  update                   Actualizar sistema completo
  search <term>            Buscar paquete
  info <package>           Información de paquete
  orphans                  Listar paquetes huérfanos
  clean-orphans            Remover paquetes huérfanos
  cache-clean              Limpiar cache de pacman
  aur-install <package>    Instalar desde AUR
  aur-update               Actualizar paquetes AUR
  list-aur                 Listar paquetes AUR instalados
  help                     Mostrar esta ayuda

Examples:
  $0 install firefox neovim
  $0 remove vim
  $0 update
  $0 search editor
  $0 info neovim
  $0 aur-install visual-studio-code-bin
EOF
}

# Verificar dependencias
check_deps() {
    if ! command -v pacman >/dev/null 2>&1; then
        echo -e "${RED}Error: pacman no encontrado${NC}"
        exit 1
    fi
}

# =============================================================================
# Comandos
# =============================================================================

cmd_install() {
    if [[ $# -eq 0 ]]; then
        echo -e "${RED}Error: especificar paquete(s)${NC}"
        exit 1
    fi
    log "Instalando: $*"
    if pacman -Si "$1" >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm "$@"
    else
        log "Paquete '$1' no está en repos oficiales, intentando AUR..."
        if command -v yay >/dev/null 2>&1; then
            yay -S --needed --noconfirm "$@"
        elif command -v paru >/dev/null 2>&1; then
            paru -S --needed --noconfirm "$@"
        else
            echo -e "${RED}Error: yay/paru no instalado${NC}"
            exit 1
        fi
    fi
    log "Instalación completada"
}

cmd_remove() {
    if [[ $# -eq 0 ]]; then
        echo -e "${RED}Error: especificar paquete(s)${NC}"
        exit 1
    fi
    log "Removiendo: $*"
    sudo pacman -Rns --noconfirm "$@"
    log "Remoción completada"
}

cmd_update() {
    log "Actualizando sistema..."
    echo -e "${GREEN}Actualizando repositorios oficiales...${NC}"
    sudo pacman -Syu --noconfirm

    if command -v yay >/dev/null 2>&1; then
        echo -e "${GREEN}Actualizando paquetes AUR...${NC}"
        yay -Syu --noconfirm
    elif command -v paru >/dev/null 2>&1; then
        echo -e "${GREEN}Actualizando paquetes AUR...${NC}"
        paru -Syu --noconfirm
    fi

    log "Actualización completada"
    echo -e "${GREEN}Sistema actualizado${NC}"
}

cmd_search() {
    if [[ $# -eq 0 ]]; then
        echo -e "${RED}Error: especificar término de búsqueda${NC}"
        exit 1
    fi
    pacman -Ss "$@" | head -50
}

cmd_info() {
    if [[ $# -eq 0 ]]; then
        echo -e "${RED}Error: especificar paquete${NC}"
        exit 1
    fi
    pacman -Si "$1" 2>/dev/null || pacman -Qi "$1" 2>/dev/null || echo -e "${RED}Paquete no encontrado${NC}"
}

cmd_orphans() {
    local orphans
    orphans=$(pacman -Qdtq 2>/dev/null)
    if [[ -n "$orphans" ]]; then
        echo "Paquetes huérfanos:"
        echo "$orphans"
    else
        echo -e "${GREEN}No hay paquetes huérfanos${NC}"
    fi
}

cmd_clean_orphans() {
    local orphans
    orphans=$(pacman -Qdtq 2>/dev/null)
    if [[ -n "$orphans" ]]; then
        log "Removiendo huérfanos: $orphans"
        echo "$orphans" | sudo pacman -Rns --noconfirm -
        log "Huérfanos removidos"
    else
        echo -e "${GREEN}No hay paquetes huérfanos${NC}"
    fi
}

cmd_cache_clean() {
    log "Limpiando cache de pacman..."
    sudo pacman -Sc --noconfirm
    log "Cache limpiado"
}

cmd_aur_install() {
    if [[ $# -eq 0 ]]; then
        echo -e "${RED}Error: especificar paquete${NC}"
        exit 1
    fi
    log "Instalando desde AUR: $*"
    if command -v yay >/dev/null 2>&1; then
        yay -S --needed --noconfirm "$@"
    elif command -v paru >/dev/null 2>&1; then
        paru -S --needed --noconfirm "$@"
    else
        echo -e "${RED}Error: yay/paru no instalado${NC}"
        exit 1
    fi
    log "Instalación AUR completada"
}

cmd_aur_update() {
    log "Actualizando paquetes AUR..."
    if command -v yay >/dev/null 2>&1; then
        yay -Syu --noconfirm
    elif command -v paru >/dev/null 2>&1; then
        paru -Syu --noconfirm
    else
        echo -e "${RED}Error: yay/paru no instalado${NC}"
        exit 1
    fi
    log "Actualización AUR completada"
}

cmd_list_aur() {
    echo "Paquetes AUR instalados:"
    pacman -Qm
}

# =============================================================================
# Main
# =============================================================================

check_deps

if [[ $# -eq 0 ]]; then
    usage
    exit 1
fi

command="$1"
shift

case "$command" in
    install)       cmd_install "$@" ;;
    remove)        cmd_remove "$@" ;;
    update)        cmd_update ;;
    search)        cmd_search "$@" ;;
    info)          cmd_info "$@" ;;
    orphans)       cmd_orphans ;;
    clean-orphans) cmd_clean_orphans ;;
    cache-clean)   cmd_cache_clean ;;
    aur-install)   cmd_aur_install "$@" ;;
    aur-update)    cmd_aur_update ;;
    list-aur)      cmd_list_aur ;;
    help|-h|--help) usage ;;
    *)
        echo -e "${RED}Comando desconocido: $command${NC}"
        usage
        exit 1
        ;;
esac
