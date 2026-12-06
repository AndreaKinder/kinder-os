#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Installer TUI
# Estética: Nothing OS (monocromático, tipografía dot-matrix)
# Herramienta: gum (menús interactivos en terminal)
# =============================================================================

set -euo pipefail

# ── Colores y estilo Nothing OS ───────────────────────────────────────────────
# Paleta: negro (#000000), blanco (#ffffff), gris (#cccccc), acento rojo (#D71921)
NOS_BLACK="#000000"
NOS_WHITE="#ffffff"
NOS_GRAY="#cccccc"
NOS_RED="#D71921"

# Configuración de gum con estilo Nothing OS
GUM_STYLE="--height 20 --width 60 --header-align center --border normal --border-foreground ${NOS_GRAY} --foreground ${NOS_WHITE} --background ${NOS_BLACK}"

# ── Logo ASCII ────────────────────────────────────────────────────────────────
show_logo() {
    cat <<'EOF'

  <K>

  <K>

  <K>

EOF
}

# ── Helpers ───────────────────────────────────────────────────────────────────
step() {
    gum style --bold --foreground "${NOS_RED}" "==> $1"
}

info() {
    gum style --foreground "${NOS_GRAY}" "  $1"
}

error() {
    gum style --bold --foreground "${NOS_RED}" "  [error] $1" >&2
}

# ── Preflight ─────────────────────────────────────────────────────────────────
preflight() {
    step "Verificación previa"
    
    if [[ $EUID -ne 0 ]]; then
        error "Este script debe ejecutarse como root"
        exit 1
    fi
    
    # Verificar gum instalado
    if ! command -v gum &>/dev/null; then
        error "gum no está instalado"
        info "Instalar con: sudo pacman -S gum"
        exit 1
    fi
    
    # Detectar modo UEFI o BIOS
    if [[ -d /sys/firmware/efi ]]; then
        BOOT_MODE="uefi"
        info "Modo de arranque: UEFI"
    else
        BOOT_MODE="bios"
        info "Modo de arranque: BIOS/Legacy"
    fi
}

# ── Selección de disco ────────────────────────────────────────────────────────
select_disk() {
    step "Selección de disco"
    
    # Listar discos disponibles (excluir el medio live)
    local disks=()
    while IFS= read -r line; do
        disks+=("$line")
    done < <(lsblk -d -n -o NAME,SIZE,MODEL --exclude 7,11 2>/dev/null | grep -v "loop\|sr")
    
    if [[ ${#disks[@]} -eq 0 ]]; then
        error "No se encontraron discos disponibles"
        exit 1
    fi
    
    # Mostrar menú con gum
    local selected
    selected=$(printf '%s\n' "${disks[@]}" | gum choose --header "Selecciona el disco de instalación:" ${GUM_STYLE})
    
    if [[ -z "$selected" ]]; then
        error "Selección cancelada"
        exit 1
    fi
    
    DISK="/dev/$(echo "$selected" | awk '{print $1}')"
    info "Disco seleccionado: $DISK"
}

# ── Datos del usuario ─────────────────────────────────────────────────────────
configure_user() {
    step "Configuración de usuario"
    
    # Hostname
    HOSTNAME=$(gum input --prompt "Hostname: " --placeholder "kinder-os" --header "Nombre del equipo:" ${GUM_STYLE})
    if [[ -z "$HOSTNAME" ]]; then
        HOSTNAME="kinder-os"
    fi
    
    # Nombre de usuario
    USERNAME=$(gum input --prompt "Usuario: " --placeholder "usuario" --header "Nombre de usuario:" ${GUM_STYLE})
    if [[ -z "$USERNAME" ]]; then
        error "El nombre de usuario es obligatorio"
        exit 1
    fi
    
    # Contraseña de usuario
    USER_PASS=$(gum input --password --prompt "Contraseña: " --header "Contraseña del usuario:" ${GUM_STYLE})
    if [[ -z "$USER_PASS" ]]; then
        error "La contraseña es obligatoria"
        exit 1
    fi
    
    # Confirmar contraseña
    USER_PASS_CONFIRM=$(gum input --password --prompt "Confirmar: " --header "Confirmar contraseña:" ${GUM_STYLE})
    if [[ "$USER_PASS" != "$USER_PASS_CONFIRM" ]]; then
        error "Las contraseñas no coinciden"
        exit 1
    fi
    
    # Contraseña de cifrado LUKS
    info ""
    info "Configuración de cifrado LUKS2"
    LUKS_PASS=$(gum input --password --prompt "Contraseña LUKS: " --header "Contraseña para cifrar el disco:" ${GUM_STYLE})
    if [[ -z "$LUKS_PASS" ]]; then
        error "La contraseña LUKS es obligatoria"
        exit 1
    fi
    
    LUKS_PASS_CONFIRM=$(gum input --password --prompt "Confirmar: " --header "Confirmar contraseña LUKS:" ${GUM_STYLE})
    if [[ "$LUKS_PASS" != "$LUKS_PASS_CONFIRM" ]]; then
        error "Las contraseñas LUKS no coinciden"
        exit 1
    fi
}

# ── Selección de filesystem ──────────────────────────────────────────────────
select_filesystem() {
    step "Sistema de archivos"
    
    local fs_choice
    fs_choice=$(printf 'Btrfs (recomendado)\nExt4\n' | gum choose --header "Selecciona el sistema de archivos:" ${GUM_STYLE})
    
    case "$fs_choice" in
        "Btrfs (recomendado)")
            FILESYSTEM="btrfs"
            ;;
        "Ext4")
            FILESYSTEM="ext4"
            ;;
        *)
            error "Selección inválida"
            exit 1
            ;;
    esac
    
    info "Sistema de archivos: $FILESYSTEM"
}

