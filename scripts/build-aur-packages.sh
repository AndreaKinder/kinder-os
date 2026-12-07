#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Build AUR packages into the offline repository
# =============================================================================
# Construye los paquetes de packages/aur.txt y los deja en
# iso/airootfs/opt/repo para que la ISO los instale sin conexión.
#
# REPRODUCIBILIDAD: la primera vez que se construye un paquete, su PKGBUILD se
# clona desde AUR y se GUARDA en packages/aur/<pkg>/ (versionable en git). A
# partir de ahí el build usa esa copia local, no el AUR: dos builds separados
# meses dan la misma ISO. Usa --update para refrescar los PKGBUILDs a propósito.
#
# Estos paquetes son OPCIONALES para el instalador: si no están en el repo,
# install.sh avisa y continúa (ver OPTIONAL_PACKAGES).
#
# NO ejecutar como root: makepkg se niega a construir como root.
#
# Uso:
#   ./scripts/build-aur-packages.sh              # build desde copias pinneadas
#   ./scripts/build-aur-packages.sh --update     # refrescar PKGBUILDs desde AUR
#   ./scripts/build-aur-packages.sh --pkg wvkbd  # solo un paquete
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${REPO_ROOT:-$(cd "${SCRIPT_DIR}/.." && pwd)}" && pwd)"
AUR_LIST="${REPO_ROOT}/packages/aur.txt"
AUR_PINNED_DIR="${REPO_ROOT}/packages/aur"
LOCK_FILE="${REPO_ROOT}/packages/aur.lock"
REPO_DIR="${REPO_ROOT}/iso/airootfs/opt/repo"
WORK_DIR="${WORK_DIR:-/tmp/kinder-aur-build}"
AUR_GIT_BASE="https://aur.archlinux.org"

UPDATE=0
ONLY_PKG=""

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info() { printf "${GREEN}[INFO]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
error() { printf "${RED}[ERROR]${NC} %s\n" "$1" >&2; }

usage() { sed -n '2,25p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --update) UPDATE=1 ;;
            --pkg) ONLY_PKG="${2:-}"; shift ;;
            --pkg=*) ONLY_PKG="${1#*=}" ;;
            -h|--help) usage; exit 0 ;;
            *) error "Argumento desconocido: $1"; usage; exit 1 ;;
        esac
        shift
    done
}

preflight() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        error "No ejecutes este script como root: makepkg se niega a construir como root."
        error "Lánzalo con tu usuario normal (usará sudo solo si hace falta)."
        exit 1
    fi
    local cmd
    for cmd in git makepkg; do
        command -v "$cmd" >/dev/null 2>&1 || { error "Falta la herramienta: $cmd"; exit 1; }
    done
    [[ -f "$AUR_LIST" ]] || { error "No existe $AUR_LIST"; exit 1; }

    if command -v extra-x86_64-build >/dev/null 2>&1; then
        BUILDER="extra-x86_64-build"
        info "Constructor: extra-x86_64-build (chroot limpio, build reproducible)"
    else
        BUILDER="makepkg"
        warn "devtools no está instalado: se usará makepkg contra tu sistema."
        warn "Para builds reproducibles instala devtools: sudo pacman -S devtools"
    fi
}

