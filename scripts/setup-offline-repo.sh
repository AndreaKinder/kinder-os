#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Offline Repository Setup
# Descarga TODOS los paquetes que el instalador puede necesitar y genera un
# repositorio local dentro del perfil de la ISO.
#
# Antes este script solo descargaba packages/pacman-core.txt, de modo que
# pacstrap fallaba (base, kernel, compositor, terminal, cryptsetup...) DESPUÉS
# de haber borrado y cifrado el disco. Ahora se descarga la unión completa.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ISO_DIR="${REPO_ROOT}/iso"
REPO_DIR="${ISO_DIR}/airootfs/opt/repo"
PKG_SRC_DIR="${REPO_ROOT}/packages"
PKG_ISO_DIR="${ISO_DIR}/airootfs/opt/packages"

# Paquetes que el instalador añade por su cuenta y que NO están en las listas
# (ver load_packages() en iso/airootfs/root/install.sh). Mantener sincronizado.
EXTRA_PKGS=(
    base
    linux
    linux-cachyos
    linux-firmware
    cryptsetup
    efibootmgr
    mkinitcpio
    dosfstools
    sudo
    intel-ucode
    amd-ucode
    grub
    btrfs-progs
    e2fsprogs
)

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() { printf "${GREEN}[INFO]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
error() { printf "${RED}[ERROR]${NC} %s\n" "$1" >&2; }

preflight() {
    if [[ $EUID -ne 0 ]]; then
        error "Ejecuta este script como root: sudo $0"
        exit 1
    fi
    for cmd in pacman repo-add; do
        command -v "$cmd" >/dev/null 2>&1 || { error "Falta la herramienta: $cmd"; exit 1; }
    done
    [[ -d "$PKG_SRC_DIR" ]] || { error "No existe $PKG_SRC_DIR"; exit 1; }
}

# Sincroniza packages/ -> iso/airootfs/opt/packages/ para que el instalador
# use exactamente las mismas listas con las que se generó el repositorio.
sync_package_lists() {
    info "Sincronizando listas de paquetes hacia la ISO..."
    mkdir -p "$PKG_ISO_DIR"
    local f base
    local -a sources=("$PKG_SRC_DIR"/pacman-*.txt)
    [[ -f "${PKG_SRC_DIR}/aur.txt" ]] && sources+=("${PKG_SRC_DIR}/aur.txt")

    for f in "${sources[@]}"; do
        [[ -e "$f" ]] || continue
        base="$(basename "$f")"
        cp -f "$f" "${PKG_ISO_DIR}/${base}"
        info "  ${base}"
    done

    for f in "$PKG_ISO_DIR"/*.txt; do
        [[ -e "$f" ]] || continue
        base="$(basename "$f")"
        if [[ ! -f "${PKG_SRC_DIR}/${base}" ]]; then
            rm -f "$f"
            warn "  eliminada lista obsoleta: ${base}"
        fi
    done
}

collect_packages() {
    local -a all=()
    local f line

    for f in "$PKG_SRC_DIR"/pacman-*.txt; do
        [[ -e "$f" ]] || continue
        while IFS= read -r line || [[ -n "$line" ]]; do
            line="${line%%#*}"
            line="$(printf '%s' "$line" | tr -d '[:space:]')"
            [[ -z "$line" ]] && continue
            all+=("$line")
        done < "$f"
    done

    all+=("${EXTRA_PKGS[@]}")

    # Si ya hay paquetes locales compilados (p. ej. AUR de build-aur-packages.sh),
    # añadimos sus dependencias runtime para que pacman -Sw también las descargue.
    if [[ -d "$REPO_DIR" ]] && command -v bsdtar >/dev/null 2>&1; then
        local pkgfile dep
        for pkgfile in "$REPO_DIR"/*.pkg.tar.*; do
            [[ -e "$pkgfile" ]] || continue
            case "$pkgfile" in
                *.db*|*.files*|*.sig|*.log) continue ;;
            esac
            while IFS= read -r dep; do
                dep="${dep%%[<>=:]*}"
                [[ -z "$dep" ]] && continue
                all+=("$dep")
            done < <(bsdtar -xOqf "$pkgfile" .PKGINFO 2>/dev/null | awk -F' = ' '/^depend = / {print $2}' || true)
        done
    fi

    # Deduplicado preservando orden
    local -a uniq=()
    local seen=" " p
    for p in "${all[@]}"; do
        [[ "$seen" == *" $p "* ]] && continue
        uniq+=("$p")
        seen+="$p "
    done

    PACKAGES=("${uniq[@]}")
}

download_packages() {
    mkdir -p "$REPO_DIR"

    local -a available=() unavailable=()
    local p

    info "Comprobando disponibilidad de ${#PACKAGES[@]} paquetes..."
    for p in "${PACKAGES[@]}"; do
        if pacman -Si "$p" >/dev/null 2>&1; then
            available+=("$p")
        else
            unavailable+=("$p")
        fi
    done

    if [[ ${#unavailable[@]} -gt 0 ]]; then
        warn "Paquetes NO disponibles en los repos configurados (se omiten):"
        printf '    %s\n' "${unavailable[@]}" >&2
        warn "Si proceden de CachyOS/AUR, activa esos repos o empaquétalos aparte."
    fi

    [[ ${#available[@]} -gt 0 ]] || { error "Ningún paquete descargable"; exit 1; }

    local tmp_db dl_dir
    tmp_db="$(mktemp -d /var/tmp/kinder-repo-db.XXXXXX)"
    dl_dir="$(mktemp -d /var/tmp/kinder-repo-dl.XXXXXX)"
    trap 'rm -rf -- "'"$tmp_db"'" "'"$dl_dir"'"' EXIT

    # Base de datos local vacía para resolver TODAS las dependencias transitivas
    # (sin esto pacman omite dependencias ya instaladas en el host).
    mkdir -p "${tmp_db}/local"
    ln -s /var/lib/pacman/sync "${tmp_db}/sync"

    # DownloadUser=alpm necesita permisos de escritura en --cachedir y el repo
    # vive bajo /home (0700). Descargamos en /var/tmp y movemos al repo.
    chmod 0777 "$dl_dir"

    info "Descargando ${#available[@]} paquetes (+ dependencias completas)..."
    if ! pacman -Sw --noconfirm --dbpath "$tmp_db" --cachedir "$dl_dir" "${available[@]}"; then
        warn "La descarga en bloque falló; reintentando paquete a paquete..."
        for p in "${available[@]}"; do
            pacman -Sw --noconfirm --dbpath "$tmp_db" --cachedir "$dl_dir" "$p" 2>/dev/null ||
                warn "  no se pudo descargar: $p"
        done
    fi

    local pkg
    for pkg in "$dl_dir"/*.pkg.tar.*; do
        [[ -e "$pkg" ]] || continue
        case "$pkg" in
            *.part|*.sig|*.log) continue ;;
        esac
        cp -f "$pkg" "${REPO_DIR}/"
    done
    if [[ -n "${SUDO_UID:-}" && -n "${SUDO_GID:-}" ]]; then
        chown -R "${SUDO_UID}:${SUDO_GID}" "$REPO_DIR"
    fi
}

build_repo() {
    local -a pkgs=()
    local f
    for f in "$REPO_DIR"/*.pkg.tar.*; do
        [[ -e "$f" ]] || continue
        case "$f" in
            *.db*|*.files*|*.sig|*.log) continue ;;
        esac
        pkgs+=("$f")
    done

    if [[ ${#pkgs[@]} -eq 0 ]]; then
        error "No hay paquetes en ${REPO_DIR}; no se puede generar el repositorio"
        exit 1
    fi

    info "Generando base de datos del repositorio (${#pkgs[@]} paquetes)..."
    rm -f "${REPO_DIR}"/offline.db* "${REPO_DIR}"/offline.files*
    # repo-add exige extensión .db.tar.* y crea el enlace offline.db -> offline.db.tar.zst
    repo-add -q "${REPO_DIR}/offline.db.tar.zst" "${pkgs[@]}"

    if [[ -n "${SUDO_UID:-}" && -n "${SUDO_GID:-}" ]]; then
        chown -R "${SUDO_UID}:${SUDO_GID}" "$REPO_DIR"
    fi

    if [[ ! -e "${REPO_DIR}/offline.db" ]]; then
        error "repo-add no generó ${REPO_DIR}/offline.db"
        exit 1
    fi

    info "Repositorio offline creado en: ${REPO_DIR}"
    info "Recuerda que en la ISO vivirá en /opt/repo (Server = file:///opt/repo)"
}

main() {
    info "Kinder OS - Offline Repository Setup"
    info "Repo destino: ${REPO_DIR}"
    echo

    preflight
    sync_package_lists
    collect_packages
    download_packages
    build_repo

    echo
    info "Listo. Ahora puedes construir la ISO: sudo ./scripts/build-iso.sh"
}

main "$@"
