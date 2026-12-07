# Actualizaciones del sistema

Kinder OS es rolling release basado en CachyOS (Arch). Las actualizaciones son frecuentes.

## Actualización completa

### Método recomendado
```bash
sudo pacman -Syu                            # Actualizar todo
```

### Con AUR
```bash
yay -Syu                                    # Sistema + AUR
# o
paru -Syu
```

### Sin confirmación (scripts)
```bash
sudo pacman -Syu --noconfirm
```

## Firmware y microcode

### Actualizar firmware
```bash
sudo pacman -S linux-firmware               # Firmware general
# CachyOS incluye firmware optimizado
```

### Microcode CPU
```bash
# Intel
sudo pacman -S intel-ucode
# AMD
sudo pacman -S amd-ucode
# Regenerar initramfs después:
sudo mkinitcpio -P
```

## Kernel

### Ver kernel actual
```bash
uname -r                                    # Kernel en uso
pacman -Qs linux-cachyos                    # Paquetes de kernel
```

### Kernels disponibles en CachyOS
```bash
linux-cachyos                               # Kernel principal (rolling)
linux-cachyos-lts                           # LTS (estabilidad)
linux-cachyos-zen                           # Zen (performance)
```

### Cambiar kernel
```bash
sudo pacman -S linux-cachyos-lts            # Instalar LTS
# El bootloader (GRUB/systemd-boot) permite elegir al arrancar
```

## Flatpak (si instalado)
```bash
flatpak update                              # Actualizar apps Flatpak
flatpak uninstall --unused                  # Limpiar runtimes huérfanos
```

## Snap (si instalado)
```bash
sudo snap refresh                           # Actualizar snaps
sudo snap list                              # Ver snaps instalados
```

## NVM / Node.js (si instalado)
```bash
nvm install --lts                           # Instalar Node LTS
nvm use --lts                               # Usar LTS
npm update -g                               # Actualizar paquetes globales
```

## Cargo / Rust (si instalado)
```bash
rustup update                               # Actualizar Rust toolchain
cargo install-update -a                     # Actualizar crates instalados (cargo-update)
```

## Python / pipx (si instalado)
```bash
pipx upgrade-all                            # Actualizar apps pipx
python -m pip install --upgrade pip         # Actualizar pip
```

## Verificación post-actualización

### Verificar servicios
```bash
systemctl failed                            # Servicios fallidos
systemctl --user failed                     # Servicios de usuario fallidos
```

### Verificar paquetes rotos
```bash
pacman -Qk                                  # Verificar archivos de paquetes
pacman -Qkk                                 # Verificación profunda
```

### Regenerar initramfs (si hay warnings)
```bash
sudo mkinitcpio -P                          # Regenerar todos los presets
```

## Limpieza post-actualización

### Cache de pacman
```bash
sudo pacman -Sc                             # Limpiar paquetes no instalados
paccache -r                                 # Mantener últimas 3 versiones
```

### Huérfanos
```bash
pacman -Qdtq                                # Listar huérfanos
sudo pacman -Rns $(pacman -Qdtq)            # Remover
```

### Logs de systemd
```bash
sudo journalctl --vacuum-time=7d            # Mantener 7 días de logs
sudo journalctl --vacuum-size=500M          # Máximo 500MB
```

## Programar actualizaciones automáticas (opcional)

### Systemd timer para pacman
```bash
# /etc/systemd/system/pacman-update.timer
[Unit]
Description=Daily pacman update check

[Timer]
OnCalendar=daily
RandomizedDelaySec=1h

[Install]
WantedBy=timers.target
```

> **Nota:** En rolling release, es mejor actualizar manualmente para revisar cambios importantes.

## Troubleshooting

### Actualización fallida
```bash
sudo pacman -Syu                            # Reintentar
# Si hay conflictos:
sudo pacman -Syu --overwrite '/usr/lib/*'   # Forzar overwrite (cuidado)
```

### Paquete en hold
```bash
# Si un paquete no se actualiza:
sudo pacman -S <paquete>                    # Forzar reinstalación
```

### Kernel panic post-actualización
```bash
# Bootear con kernel anterior desde GRUB
# Verificar:
sudo pacman -Q linux-cachyos                # Versión instalada
```