load_aur_packages() {
    AUR_PKGS=()
    local line
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        line="$(printf '%s' "$line" | tr -d '[:space:]')"
        [[ -z "$line" ]] && continue
        if [[ -n "$ONLY_PKG" && "$line" != "$ONLY_PKG" ]]; then
            continue
        fi
        AUR_PKGS+=("$line")
    done < "$AUR_LIST"

    if [[ ${#AUR_PKGS[@]} -eq 0 ]]; then
        error "Ningún paquete que construir (revisa $AUR_LIST o --pkg)"
        exit 1
    fi
}

# Obtiene el PKGBUILD: usa la copia pinneada salvo --update (o si no existe).
fetch_pkgbuild() {
    local pkg="$1"
    local dest="${AUR_PINNED_DIR}/${pkg}"

    if [[ "$UPDATE" -eq 1 ]] || [[ ! -f "${dest}/PKGBUILD" ]]; then
        info "  clonando PKGBUILD desde AUR: ${pkg}"
        rm -rf "${dest}.tmp"
        if ! git clone --depth=1 "${AUR_GIT_BASE}/${pkg}.git" "${dest}.tmp" 2>/dev/null; then
            rm -rf "${dest}.tmp"
            warn "  no se pudo clonar ${pkg} desde AUR"
            return 1
        fi
        rm -rf "${dest}.tmp/.git"
        mkdir -p "$AUR_PINNED_DIR"
        rm -rf "$dest"
        mv "${dest}.tmp" "$dest"
        info "  PKGBUILD pinneado en packages/aur/${pkg}/ (revísalo y commitealo)"
    else
        info "  usando PKGBUILD pinneado: packages/aur/${pkg}/"
    fi
    return 0
}

build_one() {
    local pkg="$1"
    local src="${AUR_PINNED_DIR}/${pkg}"
    local build="${WORK_DIR}/${pkg}"

    rm -rf "$build"
    mkdir -p "$build"
    cp -a "${src}/." "$build/"

    info "  construyendo ${pkg} con ${BUILDER}..."
    local log_file="${build}/build.log"
    local -a built=()
    if [[ "$BUILDER" == "extra-x86_64-build" ]]; then
        # extra-x86_64-build pasa --syncdeps --noconfirm por defecto a makepkg
        if ! ( cd "$build" && extra-x86_64-build ) >"$log_file" 2>&1; then
            warn "  extra-x86_64-build falló para ${pkg} (últimas líneas):"
            tail -n 20 "$log_file" >&2 || true
            return 1
        fi
    else
        if ! ( cd "$build" && makepkg --noconfirm --syncdeps --force ) >"$log_file" 2>&1; then
            warn "  makepkg falló para ${pkg} (últimas líneas):"
            tail -n 20 "$log_file" >&2 || true
            return 1
        fi
    fi

    local f
    for f in "$build"/*.pkg.tar.*; do
        [[ -e "$f" ]] || continue
        case "$f" in
            *.sig|*.log) continue ;;
        esac
        built+=("$f")
    done

    if [[ ${#built[@]} -eq 0 ]]; then
        warn "  ${pkg} no generó ningún paquete"
        return 1
    fi

    mkdir -p "$REPO_DIR"
    local b name ver
    for b in "${built[@]}"; do
        cp -f "$b" "${REPO_DIR}/"
        name="$(basename "$b")"
        # nombre-pkgver-pkgrel-arch.pkg.tar.zst
        ver="$(printf '%s' "$name" | sed -E 's/^(.*)-([^-]+-[^-]+)-[^-]+\.pkg\.tar\..*/\2/')"
        info "  -> ${name}"
        LOCK_LINES+=("${pkg} ${ver} $(date -u +%Y-%m-%dT%H:%M:%SZ)")
    done
    BUILT_COUNT=$((BUILT_COUNT + ${#built[@]}))
    return 0
}

refresh_db() {
    # Si el repo ya tenía base de datos, regenerarla para incluir los AUR.
    if compgen -G "${REPO_DIR}/offline.db*" >/dev/null; then
        command -v repo-add >/dev/null 2>&1 || { warn "repo-add no disponible; no se actualiza la db"; return 0; }
        info "Actualizando la base de datos del repositorio offline..."
        local -a pkgs=()
        local f
        for f in "$REPO_DIR"/*.pkg.tar.*; do
            [[ -e "$f" ]] || continue
            case "$f" in
                *.db*|*.files*|*.sig|*.log) continue ;;
            esac
            pkgs+=("$f")
        done
        rm -f "${REPO_DIR}"/offline.db* "${REPO_DIR}"/offline.files*
        repo-add -q "${REPO_DIR}/offline.db.tar.zst" "${pkgs[@]}"
        info "  offline.db regenerado con ${#pkgs[@]} paquetes"
    else
        info "Aún no hay offline.db; ejecuta ./scripts/setup-offline-repo.sh para generarlo"
    fi
}

main() {
    parse_args "$@"
    info "Kinder OS - Build AUR packages"
    echo

    preflight
    load_aur_packages

    LOCK_LINES=()
    BUILT_COUNT=0
    local -a failed=()
    local pkg

    for pkg in "${AUR_PKGS[@]}"; do
        info "[${pkg}]"
        if ! fetch_pkgbuild "$pkg"; then
            failed+=("$pkg")
            continue
        fi
        if ! build_one "$pkg"; then
            failed+=("$pkg")
        fi
    done

    if [[ ${#LOCK_LINES[@]} -gt 0 ]]; then
        {
            echo "# Generado por scripts/build-aur-packages.sh"
            echo "# paquete version fecha(UTC)"
            printf '%s\n' "${LOCK_LINES[@]}"
        } > "$LOCK_FILE"
        info "Versiones registradas en packages/aur.lock"
    fi

    if [[ "$BUILT_COUNT" -gt 0 ]]; then
        refresh_db
    fi

    echo
    info "Paquetes construidos: ${BUILT_COUNT} -> ${REPO_DIR}"
    if [[ ${#failed[@]} -gt 0 ]]; then
        warn "Fallaron: ${failed[*]}"
        warn "Son opcionales para el instalador; la ISO se puede construir igual."
        exit 0
    fi
}

main "$@"