# ── Selección de bootloader ──────────────────────────────────────────────────
select_bootloader() {
    step "Gestor de arranque"
    
    local bl_choice
    if [[ "$BOOT_MODE" == "uefi" ]]; then
        bl_choice=$(printf 'systemd-boot (UEFI)\nGRUB (UEFI+BIOS)\n' | gum choose --header "Selecciona el gestor de arranque:" ${GUM_STYLE})
    else
        bl_choice=$(printf 'GRUB (BIOS)\n' | gum choose --header "Selecciona el gestor de arranque:" ${GUM_STYLE})
    fi
    
    case "$bl_choice" in
        "systemd-boot (UEFI)")
            BOOTLOADER="systemd-boot"
            ;;
        "GRUB (UEFI+BIOS)"|"GRUB (BIOS)")
            BOOTLOADER="grub"
            ;;
        *)
            error "Selección inválida"
            exit 1
            ;;
    esac
    
    info "Gestor de arranque: $BOOTLOADER"
}

# ── Confirmación ─────────────────────────────────────────────────────────────
confirm_installation() {
    step "Resumen de instalación"
    
    info ""
    info "Disco:              $DISK"
    info "Hostname:           $HOSTNAME"
    info "Usuario:            $USERNAME"
    info "Sistema de archivos: $FILESYSTEM"
    info "Gestor de arranque: $BOOTLOADER"
    info "Cifrado:            LUKS2"
    info ""
    info "Modo de arranque:   $BOOT_MODE"
    info ""
    
    local confirm
    confirm=$(printf 'No\nSí, borrar todo e instalar\n' | gum choose --header "¿Confirmar instalación?" ${GUM_STYLE})
    
    if [[ "$confirm" != "Sí, borrar todo e instalar" ]]; then
        error "Instalación cancelada"
        exit 0
    fi
}

# ── Particionado ─────────────────────────────────────────────────────────────
partition_disk() {
    step "Particionado"
    
    info "Limpiando tabla de particiones..."
    sgdisk --zap-all "$DISK"
    
    info "Creando partición EFI (2GiB)..."
    sgdisk -n 1:0:+2G -t 1:ef00 -c 1:"EFI System" "$DISK"
    mkfs.fat -F32 "${DISK}1"
    
    info "Creando partición raíz (resto del disco)..."
    sgdisk -n 2:0:0 -t 2:8300 -c 2:"Linux filesystem" "$DISK"
    
    info "Particionado completado"
}

# ── Cifrado LUKS2 ────────────────────────────────────────────────────────────
setup_luks() {
    step "Cifrado LUKS2"
    
    info "Cifrando partición raíz..."
    echo -n "$LUKS_PASS" | cryptsetup luksFormat --type luks2 --batch-mode "${DISK}2" -
    
    info "Abriendo volumen cifrado..."
    echo -n "$LUKS_PASS" | cryptsetup luksOpen "${DISK}2" cryptroot -
    
    info "Cifrado completado"
}

