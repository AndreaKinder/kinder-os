#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Installer TUI
# Estética: Nothing OS (monocromático, tipografía dot-matrix)
# Herramienta: gum (menús interactivos en terminal)
# =============================================================================

set -euo pipefail

# ── Colores y estilo Nothing OS ───────────────────────────────────────────────
NOS_RED="#D71921"
NOS_WHITE="#ffffff"
NOS_GRAY="#cccccc"
NOS_BLACK="#000000"

GUM_STYLE=(
    --height 20 --width 60
    --header-align center
    --border normal --border-foreground "${NOS_GRAY}"
    --foreground "${NOS_WHITE}" --background "${NOS_BLACK}"
)

PACKAGES_DIR="/opt/packages"
OFFLINE_CONF="/etc/pacman-offline.conf"
OFFLINE_REPO="/opt/repo"

# Estado para la limpieza en caso de error
INSTALL_STARTED=0
INSTALL_FINISHED=0
LUKS_OPENED=0
MOUNTED=0
CHECK_DBPATH=""

# ── Logo ASCII ────────────────────────────────────────────────────────────────
show_logo() {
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

EOF
}

# ── Helpers de salida ─────────────────────────────────────────────────────────
# Si gum no está disponible (p. ej. fallo del medio live) seguimos pudiendo
# informar por consola en lugar de morir dentro del propio manejador de errores.
step() {
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        gum style --bold --foreground "${NOS_RED}" "==> $1"
    else
        printf '\033[1;38;2;215;25;33m==> %s\033[0m\n' "$1"
    fi
}

info() {
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        gum style --foreground "${NOS_GRAY}" "  $1"
    else
        printf '  %s\n' "$1"
    fi
}

error() {
    local msg="  [error] $1"
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        gum style --bold --foreground "${NOS_RED}" "$msg" >&2 || printf '%s\n' "$msg" >&2
    else
        printf '\033[1;38;2;215;25;33m%s\033[0m\n' "$msg" >&2
    fi
}

die() {
    error "$1"
    exit 1
}

