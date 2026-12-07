---
name: "system-automation"
description: "Gestiona completamente el sistema Kinder OS: paquetes (pacman/AUR), servicios systemd, red (Wi-Fi/Bluetooth/firewall), audio (PipeWire), actualizaciones, almacenamiento (Btrfs/snapshots) y usuarios. Reemplaza a niri-system con alcance más amplio."
allowed-tools:
  - shell
  - read
  - write
  - edit
references:
  system-packages: references/system-packages.md
  system-services: references/system-services.md
  network: references/network.md
  audio: references/audio.md
  updates: references/updates.md
  storage: references/storage.md
  users: references/users.md
---

# System Automation

Gestiona completamente el sistema Kinder OS desde la línea de comandos.

## Routing table

| Tarea | Reference | Action |
|-------|-----------|--------|
| Instalar/actualizar/remover paquetes | system-packages | pacman, yay |
| Gestionar servicios systemd | system-services | systemctl |
| Configurar red, Wi-Fi, Bluetooth | network | nmcli, bluetoothctl |
| Controlar audio y dispositivos | audio | wpctl, pactl |
| Actualizar sistema completo | updates | pacman + AUR + firmware |
| Gestionar Btrfs, snapshots, disco | storage | btrfs, snapper, df |
| Gestionar usuarios y grupos | users | useradd, usermod |

## Uso

Carga la referencia relevante según la tarea. Todas las operaciones que modifican el sistema requieren `sudo`.

## Convenciones

- Usar `sudo` solo cuando sea necesario (servicios, paquetes, usuarios)
- Confirmar acciones destructivas antes de ejecutar
- Reportar estado actual antes de cambios
- Usar los scripts en `scripts/` para operaciones comunes
- El sistema usa CachyOS (Arch-based) con Btrfs + LUKS2 por defecto