# ── Crear filesystem y montar ────────────────────────────────────────────────
create_filesystem() {
    step "Creando sistema de archivos"
    
    if [[ "$FILESYSTEM" == "btrfs" ]]; then
        info "Formateando en Btrfs..."
        mkfs.btrfs -f /dev/mapper/cryptroot
        
        info "Creando subvolúmenes..."
        mount /dev/mapper/cryptroot /mnt
        btrfs subvolume create /mnt/@
        btrfs subvolume create /mnt/@home
        btrfs subvolume create /mnt/@log
        btrfs subvolume create /mnt/@pkg
        
        info "Montando subvolúmenes..."
        umount /mnt
        
        mount -o subvol=@,compress=zstd:1,noatime /dev/mapper/cryptroot /mnt
        mkdir -p /mnt/home
        mount -o subvol=@home,compress=zstd:1,noatime /dev/mapper/cryptroot /mnt/home
        mkdir -p /mnt/var/log
        mount -o subvol=@log,compress=zstd:1,noatime /dev/mapper/cryptroot /mnt/var/log
        mkdir -p /mnt/var/cache/pacman/pkg
        mount -o subvol=@pkg,compress=zstd:1,noatime /dev/mapper/cryptroot /mnt/var/cache/pacman/pkg
    else
        info "Formateando en Ext4..."
        mkfs.ext4 -F /dev/mapper/cryptroot
        mount /dev/mapper/cryptroot /mnt
    fi
    
    # Montar partición EFI
    mkdir -p /mnt/boot
    mount "${DISK}1" /mnt/boot
    
    info "Sistema de archivos creado y montado"
}

# ── Instalación base ─────────────────────────────────────────────────────────
install_base() {
    step "Instalación del sistema base"
    
    # Lista de paquetes del repo offline
    local packages=(
        base base-devel linux-cachyos linux-firmware
        sudo networkmanager grub btrfs-progs cryptsetup
        dosfstools f2fs-tools xfsprogs ntfs-3g
        man-db man-pages nano vim
        greetd greetd-tuigreet
        pipewire pipewire-audio pipewire-pulse wireplumber
        bluez bluez-utils
        fish foot waybar mako
        chezmoi jq ripgrep fd
    )
    
    info "Instalando paquetes desde repositorio offline..."
    pacstrap -C /etc/pacman-offline.conf /mnt "${packages[@]}"
    
    info "Generando fstab..."
    genfstab -U /mnt >> /mnt/etc/fstab
    
    info "Instalación base completada"
}

# ── Configuración del sistema ────────────────────────────────────────────────
configure_system() {
    step "Configurando sistema instalado"
    
    # Obtener UUID de la partición cifrada para el bootloader
    local luks_uuid
    luks_uuid=$(blkid -s UUID -o value "${DISK}2")
    
    arch-chroot /mnt /bin/bash <<CHROOT_EOF
set -e

# Zona horaria y locale
ln -sf /usr/share/zoneinfo/Europe/Madrid /etc/localtime
sed -i 's/#es_ES.UTF-8 UTF-8/es_ES.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=es_ES.UTF-8" > /etc/locale.conf

# Hostname
echo "$HOSTNAME" > /etc/hostname
echo "127.0.0.1 localhost" >> /etc/hosts
echo "::1 localhost" >> /etc/hosts
echo "127.0.1.1 $HOSTNAME.localdomain $HOSTNAME" >> /etc/hosts

# Contraseña root (bloqueada, solo sudo)
passwd -l root

# Crear usuario
useradd -m -G wheel,audio,video,network -s /usr/bin/fish $USERNAME
echo "$USERNAME:$USER_PASS" | chpasswd

# Sudo sin contraseña para el usuario
echo "$USERNAME ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/$USERNAME
chmod 440 /etc/sudoers.d/$USERNAME

# mkinitcpio con hooks para LUKS y Btrfs
cat > /etc/mkinitcpio.conf <<MKINITCPIO_EOF
MODULES=()
BINARIES=()
FILES=()
HOOKS=(base systemd autodetect modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)
MKINITCPIO_EOF

# Regenerar initramfs
mkinitcpio -P

# ── Bootloader ──────────────────────────────────────────────────────────────
CRYPTDEVICE_PARAM="cryptdevice=UUID=$luks_uuid:cryptroot root=/dev/mapper/cryptroot rootflags=subvol=@ rw"

if [[ "$BOOTLOADER" == "grub" ]]; then
    # Instalar GRUB
    grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=KinderOS
    grub-mkconfig -o /boot/grub/grub.cfg
    
    # Añadir parámetros de cifrado
    sed -i "s|GRUB_CMDLINE_LINUX_DEFAULT=\".*\"|GRUB_CMDLINE_LINUX_DEFAULT=\"loglevel=3 quiet $CRYPTDEVICE_PARAM\"|" /etc/default/grub
    grub-mkconfig -o /boot/grub/grub.cfg
elif [[ "$BOOTLOADER" == "systemd-boot" ]]; then
    # Instalar systemd-boot
    bootctl install
    
    # Crear entrada de arranque
    cat > /boot/loader/entries/kinder-os.conf <<BOOT_ENTRY_EOF
title   Kinder OS
linux   /vmlinuz-linux-cachyos
initrd  /initramfs-linux-cachyos.img
options $CRYPTDEVICE_PARAM loglevel=3 quiet
BOOT_ENTRY_EOF
    
    # Configurar loader.conf
    cat > /boot/loader/loader.conf <<LOADER_EOF
default kinder-os.conf
timeout 3
editor no
LOADER_EOF
fi

# ── Habilitar servicios ────────────────────────────────────────────────────
systemctl enable NetworkManager.service
systemctl enable greetd.service
systemctl enable bluetooth.service
systemctl enable pipewire.socket pipewire-pulse.socket wireplumber.service
systemctl enable fstrim.timer

# ── Configurar greetd para autologin del usuario ──────────────────────────
cat > /etc/greetd/config.toml <<GREETD_EOF
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd niri-session"
user = "$USERNAME"
GREETD_EOF

CHROOT_EOF
    
    info "Configuración completada"
}