# Wrapper de gum choose: si el usuario cancela (Esc/Ctrl-C) gum devuelve un
# código distinto de cero; con `set -e` eso mataba el script sin mensaje.
choose() {
    local out=""
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        out=$(gum choose "${GUM_STYLE[@]}" "$@" 2>/dev/null) || out=""
    else
        # Fallback sin gum: menú numerado por stdin
        local -a opts=()
        while IFS= read -r line; do opts+=("$line"); done
        local i
        for i in "${!opts[@]}"; do printf '  %d) %s\n' "$((i + 1))" "${opts[$i]}"; done >&2
        printf '  Selección [1-%d]: ' "${#opts[@]}" >&2
        read -r i || i=""
        [[ "$i" =~ ^[0-9]+$ ]] && (( i >= 1 && i <= ${#opts[@]} )) && out="${opts[$((i - 1))]}"
    fi
    printf '%s' "$out"
}

input_text() {
    local out=""
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        out=$(gum input "${GUM_STYLE[@]}" "$@" 2>/dev/null) || out=""
    else
        read -r out || out=""
    fi
    printf '%s' "$out"
}

input_pass() {
    local out=""
    if [[ "${HAS_GUM:-0}" -eq 1 ]]; then
        out=$(gum input --password "${GUM_STYLE[@]}" "$@" 2>/dev/null) || out=""
    else
        read -rs out || out=""; printf '\n' >&2
    fi
    printf '%s' "$out"
}

# ── Limpieza ──────────────────────────────────────────────────────────────────
cleanup() {
    local rc=$?
    trap - ERR EXIT INT TERM

    [[ -n "${CHECK_DBPATH:-}" ]] && rm -rf "$CHECK_DBPATH"

    if [[ "$INSTALL_FINISHED" -eq 1 ]]; then
        return 0
    fi

    if [[ "$INSTALL_STARTED" -eq 1 || "$MOUNTED" -eq 1 || "$LUKS_OPENED" -eq 1 ]]; then
        printf '\n' >&2
        error "Instalación interrumpida (código ${rc}). Limpiando..."

        sync || true

        if [[ "$MOUNTED" -eq 1 ]]; then
            local attempt
            for attempt in 1 2 3; do
                umount -R /mnt 2>/dev/null && break
                sleep 2
            done
            if mountpoint -q /mnt 2>/dev/null; then
                error "No se pudo desmontar /mnt; revisa 'mount | grep /mnt' manualmente"
            fi
        fi

        if [[ "$LUKS_OPENED" -eq 1 ]] && [[ -e /dev/mapper/cryptroot ]]; then
            cryptsetup close cryptroot 2>/dev/null || true
        fi
    fi

    if [[ "$rc" -ne 0 ]]; then
        exit "$rc"
    fi
}

on_error() {
    error "Fallo en la línea $1 al ejecutar: $2"
}

# ── Utilidades de dispositivos ────────────────────────────────────────────────
# /dev/sda  -> /dev/sda1 ; /dev/nvme0n1 -> /dev/nvme0n1p1 ; /dev/mmcblk0 -> p1
part_path() {
    local disk="$1" num="$2" sep=""
    [[ "$disk" =~ [0-9]$ ]] && sep="p"
    printf '%s%s%s' "$disk" "$sep" "$num"
}

settle() {
    local disk="${1:-}"
    [[ -n "$disk" ]] && partprobe "$disk" 2>/dev/null || true
    udevadm settle --timeout=15 2>/dev/null || true
}

wait_for_dev() {
    local dev="$1" i
    for i in $(seq 1 30); do
        [[ -e "$dev" ]] && return 0
        udevadm settle --timeout=5 2>/dev/null || true
        sleep 0.5
    done
    return 1
}

require_dev() {
    wait_for_dev "$1" || die "El dispositivo $1 no aparece tras el particionado"
}

# ── Carga de paquetes ─────────────────────────────────────────────────────────
# Lee paquetes de un archivo (ignorando comentarios y líneas vacías) y los añade
# al array indicado por nombre.
append_pkg_file() {
    local file="$1"
    local -n target_arr="$2"
    local line
    [[ -f "$file" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        line="$(printf '%s' "$line" | tr -d '[:space:]')"
        [[ -z "$line" ]] && continue
        target_arr+=("$line")
    done < "$file"
}

dedup_array() {
    local -n arr="$1"
    local -a uniq=()
    local seen=" " item
    for item in "${arr[@]+"${arr[@]}"}"; do
        [[ "$seen" == *" $item "* ]] && continue
        uniq+=("$item")
        seen+="$item "
    done
    arr=("${uniq[@]+"${uniq[@]}"}")
}

load_packages() {
    PKG_CANDIDATES=()
    OPTIONAL_CANDIDATES=()

    append_pkg_file "${PACKAGES_DIR}/pacman-core.txt" PKG_CANDIDATES

    case "$COMPOSITOR" in
        niri) append_pkg_file "${PACKAGES_DIR}/pacman-niri.txt" PKG_CANDIDATES ;;
        sway) append_pkg_file "${PACKAGES_DIR}/pacman-sway.txt" PKG_CANDIDATES ;;
    esac

    case "$TERMINAL" in
        foot|ghostty|alacritty) append_pkg_file "${PACKAGES_DIR}/pacman-${TERMINAL}.txt" PKG_CANDIDATES ;;
    esac

    # Dependencias del propio proceso de instalación en el sistema destino.
    # Sin `cryptsetup` el hook sd-encrypt falla al construir el initramfs;
    # sin `efibootmgr` falla grub-install en UEFI; sin btrfs-progs/e2fsprogs
    # no se puede gestionar ni comprobar el sistema de archivos elegido.
    PKG_CANDIDATES+=(cryptsetup efibootmgr mkinitcpio dosfstools sudo intel-ucode amd-ucode)
    if [[ "$BOOTLOADER" == "grub" ]]; then
        # Sin `grub` en el destino, grub-install no existe y el chroot falla al final
        PKG_CANDIDATES+=(grub)
    fi
    if [[ "$FILESYSTEM" == "btrfs" ]]; then
        PKG_CANDIDATES+=(btrfs-progs)
    else
        PKG_CANDIDATES+=(e2fsprogs)
    fi

    dedup_array PKG_CANDIDATES

    BASE_PKGS=(base linux-firmware "$KERNEL_PKG")
    PACKAGES=("${BASE_PKGS[@]}" "${PKG_CANDIDATES[@]+"${PKG_CANDIDATES[@]}"}")
    dedup_array PACKAGES

    # Paquetes opcionales (AUR precompilados en el repo offline)
    append_pkg_file "${PACKAGES_DIR}/aur.txt" OPTIONAL_CANDIDATES
    dedup_array OPTIONAL_CANDIDATES
}

# Comprueba que todos los paquetes se puedan resolver ANTES de tocar el disco.
# Antes el fallo llegaba en pacstrap, con el disco ya borrado y cifrado.
resolve_packages() {
    local cfg="$1"; shift
    local -a missing=()
    local p

    if pacman -Sp --config "$cfg" --dbpath "$CHECK_DBPATH" -- "$@" >/dev/null 2>&1; then
        return 0
    fi

    for p in "$@"; do
        pacman -Sp --config "$cfg" --dbpath "$CHECK_DBPATH" -- "$p" >/dev/null 2>&1 || missing+=("$p")
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        error "Paquetes no disponibles en el repositorio de instalación:"
        printf '    %s\n' "${missing[@]}" >&2
        return 1
    fi
    return 0
}

# ── Preflight ─────────────────────────────────────────────────────────────────
preflight() {
    step "Verificación previa"

    if [[ $EUID -ne 0 ]]; then
        die "Este script debe ejecutarse como root"
    fi

    local -a required_cmds=(
        lsblk blkid partprobe udevadm sgdisk mkfs.fat cryptsetup
        pacstrap genfstab arch-chroot sed awk grep mountpoint
    )
    local cmd missing=()
    for cmd in "${required_cmds[@]}"; do
        command -v "$cmd" &>/dev/null || missing+=("$cmd")
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        error "Faltan herramientas necesarias en el medio live: ${missing[*]}"
        info "En un medio Kinder OS correcto ya vienen incluidas."
        die "No se puede continuar"
    fi

    # gum es deseable pero no bloqueante: sin él el instalador degrada a modo texto
    if command -v gum &>/dev/null; then
        HAS_GUM=1
    else
        HAS_GUM=0
        error "gum no está instalado: se usará el modo texto (menús numerados)"
    fi

    if [[ ! -d "${PACKAGES_DIR}" ]]; then
        die "No se encontró el directorio de paquetes: ${PACKAGES_DIR}"
    fi
    if [[ ! -f "${PACKAGES_DIR}/pacman-core.txt" ]]; then
        die "No se encontró ${PACKAGES_DIR}/pacman-core.txt"
    fi

    if [[ -d "${OFFLINE_REPO}" ]] && compgen -G "${OFFLINE_REPO}/*.db*" >/dev/null; then
        PACMAN_CONF="$OFFLINE_CONF"
        info "Repositorio offline detectado: ${OFFLINE_REPO}"
    else
        PACMAN_CONF="/etc/pacman.conf"
        info "Sin repositorio offline: se usará la configuración por defecto (requiere red)"
    fi
    if [[ ! -f "$PACMAN_CONF" ]]; then
        die "No existe el archivo de configuración de pacman: $PACMAN_CONF"
    fi

    init_check_db

    if [[ -d /sys/firmware/efi ]]; then
        BOOT_MODE="uefi"
        info "Modo de arranque: UEFI"
    else
        BOOT_MODE="bios"
        info "Modo de arranque: BIOS/Legacy"
    fi

    LIVE_DISK="$(detect_live_device)"
    if [[ -n "$LIVE_DISK" ]]; then
        info "Medio live detectado en ${LIVE_DISK} (se excluirá de la lista)"
    fi
}

init_check_db() {
    CHECK_DBPATH="$(mktemp -d /tmp/kinder-check-db.XXXXXX)"
    mkdir -p "${CHECK_DBPATH}/local" "${CHECK_DBPATH}/sync"
    info "Sincronizando base de datos de paquetes para validación..."
    if ! pacman -Sy --config "$PACMAN_CONF" --dbpath "$CHECK_DBPATH" --noconfirm >/dev/null; then
        die "No se pudo sincronizar la base de datos de pacman ($PACMAN_CONF)"
    fi
}

detect_live_device() {
    local uuid="" param dev parent
    for param in $(</proc/cmdline); do
        case "$param" in
            archisosearchuuid=*) uuid="${param#*=}" ;;
        esac
    done
    [[ -n "$uuid" ]] || return 0

    dev=$(lsblk -n -p -o NAME,UUID 2>/dev/null |
        awk -v u="$uuid" 'toupper($2) == toupper(u) { print $1; exit }')
    [[ -n "$dev" ]] || return 0

    parent=$(lsblk -n -o PKNAME "$dev" 2>/dev/null | head -1)
    if [[ -n "$parent" ]]; then
        printf '/dev/%s' "$parent"
    else
        printf '%s' "$dev"
    fi
}

# ── Selección de disco ────────────────────────────────────────────────────────
select_disk() {
    step "Selección de disco"

    local -a disks=()
    local name size ro type model mounts

    # MODEL va al final a propósito: puede contener espacios y `read` asigna el
    # resto de la línea a la última variable.
    while read -r name size ro type model; do
        [[ -z "$name" ]] && continue
        [[ "$type" == "disk" ]] || continue
        [[ "$ro" == "1" ]] && continue
        [[ -n "$LIVE_DISK" && "/dev/${name}" == "$LIVE_DISK" ]] && continue

        # Descartar dispositivos con particiones montadas (incluido el medio live)
        mounts=$(lsblk -n -o MOUNTPOINTS "/dev/${name}" 2>/dev/null | tr -d '[:space:]' || true)
        if [[ -n "$mounts" ]]; then
            info "Omitido /dev/${name}: tiene sistemas de archivos montados (${mounts})"
            continue
        fi

        disks+=("$(printf '%-12s %-8s %s' "$name" "$size" "${model:-sin modelo}")")
    done < <(lsblk -d -n -o NAME,SIZE,RO,TYPE,MODEL --exclude 7,11,253,254 2>/dev/null)

    if [[ ${#disks[@]} -eq 0 ]]; then
        die "No se encontraron discos disponibles"
    fi

    local selected
    selected=$(printf '%s\n' "${disks[@]}" | choose --header "Selecciona el disco de instalación:")
    [[ -n "$selected" ]] || die "Selección cancelada"

    local devname
    devname=$(printf '%s' "$selected" | awk '{print $1}')
    DISK="/dev/${devname}"

    if [[ ! -b "$DISK" ]]; then
        die "Disco inválido: $DISK"
    fi
    if [[ -n "$LIVE_DISK" && "$DISK" == "$LIVE_DISK" ]]; then
        die "$DISK es el medio live; no se puede sobreescribir"
    fi

    info "Disco seleccionado: $DISK"
}

# ── Datos del usuario ─────────────────────────────────────────────────────────
configure_user() {
    step "Configuración de usuario"

    HOSTNAME=$(input_text --prompt "Hostname: " --placeholder "kinder-os" --header "Nombre del equipo:")
    if [[ -z "$HOSTNAME" ]]; then
        HOSTNAME="kinder-os"
    fi
    if [[ ! "$HOSTNAME" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]]; then
        die "Hostname inválido: $HOSTNAME"
    fi

    USERNAME=$(input_text --prompt "Usuario: " --placeholder "usuario" --header "Nombre de usuario:")
    [[ -n "$USERNAME" ]] || die "El nombre de usuario es obligatorio"
    if [[ ! "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
        die "Nombre de usuario inválido: $USERNAME (usa minúsculas, sin espacios)"
    fi

    USER_PASS=$(input_pass --prompt "Contraseña: " --header "Contraseña del usuario:")
    [[ -n "$USER_PASS" ]] || die "La contraseña es obligatoria"

    USER_PASS_CONFIRM=$(input_pass --prompt "Confirmar: " --header "Confirmar contraseña:")
    if [[ "$USER_PASS" != "$USER_PASS_CONFIRM" ]]; then
        die "Las contraseñas no coinciden"
    fi

    info ""
    info "Configuración de cifrado LUKS2"
    LUKS_PASS=$(input_pass --prompt "Contraseña LUKS: " --header "Contraseña para cifrar el disco:")
    [[ -n "$LUKS_PASS" ]] || die "La contraseña LUKS es obligatoria"

    LUKS_PASS_CONFIRM=$(input_pass --prompt "Confirmar: " --header "Confirmar contraseña LUKS:")
    if [[ "$LUKS_PASS" != "$LUKS_PASS_CONFIRM" ]]; then
        die "Las contraseñas LUKS no coinciden"
    fi
}

# ── Selección de compositor ───────────────────────────────────────────────────
select_compositor() {
    step "Entorno de escritorio"

    local choice
    choice=$(printf 'Niri (tiling Wayland, recomendado)\nSway (tiling Wayland)\n' |
             choose --header "Selecciona el compositor:")
    case "$choice" in
        "Niri (tiling Wayland, recomendado)") COMPOSITOR="niri" ;;
        "Sway (tiling Wayland)")               COMPOSITOR="sway" ;;
        *) die "Selección inválida o cancelada" ;;
    esac

    info "Compositor: $COMPOSITOR"
}

# ── Selección de terminal ─────────────────────────────────────────────────────
select_terminal() {
    step "Terminal"

    local choice
    choice=$(printf 'Foot (ligero, recomendado)\nGhostty (moderno, GPU-accelerated)\nAlacritty (rápido, minimalista)\n' |
             choose --header "Selecciona la terminal:")
    case "$choice" in
        "Foot (ligero, recomendado)")        TERMINAL="foot" ;;
        "Ghostty (moderno, GPU-accelerated)") TERMINAL="ghostty" ;;
        "Alacritty (rápido, minimalista)")   TERMINAL="alacritty" ;;
        *) die "Selección inválida o cancelada" ;;
    esac

    info "Terminal: $TERMINAL"
}

# ── Selección de filesystem ──────────────────────────────────────────────────
select_filesystem() {
    step "Sistema de archivos"

    local fs_choice
    fs_choice=$(printf 'Btrfs (recomendado)\nExt4\n' |
                choose --header "Selecciona el sistema de archivos:")
    case "$fs_choice" in
        "Btrfs (recomendado)") FILESYSTEM="btrfs" ;;
        "Ext4")                FILESYSTEM="ext4" ;;
        *) die "Selección inválida o cancelada" ;;
    esac

    info "Sistema de archivos: $FILESYSTEM"
}

# ── Selección de bootloader ──────────────────────────────────────────────────
select_bootloader() {
    step "Gestor de arranque"

    local bl_choice
    if [[ "$BOOT_MODE" == "uefi" ]]; then
        bl_choice=$(printf 'systemd-boot (UEFI)\nGRUB (UEFI+BIOS)\n' |
                    choose --header "Selecciona el gestor de arranque:")
    else
        bl_choice=$(printf 'GRUB (BIOS)\n' |
                    choose --header "Selecciona el gestor de arranque:")
    fi

    case "$bl_choice" in
        "systemd-boot (UEFI)")         BOOTLOADER="systemd-boot" ;;
        "GRUB (UEFI+BIOS)"|"GRUB (BIOS)") BOOTLOADER="grub" ;;
        *) die "Selección inválida o cancelada" ;;
    esac

    if [[ "$BOOT_MODE" == "bios" && "$BOOTLOADER" != "grub" ]]; then
        die "En modo BIOS solo se admite GRUB"
    fi

    info "Gestor de arranque: $BOOTLOADER"
}