# ── Copiar dotfiles y branding ───────────────────────────────────────────────
deploy_dotfiles() {
    step "Desplegando configuraciones y branding"
    
    # Copiar branding al sistema instalado
    if [[ -d /usr/share/kinder-branding ]]; then
        cp -r /usr/share/kinder-branding/* /mnt/usr/share/
        info "Branding copiado"
    fi
    
    # Copiar dotfiles desde el skel de la ISO
    if [[ -d /etc/skel/.config ]]; then
        arch-chroot /mnt cp -r /etc/skel/.config /home/$USERNAME/
        arch-chroot /mnt chown -R $USERNAME:$USERNAME /home/$USERNAME/.config
        info "Dotfiles copiados desde skel"
    fi
    
    # Copiar scripts de utilidad
    if [[ -d /etc/skel/.local ]]; then
        arch-chroot /mnt cp -r /etc/skel/.local /home/$USERNAME/
        arch-chroot /mnt chown -R $USERNAME:$USERNAME /home/$USERNAME/.local
    fi
    
    # Crear directorios necesarios
    arch-chroot /mnt mkdir -p /home/$USERNAME/Imágenes/Wallpapers
    arch-chroot /mnt mkdir -p /home/$USERNAME/Notas/journal
    arch-chroot /mnt chown -R $USERNAME:$USERNAME /home/$USERNAME/Imágenes /home/$USERNAME/Notas
    info "Directorios de usuario creados"
    
    # Ejecutar replace-pi-logo.sh si existe
    if [[ -f /mnt/usr/local/bin/replace-pi-logo.sh ]]; then
        info "Reemplazando logo de Pi Code..."
        arch-chroot /mnt /usr/local/bin/replace-pi-logo.sh || true
    fi
}

# ── Finalización ─────────────────────────────────────────────────────────────
finish() {
    step "Instalación completada"
    
    info "Desmontando sistemas de archivos..."
    umount -R /mnt
    
    info "Cerrando volumen cifrado..."
    cryptsetup close cryptroot
    
    info ""
    info "Kinder OS instalado exitosamente"
    info "Reinicia el sistema para comenzar"
    info ""
    
    local reboot_choice
    reboot_choice=$(printf 'Reiniciar ahora\nCancelar\n' | gum choose --header "¿Reiniciar ahora?" ${GUM_STYLE})
    
    if [[ "$reboot_choice" == "Reiniciar ahora" ]]; then
        reboot
    fi
}

# ── Main ─────────────────────────────────────────────────────────────────────
main() {
    show_logo
    gum style --bold --foreground "${NOS_RED}" "Kinder OS Installer" ${GUM_STYLE}
    info "Versión 1.0.0"
    info ""
    
    preflight
    select_disk
    configure_user
    select_filesystem
    select_bootloader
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