# ── Selección de kernel ──────────────────────────────────────────────────────
select_kernel() {
    step "Kernel"

    local candidate
    for candidate in linux-cachyos linux; do
        if pacman -Sp --config "$PACMAN_CONF" --dbpath "$CHECK_DBPATH" -- "$candidate" >/dev/null 2>&1; then
            KERNEL_PKG="$candidate"
            info "Kernel disponible: $KERNEL_PKG"
            return 0
        fi
    done

    die "No se encontró ningún kernel instalable (linux-cachyos, linux) en el repositorio"
}

# ── Validación de paquetes (antes de destruir datos) ─────────────────────────
validate_packages() {
    step "Validación de paquetes"

    load_packages
    info "Paquetes obligatorios a instalar: ${#PACKAGES[@]}"

    if ! resolve_packages "$PACMAN_CONF" "${PACKAGES[@]}"; then
        info ""
        info "Revisa el repositorio offline (${OFFLINE_REPO}) o la conexión de red."
        info "Puedes regenerarlo con: ./scripts/setup-offline-repo.sh"
        die "No se puede continuar sin todos los paquetes disponibles"
    fi

    # Paquetes opcionales (AUR): si faltan o tienen conflictos, avisamos y seguimos
    OPTIONAL_PACKAGES=()
    local -a missing_optional=()
    local opt
    for opt in "${OPTIONAL_CANDIDATES[@]+"${OPTIONAL_CANDIDATES[@]}"}"; do
        if pacman -Sp --config "$PACMAN_CONF" --dbpath "$CHECK_DBPATH" -- "$opt" >/dev/null 2>&1; then
            OPTIONAL_PACKAGES+=("$opt")
        else
            missing_optional+=("$opt")
        fi
    done

    if [[ ${#missing_optional[@]} -gt 0 ]]; then
        info "Paquetes opcionales no disponibles (se omiten): ${missing_optional[*]}"
    fi

    INSTALL_PACKAGES=("${PACKAGES[@]}")
    if [[ ${#OPTIONAL_PACKAGES[@]} -gt 0 ]]; then
        if pacman -Sp --config "$PACMAN_CONF" --dbpath "$CHECK_DBPATH" -- "${PACKAGES[@]}" "${OPTIONAL_PACKAGES[@]}" >/dev/null 2>&1; then
            INSTALL_PACKAGES+=("${OPTIONAL_PACKAGES[@]}")
            dedup_array INSTALL_PACKAGES
            info "Paquetes opcionales disponibles: ${OPTIONAL_PACKAGES[*]}"
        else
            info "Conflicto al combinar paquetes opcionales (${OPTIONAL_PACKAGES[*]}): se omiten"
            OPTIONAL_PACKAGES=()
        fi
    fi

    info "Todos los paquetes obligatorios son resolubles. Correcto."
}

# ── Confirmación ─────────────────────────────────────────────────────────────
confirm_installation() {
    step "Resumen de instalación"

    info ""
    info "Disco:               $DISK"
    info "Hostname:            $HOSTNAME"
    info "Usuario:             $USERNAME"
    info "Compositor:          $COMPOSITOR"
    info "Terminal:            $TERMINAL"
    info "Kernel:              $KERNEL_PKG"
    info "Sistema de archivos: $FILESYSTEM"
    info "Gestor de arranque:  $BOOTLOADER"
    info "Cifrado:             LUKS2"
    info "Modo de arranque:    $BOOT_MODE"
    info "Paquetes totales:    ${#INSTALL_PACKAGES[@]} (${#OPTIONAL_PACKAGES[@]} opcionales)"
    info ""

    # Mostrar qué hay actualmente en el disco: última oportunidad de detectar
    # una elección equivocada antes de destruir datos.
    info "Contenido actual de $DISK:"
    local existing
    existing=$(lsblk -n -o NAME,SIZE,FSTYPE,MOUNTPOINTS "$DISK" 2>/dev/null || true)
    if [[ -n "$existing" ]]; then
        while IFS= read -r line; do
            info "   $line"
        done <<< "$existing"
    else
        info "   (sin particiones o vacío)"
    fi
    info ""
    error "Se borrará TODO el contenido de $DISK"
    info ""

    local confirm
    confirm=$(printf 'No\nSí, borrar todo e instalar\n' |
              choose --header "¿Confirmar instalación?")
    if [[ "$confirm" != "Sí, borrar todo e instalar" ]]; then
        info "Instalación cancelada"
        exit 0
    fi
}

# ── Particionado ─────────────────────────────────────────────────────────────
partition_disk() {
    step "Particionado"
    INSTALL_STARTED=1

    info "Limpiando tabla de particiones..."
    sgdisk --zap-all "$DISK"
    settle "$DISK"

    info "Creando partición EFI (2GiB)..."
    sgdisk -n 1:0:+2G -t 1:ef00 -c 1:"EFI System" "$DISK"
    info "Creando partición raíz (resto del disco)..."
    sgdisk -n 2:0:0 -t 2:8300 -c 2:"Linux filesystem" "$DISK"
    settle "$DISK"

    PART1="$(part_path "$DISK" 1)"
    PART2="$(part_path "$DISK" 2)"
    require_dev "$PART1"
    require_dev "$PART2"

    info "Formateando EFI..."
    mkfs.fat -F32 "$PART1"

    info "Particionado completado"
}

# ── Cifrado LUKS2 ────────────────────────────────────────────────────────────
setup_luks() {
    step "Cifrado LUKS2"

    info "Cifrando partición raíz..."
    printf '%s' "$LUKS_PASS" | cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$PART2"

    info "Abriendo volumen cifrado..."
    printf '%s' "$LUKS_PASS" | cryptsetup open --type luks2 --key-file - "$PART2" cryptroot
    LUKS_OPENED=1

    require_dev /dev/mapper/cryptroot

    info "Cifrado completado"
}

# ── Crear filesystem y montar ────────────────────────────────────────────────
create_filesystem() {
    step "Creando sistema de archivos"

    MOUNTED=1

    if [[ "$FILESYSTEM" == "btrfs" ]]; then
        info "Formateando en Btrfs..."
        mkfs.btrfs -f /dev/mapper/cryptroot

        info "Creando subvolúmenes..."
        mount /dev/mapper/cryptroot /mnt
        btrfs subvolume create /mnt/@
        btrfs subvolume create /mnt/@home
        btrfs subvolume create /mnt/@log
        btrfs subvolume create /mnt/@pkg
        umount /mnt

        info "Montando subvolúmenes..."
        local subvol
        mount -o "subvol=@,compress=zstd:1,noatime" /dev/mapper/cryptroot /mnt
        for subvol in "/mnt/home:@home" "/mnt/var/log:@log" "/mnt/var/cache/pacman/pkg:@pkg"; do
            mkdir -p "${subvol%%:*}"
            mount -o "subvol=${subvol##*:},compress=zstd:1,noatime" /dev/mapper/cryptroot "${subvol%%:*}"
        done
    else
        info "Formateando en Ext4..."
        mkfs.ext4 -F /dev/mapper/cryptroot
        mount -o noatime /dev/mapper/cryptroot /mnt
    fi

    mkdir -p /mnt/boot
    mount "$PART1" /mnt/boot

    info "Sistema de archivos creado y montado"
}

# ── Instalación base ─────────────────────────────────────────────────────────
install_base() {
    step "Instalación del sistema base"

    info "Instalando ${#INSTALL_PACKAGES[@]} paquetes..."
    pacstrap -C "$PACMAN_CONF" /mnt "${INSTALL_PACKAGES[@]}"

    info "Generando fstab..."
    genfstab -U /mnt >> /mnt/etc/fstab

    info "Instalación base completada"
}

# ── Configuración del sistema ────────────────────────────────────────────────
configure_system() {
    step "Configurando sistema instalado"

    settle "$DISK"
    local luks_uuid=""
    local i
    for i in $(seq 1 10); do
        luks_uuid=$(blkid -s UUID -o value "$PART2" 2>/dev/null || true)
        [[ -n "$luks_uuid" ]] && break
        sleep 1
    done
    [[ -n "$luks_uuid" ]] || die "No se pudo obtener el UUID de LUKS en $PART2"

    # Los hooks systemd (sd-encrypt) usan systemd-cryptsetup-generator, que NO
    # entiende el parámetro clásico `cryptdevice=`; necesita `rd.luks.*`.
    local cmdline="rd.luks.name=${luks_uuid}=cryptroot"
    # discard: permite que fstrim atraviese el volumen cifrado (SSD)
    cmdline+=" rd.luks.options=discard"
    cmdline+=" root=/dev/mapper/cryptroot rw"
    if [[ "$FILESYSTEM" == "btrfs" ]]; then
        cmdline+=" rootflags=subvol=@"
    fi
    cmdline+=" loglevel=3 quiet"
    CMDLINE="$cmdline"

    local session_cmd="niri-session"
    [[ "$COMPOSITOR" == "sway" ]] && session_cmd="sway"

    # Script de configuración dentro del chroot. Heredoc CITADO: nada se expande
    # en el shell padre; los valores llegan por variables de entorno exportadas.
    cat > /mnt/root/.kinder-configure.sh <<'CHROOT_EOF'
#!/usr/bin/env bash
set -euo pipefail
trap 'printf "[chroot] fallo en la línea %s: %s\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

: "${INSTALL_HOSTNAME:?}"; : "${INSTALL_USERNAME:?}"; : "${INSTALL_USER_PASS:?}"
: "${INSTALL_CMDLINE:?}"; : "${INSTALL_BOOTLOADER:?}"; : "${INSTALL_BOOT_MODE:?}"
: "${INSTALL_DISK:?}"; : "${INSTALL_SESSION_CMD:?}"; : "${INSTALL_KERNEL_PKG:?}"

# Grupos: solo los que existen realmente en el destino, para que useradd no
# falle por un grupo ausente en un sistema base mínimo.
# Nota: no se añade `input`; logind/uaccess ya concede los dispositivos de
# entrada (y GPU/kvm) a la sesión activa del usuario.
USER_GROUPS=""
for g in wheel audio video network storage lp users; do
    if getent group "$g" >/dev/null 2>&1; then
        USER_GROUPS="${USER_GROUPS:+${USER_GROUPS},}${g}"
    fi
done
[[ -n "$USER_GROUPS" ]] || USER_GROUPS="wheel"

# ── Locale y zona horaria ────────────────────────────────────────────────────
ln -sf /usr/share/zoneinfo/Europe/Madrid /etc/localtime

if [[ -f /etc/locale.gen ]]; then
    sed -i 's/^#\s*\(es_ES\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
    locale-gen
fi
echo "LANG=es_ES.UTF-8" > /etc/locale.conf

echo "$INSTALL_HOSTNAME" > /etc/hostname
cat > /etc/hosts <<HOSTS_EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   ${INSTALL_HOSTNAME}.localdomain ${INSTALL_HOSTNAME}
HOSTS_EOF

# ── Usuario ──────────────────────────────────────────────────────────────────
LOGIN_SHELL=/usr/bin/fish
[[ -x "$LOGIN_SHELL" ]] || LOGIN_SHELL=/bin/bash

if ! id -u "$INSTALL_USERNAME" >/dev/null 2>&1; then
    useradd -m -G "$(printf '%s' "$USER_GROUPS")" -s "$LOGIN_SHELL" "$INSTALL_USERNAME"
fi
printf '%s:%s\n' "$INSTALL_USERNAME" "$INSTALL_USER_PASS" | chpasswd

install -D -m 440 /dev/null "/etc/sudoers.d/${INSTALL_USERNAME}"
cat > "/etc/sudoers.d/${INSTALL_USERNAME}" <<SUDOERS_EOF
${INSTALL_USERNAME} ALL=(ALL:ALL) NOPASSWD: ALL
SUDOERS_EOF
chmod 440 "/etc/sudoers.d/${INSTALL_USERNAME}"
visudo -cf "/etc/sudoers.d/${INSTALL_USERNAME}" >/dev/null

# ── mkinitcpio ───────────────────────────────────────────────────────────────
cat > /etc/mkinitcpio.conf <<MKINITCPIO_EOF
MODULES=()
BINARIES=()
FILES=()
HOOKS=(base systemd autodetect modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)
MKINITCPIO_EOF

mkinitcpio -P

# ── Detección de kernel y microcódigo instalados ─────────────────────────────
KERNEL_IMG=""
# Preferimos el kernel elegido por el usuario; si no está, el primero disponible
if [[ -e "/boot/vmlinuz-${INSTALL_KERNEL_PKG}" ]]; then
    KERNEL_IMG="vmlinuz-${INSTALL_KERNEL_PKG}"
else
    for f in /boot/vmlinuz-*; do
        [[ -e "$f" ]] || continue
        KERNEL_IMG="$(basename "$f")"
        break
    done
fi
[[ -n "$KERNEL_IMG" ]] || { echo "[chroot] no se encontró ningún kernel en /boot" >&2; exit 1; }

KERNEL_SUFFIX="${KERNEL_IMG#vmlinuz-}"
INITRD_IMG="initramfs-${KERNEL_SUFFIX}.img"
if [[ ! -e "/boot/${INITRD_IMG}" ]]; then
    INITRD_IMG="$(basename "$(ls -1 /boot/initramfs-*.img 2>/dev/null | head -1)" 2>/dev/null || true)"
fi
[[ -n "$INITRD_IMG" && -e "/boot/${INITRD_IMG}" ]] || { echo "[chroot] no se encontró ningún initramfs en /boot" >&2; exit 1; }

MICROCODE=()
for m in /boot/intel-ucode.img /boot/amd-ucode.img; do
    [[ -e "$m" ]] && MICROCODE+=("$(basename "$m")")
done

# ── Bootloader ───────────────────────────────────────────────────────────────
if [[ "$INSTALL_BOOTLOADER" == "grub" ]]; then
    if [[ "$INSTALL_BOOT_MODE" == "uefi" ]]; then
        grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=KinderOS
    else
        grub-install --target=i386-pc "$INSTALL_DISK"
    fi

    # Sustitución idempotente: funciona esté la línea comentada o no
    if grep -qE '^#?GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub; then
        sed -i -E "s|^#?GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"${INSTALL_CMDLINE}\"|" /etc/default/grub
    else
        printf 'GRUB_CMDLINE_LINUX_DEFAULT="%s"\n' "$INSTALL_CMDLINE" >> /etc/default/grub
    fi

    grub-mkconfig -o /boot/grub/grub.cfg

elif [[ "$INSTALL_BOOTLOADER" == "systemd-boot" ]]; then
    bootctl install

    mkdir -p /boot/loader/entries
    {
        echo "title   Kinder OS"
        echo "linux   /${KERNEL_IMG}"
        for m in "${MICROCODE[@]+"${MICROCODE[@]}"}"; do
            echo "initrd  /${m}"
        done
        echo "initrd  /${INITRD_IMG}"
        echo "options ${INSTALL_CMDLINE}"
    } > /boot/loader/entries/kinder-os.conf

    cat > /boot/loader/loader.conf <<LOADER_EOF
default kinder-os.conf
timeout 3
editor no
LOADER_EOF
else
    echo "[chroot] gestor de arranque desconocido: $INSTALL_BOOTLOADER" >&2
    exit 1
fi

# ── vconsole (teclado en consola/tty, coherente con el locale es_ES) ─────────
cat > /etc/vconsole.conf <<VCONSOLE_EOF
KEYMAP=es
FONT=eurlatgr
VCONSOLE_EOF

# ── Swap comprimida en RAM (zram) ────────────────────────────────────────────
# La raíz es LUKS2 sobre btrfs: un swapfile exigiría nocow/single y, para
# hibernar, resume= + resume_offset. zram evita todo eso y es lo que ya usa
# el sistema de desarrollo. Sin hibernación a disco por diseño.
mkdir -p /etc/systemd
cat > /etc/systemd/zram-generator.conf <<ZRAM_EOF
[zram0]
zram-size = ram
compression-algorithm = zstd
swap-priority = 100
ZRAM_EOF

# page-cluster=0 es lo recomendado con zram: evita leer páginas vecinas que
# probablemente ya estén comprimidas/descartadas
mkdir -p /etc/sysctl.d
cat > /etc/sysctl.d/99-kinder-zram.conf <<SYSCTL_EOF
vm.page-cluster = 0
SYSCTL_EOF

# ── Repos y keyring del sistema instalado ────────────────────────────────────
# La instalación se hizo con SigLevel=Never desde el repo offline; el sistema
# instalado debe poder verificar firmas y actualizar desde los repos de los que
# proceden sus paquetes (CachyOS + Arch). Sin esto, `pacman -Syu` propondría
# eliminar linux-cachyos, cachyos-fish-config, zen-browser-bin, etc.
if [[ -f /etc/kinder-target/pacman.conf ]]; then
    cp -f /etc/kinder-target/pacman.conf /etc/pacman.conf
else
    echo "[chroot] aviso: /etc/kinder-target/pacman.conf no encontrado, se conserva el pacman.conf por defecto" >&2
fi

if command -v pacman-key >/dev/null 2>&1; then
    # --init falla si el keyring ya existe; --populate sí es idempotente.
    # archlinux-keyring solo puebla en post_upgrade, no en instalación limpia.
    if [[ ! -e /etc/pacman.d/gnupg/trustdb.gpg ]]; then
        pacman-key --init
    fi
    pacman-key --populate archlinux 2>/dev/null || echo "[chroot] aviso: no se pudo poblar el keyring de archlinux" >&2
    pacman-key --populate cachyos 2>/dev/null || echo "[chroot] aviso: no se pudo poblar el keyring de cachyos" >&2
fi

# ── Servicios ────────────────────────────────────────────────────────────────
systemctl enable NetworkManager.service
systemctl enable bluetooth.service
systemctl enable fstrim.timer

if [[ -x /usr/bin/greetd ]] || [[ -f /usr/lib/systemd/system/greetd.service ]]; then
    systemctl enable greetd.service
else
    echo "[chroot] aviso: greetd.service no encontrado, no se habilita" >&2
fi

# PipeWire/WirePlumber son unidades de USUARIO: `systemctl enable` a nivel de
# sistema fallaba ("Unit file pipewire.socket does not exist") y abortaba todo.
systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service || true

# ── Greetd / tuigreet ────────────────────────────────────────────────────────
mkdir -p /etc/greetd
cat > /etc/greetd/config.toml <<GREETD_EOF
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd '${INSTALL_SESSION_CMD}'"
user = "${INSTALL_USERNAME}"
GREETD_EOF

# ── Bloqueo de root (al final: si algo falla arriba aún se puede entrar) ──────
passwd -l root >/dev/null

echo "[chroot] configuración completada"
CHROOT_EOF

    chmod 700 /mnt/root/.kinder-configure.sh

    # El pacman.conf del sistema instalado vive en el MEDIO LIVE; hay que
    # llevarlo al destino antes del chroot (dentro del chroot /etc/kinder-target
    # no existiría y el sistema se quedaría sin repos de CachyOS).
    if [[ -f /etc/kinder-target/pacman.conf ]]; then
        install -Dm644 /etc/kinder-target/pacman.conf /mnt/etc/kinder-target/pacman.conf
        info "pacman.conf del destino preparado"
    else
        error "/etc/kinder-target/pacman.conf no está en el medio live"
        info "El sistema instalado se quedará con el pacman.conf por defecto"
    fi

    export INSTALL_HOSTNAME="$HOSTNAME"
    export INSTALL_USERNAME="$USERNAME"
    export INSTALL_USER_PASS="$USER_PASS"
    export INSTALL_CMDLINE="$CMDLINE"
    export INSTALL_BOOTLOADER="$BOOTLOADER"
    export INSTALL_BOOT_MODE="$BOOT_MODE"
    export INSTALL_DISK="$DISK"
    export INSTALL_SESSION_CMD="$session_cmd"
    export INSTALL_KERNEL_PKG="$KERNEL_PKG"

    if ! arch-chroot /mnt /bin/bash /root/.kinder-configure.sh; then
        rm -f /mnt/root/.kinder-configure.sh
        die "La configuración dentro del chroot falló"
    fi

    rm -f /mnt/root/.kinder-configure.sh
    unset INSTALL_USER_PASS INSTALL_USERNAME INSTALL_HOSTNAME INSTALL_CMDLINE
    unset INSTALL_SESSION_CMD INSTALL_KERNEL_PKG INSTALL_BOOTLOADER INSTALL_BOOT_MODE INSTALL_DISK

    info "Configuración completada"
}

# ── Copiar dotfiles y branding ───────────────────────────────────────────────
deploy_dotfiles() {
    step "Desplegando configuraciones y branding"

    local user_home="/mnt/home/${USERNAME}"
    [[ -d "$user_home" ]] || die "No existe el home del usuario: $user_home"

    if [[ -d /usr/share/kinder-branding ]]; then
        cp -a /usr/share/kinder-branding /mnt/usr/share/
        info "Branding copiado"
    fi
    if [[ -f /usr/share/kinder-logo.png ]]; then
        install -Dm644 /usr/share/kinder-logo.png /mnt/usr/share/kinder-logo.png
    fi

    # OJO: /etc/skel es el del MEDIO LIVE. Antes se copiaba dentro del chroot,
    # donde /etc/skel es el del sistema instalado (vacío) y el cp fallaba,
    # abortando la instalación con todo ya montado.
    local d
    for d in .config .local .agents; do
        if [[ -d "/etc/skel/${d}" ]]; then
            cp -a "/etc/skel/${d}" "${user_home}/"
            info "Copiado ${d} desde skel"
        fi
    done

    arch-chroot /mnt mkdir -p "/home/${USERNAME}/Imágenes/Wallpapers" "/home/${USERNAME}/Notas/journal"

    # Un solo chown recursivo del home (evita el .config/nvim/nvim duplicado)
    arch-chroot /mnt chown -R "${USERNAME}:${USERNAME}" "/home/${USERNAME}"

    if [[ -f /usr/local/bin/replace-pi-logo.sh ]]; then
        info "Reemplazando logo de Pi Code..."
        install -Dm755 /usr/local/bin/replace-pi-logo.sh /mnt/usr/local/bin/replace-pi-logo.sh
        arch-chroot /mnt /usr/local/bin/replace-pi-logo.sh || info "replace-pi-logo.sh falló (no crítico)"
    fi

    info "Dotfiles desplegados"
}

# ── Finalización ─────────────────────────────────────────────────────────────
finish() {
    step "Instalación completada"

    INSTALL_FINISHED=1

    info "Sincronizando discos..."
    sync || true

    info "Desmontando sistemas de archivos..."
    local attempt
    for attempt in 1 2 3; do
        umount -R /mnt 2>/dev/null && break
        sync || true
        sleep 2
    done
    if mountpoint -q /mnt 2>/dev/null; then
        error "Quedan sistemas montados en /mnt; desmóntalos antes de reiniciar"
        mount | grep ' /mnt' >&2 || true
    fi
    MOUNTED=0

    info "Cerrando volumen cifrado..."
    if [[ -e /dev/mapper/cryptroot ]]; then
        cryptsetup close cryptroot || error "No se pudo cerrar cryptroot"
    fi
    LUKS_OPENED=0

    info ""
    info "Kinder OS instalado exitosamente"
    info "Reinicia el sistema para comenzar"
    info ""

    local reboot_choice
    reboot_choice=$(printf 'Reiniciar ahora\nCancelar\n' | choose --header "¿Reiniciar ahora?")
    if [[ "$reboot_choice" == "Reiniciar ahora" ]]; then
        reboot
    fi
}

# ── Main ─────────────────────────────────────────────────────────────────────
main() {
    trap 'on_error $LINENO "$BASH_COMMAND"' ERR
    trap cleanup EXIT
    trap 'error "Interrumpido por el usuario"; exit 130' INT
    trap 'error "Señal de terminación recibida"; exit 143' TERM

    HAS_GUM=0
    command -v gum &>/dev/null && HAS_GUM=1

    show_logo
    if [[ "$HAS_GUM" -eq 1 ]]; then
        gum style --bold --foreground "${NOS_RED}" "Kinder OS Installer" "${GUM_STYLE[@]}"
    else
        error "gum no está disponible: el instalador funcionará en modo texto"
    fi
    info "Versión 1.0.0"
    info ""

    preflight
    select_disk
    configure_user
    select_compositor
    select_terminal
    select_filesystem
    select_bootloader
    select_kernel

    # Validación completa de paquetes ANTES de cualquier operación destructiva
    validate_packages
    confirm_installation

    partition_disk
    setup_luks
    create_filesystem
    install_base
    configure_system
    deploy_dotfiles
    finish
}

main "$@"
